#!/usr/bin/env bash
# detect-rn-context.sh — injects React Native context into AI prompts.
#
# Behaviours:
#   1. Claude: if the prompt is about React Native / Expo, or the working
#      directory is an RN project, inject a reminder to load react-native-standards
#      and run /rn-triage before writing code.
#      Cursor sessionStart: inject when the workspace is an RN project. There is
#      no prompt yet, so keyword matching does not run.
#   2. If the stack radar is stale (older than review_interval_days), append a
#      nudge to run /rn-radar.
#
# Output dialects:
#   (default)  Claude Code UserPromptSubmit — hookSpecificOutput JSON
#   --json     Cursor sessionStart          — {"additional_context": "..."}
#   --text     opencode chat.message plugin — plain text on stdout
#
# Cursor user hooks run with cwd ~/.cursor, so sessionStart also checks
# workspace_roots from the hook payload (jq required for that field).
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
INPUT=""
HOOK_EVENT=""
if [ -t 0 ]; then
    # No stdin (called directly for testing)
    PROMPT="${2:-}"
else
    INPUT=$(cat)
    # Claude: {"prompt": "..."}
    # Cursor: {"prompt": "...", "hook_event_name": "sessionStart", "workspace_roots": [...]}
    # opencode: {"message": "..."}
    if command -v jq &>/dev/null; then
        PROMPT=$(printf '%s' "$INPUT" | jq -r '.prompt // .userMessage // .message // ""' 2>/dev/null || true)
        HOOK_EVENT=$(printf '%s' "$INPUT" | jq -r '.hook_event_name // ""' 2>/dev/null || true)
    else
        # Fallback: grep for common patterns
        PROMPT=$(printf '%s' "$INPUT" | grep -o '"prompt":"[^"]*"' | cut -d'"' -f4 || true)
        HOOK_EVENT=$(printf '%s' "$INPUT" | grep -o '"hook_event_name":"[^"]*"' | cut -d'"' -f4 || true)
    fi
fi

# Cursor sessionStart has no user prompt. --json is that dialect.
SESSION_START=false
if [ "$DIALECT" = "cursor" ] || [ "$HOOK_EVENT" = "sessionStart" ]; then
    SESSION_START=true
fi

# ── Skip slash commands and very short prompts (per-prompt hooks only) ───────
if [ "$SESSION_START" = false ]; then
    if echo "$PROMPT" | grep -qE '^/[a-zA-Z]'; then
        exit 0
    fi
    if [ "${#PROMPT}" -lt 10 ]; then
        exit 0
    fi
fi

# ── Detect RN context ─────────────────────────────────────────────────────────
IS_RN_PROMPT=false
IS_RN_PROJECT=false

package_is_rn() {
    local dir="$1"
    [ -n "$dir" ] && [ -f "$dir/package.json" ] && grep -q '"react-native"' "$dir/package.json" 2>/dev/null
}

# Keyword match in prompt. sessionStart has no prompt yet.
if [ "$SESSION_START" = false ]; then
    RN_KEYWORDS='react.native|expo|metro|hermes|eas build|eas update|nativewind|reanimated|navigation.*screen|screen.*navigation|expo.router|turbomodule|fabric|jsi|mmkv|flashlist|legendlist'
    if echo "$PROMPT" | grep -qiE "$RN_KEYWORDS"; then
        IS_RN_PROMPT=true
    fi
fi

# Working directory, then each workspace root from the hook payload.
if package_is_rn "."; then
    IS_RN_PROJECT=true
elif [ -n "$INPUT" ] && command -v jq &>/dev/null; then
    while IFS= read -r root; do
        if package_is_rn "$root"; then
            IS_RN_PROJECT=true
            break
        fi
    done < <(printf '%s' "$INPUT" | jq -r '.workspace_roots[]? // empty' 2>/dev/null || true)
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
        # Cursor sessionStart: {"additional_context": "..."}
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
