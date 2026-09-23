#!/usr/bin/env bash
# detect-rn-context.sh — injects React Native context into AI prompts.
#
# Behaviours:
#   1. If the prompt is about React Native / Expo work, or if the cwd contains a
#      React Native project, inject a reminder to load react-native-standards and
#      run /rn-triage before writing code.
#   2. If the stack radar is stale (older than review_interval_days), append a
#      nudge to run /rn-radar.
#
# Output dialects:
#   (default)  Claude Code UserPromptSubmit — hookSpecificOutput JSON
#   --json     Cursor beforeSubmitPrompt    — {"additional_context": "..."}
#   --text     opencode chat.message plugin — plain text on stdout
#
# Kill switch: export RN_AGENT_DISABLED=1
# Idempotent: safe to run multiple times.

set -euo pipefail

# ── Kill switch ──────────────────────────────────────────────────────────────
if [ "${RN_AGENT_DISABLED:-0}" = "1" ]; then
    exit 0
fi

# ── Dialect ──────────────────────────────────────────────────────────────────
DIALECT="claude"
if [ "${1:-}" = "--json" ]; then
    DIALECT="cursor"
elif [ "${1:-}" = "--text" ]; then
    DIALECT="opencode"
fi

# ── Read prompt from stdin (Claude/Cursor/opencode all send JSON on stdin) ───
PROMPT=""
if [ -t 0 ]; then
    # No stdin (called directly for testing)
    PROMPT="${2:-}"
else
    INPUT=$(cat)
    # Claude: {"prompt": "..."}
    # Cursor: {"userMessage": "..."} or {"prompt": "..."}
    # opencode: {"message": "..."}
    if command -v jq &>/dev/null; then
        PROMPT=$(echo "$INPUT" | jq -r '.prompt // .userMessage // .message // ""' 2>/dev/null || true)
    else
        # Fallback: grep for common patterns
        PROMPT=$(echo "$INPUT" | grep -o '"prompt":"[^"]*"' | cut -d'"' -f4 || true)
    fi
fi

# ── Skip slash commands and very short prompts ────────────────────────────────
if echo "$PROMPT" | grep -qE '^/[a-zA-Z]'; then
    exit 0
fi
if [ "${#PROMPT}" -lt 10 ]; then
    exit 0
fi

# ── Detect RN context ─────────────────────────────────────────────────────────
IS_RN_PROMPT=false
IS_RN_PROJECT=false

# Keyword match in prompt
RN_KEYWORDS='react.native|expo|metro|hermes|eas build|eas update|nativewind|reanimated|navigation.*screen|screen.*navigation|expo.router|turbomodule|fabric|jsi|mmkv|flashlist|legendlist'
if echo "$PROMPT" | grep -qiE "$RN_KEYWORDS"; then
    IS_RN_PROMPT=true
fi

# Check current directory for a React Native project
if [ -f "package.json" ]; then
    if grep -q '"react-native"' package.json 2>/dev/null; then
        IS_RN_PROJECT=true
    fi
fi

# No signal — exit cleanly
if [ "$IS_RN_PROMPT" = "false" ] && [ "$IS_RN_PROJECT" = "false" ]; then
    exit 0
fi

# ── Build the context message ─────────────────────────────────────────────────
CONTEXT_LINES=()

CONTEXT_LINES+=("SYSTEM NOTE [Principal React Native Engineer]:")
CONTEXT_LINES+=("1. Act as agent rn-principal (orchestrator). Load skill react-native-standards.")
CONTEXT_LINES+=("2. Run /rn-triage before implementing any change (or /rn to route).")
CONTEXT_LINES+=("3. Only implement SCOPE_IN items from the triage report.")
CONTEXT_LINES+=("4. Read docs/MEMORIES.md first if it exists — confirmed memories are ground truth. Also read any **/docs/MEMORIES.md under a feature, shared module, or docs/flows/ unit you touch.")
CONTEXT_LINES+=("5. Read docs/TECH.md if it exists — project-rule overrides beat the skill.")

# ── Stale radar nudge ─────────────────────────────────────────────────────────
RADAR_FILE=""
# Search for the stack-radar from common install locations
for candidate in \
    "$(dirname "$0")/../../react-native-principal/skills/react-native-standards/references/stack-radar.md" \
    "$HOME/.claude/skills/react-native-standards/references/stack-radar.md" \
    "$HOME/.cursor/skills/react-native-standards/references/stack-radar.md" \
    "$HOME/.cursor/skills-cursor/react-native-standards/references/stack-radar.md"; do
    if [ -f "$candidate" ]; then
        RADAR_FILE="$candidate"
        break
    fi
done

if [ -n "$RADAR_FILE" ]; then
    LAST_REVIEWED=""
    INTERVAL=90
    if command -v grep &>/dev/null; then
        LAST_REVIEWED=$(grep 'last_reviewed:' "$RADAR_FILE" | head -1 | sed 's/.*last_reviewed:[[:space:]]*//' | tr -d '"' | tr -d "'" | xargs)
        INTERVAL=$(grep 'review_interval_days:' "$RADAR_FILE" | head -1 | sed 's/.*review_interval_days:[[:space:]]*//' | tr -d '"' | tr -d "'" | xargs)
        INTERVAL=${INTERVAL:-90}
    fi

    if [ -n "$LAST_REVIEWED" ]; then
        # Calculate days since last review
        LAST_TS=$(date -d "$LAST_REVIEWED" +%s 2>/dev/null || date -j -f "%Y-%m-%d" "$LAST_REVIEWED" +%s 2>/dev/null || echo "0")
        NOW_TS=$(date +%s)
        if [ "$LAST_TS" != "0" ] && [ "$NOW_TS" -gt "$LAST_TS" ]; then
            DAYS_ELAPSED=$(( (NOW_TS - LAST_TS) / 86400 ))
            if [ "$DAYS_ELAPSED" -ge "$INTERVAL" ]; then
                CONTEXT_LINES+=("6. Stack radar was last reviewed ${DAYS_ELAPSED} days ago (due every ${INTERVAL} days). Run /rn-radar to check for ecosystem updates.")
            fi
        fi
    fi
fi

# ── Emit in the requested dialect ─────────────────────────────────────────────
MSG=$(printf '%s\n' "${CONTEXT_LINES[@]}")

case "$DIALECT" in
    cursor)
        # Cursor beforeSubmitPrompt: {"additional_context": "..."}
        if command -v jq &>/dev/null; then
            jq -n --arg ctx "$MSG" '{"additional_context": $ctx}'
        else
            printf '{"additional_context": "%s"}' "$(echo "$MSG" | sed 's/"/\\"/g' | tr '\n' ' ')"
        fi
        ;;
    opencode)
        # opencode chat.message plugin: plain text on stdout
        echo "$MSG"
        ;;
    *)
        # Claude Code UserPromptSubmit: hookSpecificOutput JSON
        if command -v jq &>/dev/null; then
            jq -n --arg ctx "$MSG" '{
                "hookSpecificOutput": {
                    "hookEventName": "UserPromptSubmit",
                    "additionalContext": $ctx
                }
            }'
        else
            printf '{"hookSpecificOutput":{"hookEventName":"UserPromptSubmit","additionalContext":"%s"}}' \
                "$(echo "$MSG" | sed 's/"/\\"/g' | tr '\n' ' ')"
        fi
        ;;
esac

exit 0
