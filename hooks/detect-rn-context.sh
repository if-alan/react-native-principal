#!/usr/bin/env bash
# detect-rn-context.sh — injects React Native context into AI prompts.
#
# Behaviours:
#   1. Claude / Antigravity: if the prompt is about React Native / Expo, or the
#      working directory is an RN project, inject a reminder to load
#      react-native-standards and read the project docs.
#      Cursor sessionStart: inject when the workspace is an RN project. There is
#      no prompt yet, so keyword matching does not run.
#   2. If the stack radar is stale (older than review_interval_days), append a
#      nudge to run /rn-radar.
#
# Output dialects:
#   (default)     Claude Code UserPromptSubmit — hookSpecificOutput JSON
#   --json        Cursor sessionStart          — {"additional_context": "..."}
#   --text        opencode chat.message plugin — plain text on stdout
#   --antigravity Antigravity PreInvocation    — PreInvocationHookResult JSON
#
# Cursor user hooks run with cwd ~/.cursor, and Antigravity hooks run with cwd
# set to the plugin folder, so both inspect workspace paths from the payload.
#
# Kill switch: export RN_AGENT_DISABLED=1
# Idempotent: safe to run multiple times.

set -euo pipefail

# ── Dialect ──────────────────────────────────────────────────────────────────
DIALECT="claude"
if [ "${1:-}" = "--json" ]; then
    DIALECT="cursor"
elif [ "${1:-}" = "--text" ]; then
    DIALECT="opencode"
elif [ "${1:-}" = "--antigravity" ]; then
    DIALECT="antigravity"
fi

noop_exit() {
    if [ "$DIALECT" = "antigravity" ]; then
        echo '{}'
    fi
    exit 0
}

# ── Kill switch ──────────────────────────────────────────────────────────────
if [ "${RN_AGENT_DISABLED:-0}" = "1" ]; then
    noop_exit
fi

# ── Read prompt from stdin ───────────────────────────────────────────────────
PROMPT=""
INPUT=""
HOOK_EVENT=""
CWD_VAL=""
if [ -t 0 ]; then
    # No stdin (called directly for testing)
    PROMPT="${2:-}"
else
    INPUT=$(cat)
    # Claude: {"prompt": "..."}
    # Cursor: {"prompt": "...", "hook_event_name": "sessionStart", "workspace_roots": [...]}
    # Antigravity: {"invocationNum": 0, "lastUserInput": "...", "cwd": "...", "workspacePaths": [...]}
    # opencode: {"message": "..."}
    if command -v jq &>/dev/null; then
        if [ "$DIALECT" = "antigravity" ]; then
            INV_NUM=$(printf '%s' "$INPUT" | jq -r '.invocationNum // 0' 2>/dev/null || echo "0")
            if [ "$INV_NUM" != "0" ]; then
                noop_exit
            fi
        fi
        PROMPT=$(printf '%s' "$INPUT" | jq -r '.lastUserInput // .prompt // .userMessage // .message // ""' 2>/dev/null || true)
        HOOK_EVENT=$(printf '%s' "$INPUT" | jq -r '.hook_event_name // ""' 2>/dev/null || true)
        CWD_VAL=$(printf '%s' "$INPUT" | jq -r '.cwd // ""' 2>/dev/null || true)
    else
        if [ "$DIALECT" = "antigravity" ]; then
            noop_exit
        fi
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
    if printf '%s' "$PROMPT" | grep -qE '^/[a-zA-Z]'; then
        noop_exit
    fi
    if [ "${#PROMPT}" -lt 10 ]; then
        noop_exit
    fi
fi

# ── Detect RN context ─────────────────────────────────────────────────────────
IS_RN_PROMPT=false
IS_RN_PROJECT=false

package_is_rn() {
    local dir="$1"
    [ -n "$dir" ] && [ -f "$dir/package.json" ] && grep -q '"react-native"' "$dir/package.json" 2>/dev/null
}

# Nearest RN project at $1 or above it: at most 6 levels up, stopping at / or $HOME.
find_rn_root() {
    local start="$1"
    local cur depth=0
    [ -n "$start" ] && [ -d "$start" ] || return 1
    cur="$(cd "$start" && pwd -P)" || return 1
    while [ "$depth" -le 6 ]; do
        if package_is_rn "$cur"; then
            printf '%s\n' "$cur"
            return 0
        fi
        if [ "$cur" = "/" ] || [ "$cur" = "$HOME" ]; then
            return 1
        fi
        cur="$(dirname "$cur")"
        depth=$((depth + 1))
    done
    return 1
}

# Keyword match in prompt. sessionStart has no prompt yet.
if [ "$SESSION_START" = false ]; then
    RN_KEYWORDS='react.native|(^|[^[:alnum:]_])expo($|[^[:alnum:]_])|metro|hermes|eas build|eas update|nativewind|reanimated|navigation.*screen|screen.*navigation|expo.router|turbomodule|fabric|jsi|mmkv|flashlist|legendlist'
    if printf '%s' "$PROMPT" | grep -qiE "$RN_KEYWORDS"; then
        IS_RN_PROMPT=true
    fi
fi

# Project root detection: Antigravity hook cwd is the plugin dir, so prefer payload cwd/workspacePaths.
RN_ROOT=""
if [ "$DIALECT" != "antigravity" ] && RN_ROOT="$(find_rn_root ".")"; then
    IS_RN_PROJECT=true
elif [ -n "$CWD_VAL" ] && RN_ROOT="$(find_rn_root "$CWD_VAL")"; then
    IS_RN_PROJECT=true
elif [ -n "$INPUT" ] && command -v jq &>/dev/null; then
    while IFS= read -r root; do
        [ -n "$root" ] || continue
        if RN_ROOT="$(find_rn_root "$root")"; then
            IS_RN_PROJECT=true
            break
        fi
    done < <(printf '%s' "$INPUT" | jq -r '(.workspacePaths // .workspace_roots // [])[]? // empty' 2>/dev/null || true)
fi

# No signal — exit cleanly
if [ "$IS_RN_PROMPT" = "false" ] && [ "$IS_RN_PROJECT" = "false" ]; then
    noop_exit
fi

# ── Build the context message ─────────────────────────────────────────────────
CONTEXT_LINES=()

CONTEXT_LINES+=("SYSTEM NOTE [Principal React Native Engineer]:")
CONTEXT_LINES+=("1. Load skill react-native-standards.")
# Docs live outside the app. Resolve only — this hook must not create worktrees.
DOCS_LINE_2="2. From the project root, run react-native-docs/scripts/rn-docs-dir.sh --read. Do not write agent docs into the app repo."
DOCS_LINE_3="3. Read whichever of {docs_dir}/PRODUCT.md, STRUCTURE.md, TECH.md, MEMORIES.md, and TECH_DEBT.md exist. They beat the skills. Missing files do not block. After you know which files you will touch, also read unit FEATURE.md and MEMORIES.md that apply. Do not scan every unit. If none of the standard set exists and the app has other docs, offer once to create it with /rn-docs. If he declines, those repo docs beat the skills for this session and you do not write agent docs."
if [ -n "$RN_ROOT" ]; then
    DOCS_SCRIPT=""
    for candidate in \
        "$(dirname "$0")/../skills/react-native-docs/scripts/rn-docs-dir.sh" \
        "$HOME/.gemini/config/plugins/react-native-principal/skills/react-native-docs/scripts/rn-docs-dir.sh" \
        "$HOME/.claude/skills/react-native-docs/scripts/rn-docs-dir.sh" \
        "$HOME/.cursor/skills/react-native-docs/scripts/rn-docs-dir.sh" \
        "$HOME/.agents/skills/react-native-docs/scripts/rn-docs-dir.sh" \
        "${XDG_CONFIG_HOME:-$HOME/.config}/opencode/skills/react-native-docs/scripts/rn-docs-dir.sh" \
        "$HOME/.config/opencode/skills/react-native-docs/scripts/rn-docs-dir.sh"; do
        if [ -f "$candidate" ]; then
            DOCS_SCRIPT="$candidate"
            break
        fi
    done
    if [ -z "$DOCS_SCRIPT" ]; then
        DOCS_LINE_2="2. Could not find rn-docs-dir.sh. Do not assume agent docs live in the app repo."
        DOCS_LINE_3=""
    else
        DOCS_OUT="$(bash "$DOCS_SCRIPT" --project "$RN_ROOT" 2>/dev/null || true)"
        docs_kv() {
            # A pipe plus head -n 1 can SIGPIPE under pipefail and fail the hook.
            awk -v key="$1" '
                index($0, key "=") == 1 {
                    print substr($0, length(key) + 2)
                    exit
                }
            ' <<EOF
$DOCS_OUT
EOF
        }
        DOCS_MODE="$(docs_kv mode)"
        DOCS_DIR="$(docs_kv docs_dir)"
        DOCS_BRANCH="$(docs_kv docs_branch)"
        READING_FROM="$(docs_kv reading_from)"
        DOCS_STATE="$(docs_kv state)"
        PROJECT_KEY="$(docs_kv project_key)"
        case "$DOCS_MODE" in
            unconfigured|missing)
                DOCS_LINE_2="2. Docs folder is not set. If the app has other docs and the standard set is absent, offer once to create it with /rn-docs. If he declines, those repo docs beat the skills for this session. Do not ask for a folder on that path."
                DOCS_LINE_3="3. If he agrees, or the app has no other docs, ask for the docs folder before reading or writing docs. Do not write agent docs into the app repo."
                ;;
            not-git)
                DOCS_LINE_2="2. This project is not a git checkout, so agent docs cannot follow a branch."
                DOCS_LINE_3="3. Do not write agent docs into the app repo."
                ;;
            detached)
                DOCS_LINE_2="2. The project is in detached HEAD. Do not read or write agent docs until it is on a branch."
                DOCS_LINE_3=""
                ;;
            external)
                if [ -n "$DOCS_DIR" ] && [ -n "$READING_FROM" ] && [ "$READING_FROM" != "$DOCS_BRANCH" ]; then
                    DOCS_LINE_2="2. Docs branch ${DOCS_BRANCH} does not exist yet. Read whichever of these exist in ${DOCS_DIR} (branch ${READING_FROM}): PRODUCT.md, STRUCTURE.md, TECH.md, MEMORIES.md, TECH_DEBT.md. They beat the skills. Confirmed memories there are ground truth until this branch gets its own docs. Missing files do not block."
                    DOCS_LINE_3="3. After you know which files you will touch, also read units/ and flows/ FEATURE.md and MEMORIES.md in that worktree that apply. Do not scan every unit. If none of the standard set exists and the app has other docs, offer once to create it with /rn-docs. If he declines, those repo docs beat the skills for this session and you do not write agent docs."
                elif [ -n "$DOCS_DIR" ]; then
                    DOCS_LINE_2="2. Docs branch ${DOCS_BRANCH}. Read whichever of these exist in ${DOCS_DIR}: PRODUCT.md, STRUCTURE.md, TECH.md, MEMORIES.md, TECH_DEBT.md. They beat the skills. Confirmed memories are ground truth. Missing files do not block."
                    DOCS_LINE_3="3. After you know which files you will touch, also read units/ and flows/ FEATURE.md and MEMORIES.md that apply. Do not scan every unit. If none of the standard set exists and the app has other docs, offer once to create it with /rn-docs. If he declines, those repo docs beat the skills for this session and you do not write agent docs."
                elif [ "$DOCS_STATE" = "no-repo" ]; then
                    DOCS_LINE_2="2. No docs repo yet for ${PROJECT_KEY}. If the app has other docs, offer once to create the standard set with /rn-docs. If he declines, those repo docs beat the skills for this session and you do not create the repo. If he agrees, or the app has no other docs, ask before creating it."
                    DOCS_LINE_3=""
                else
                    # no-worktree, new-branch without a default worktree, missing-default,
                    # no-default. --read resolves the first two. Keep the default line 3.
                    DOCS_LINE_2="2. No docs checkout found yet for branch ${DOCS_BRANCH}. From the project root, run react-native-docs/scripts/rn-docs-dir.sh --read. It checks out docs that already exist, so do not ask first. If it fails, say so and do not assume docs exist. If docs_dir is empty, treat the standard set as absent. Do not write agent docs into the app repo."
                fi
                ;;
        esac
    fi
fi
CONTEXT_LINES+=("$DOCS_LINE_2")
# Empty when line 2 already says everything, so nothing points at {docs_dir}.
if [ -n "$DOCS_LINE_3" ]; then
    CONTEXT_LINES+=("$DOCS_LINE_3")
fi

# ── Stale radar nudge ─────────────────────────────────────────────────────────
RADAR_FILE=""
# Search for the stack-radar from common install locations
for candidate in \
    "$(dirname "$0")/../skills/react-native-standards/references/stack-radar.md" \
    "$(dirname "$0")/../../react-native-principal/skills/react-native-standards/references/stack-radar.md" \
    "$HOME/.gemini/config/plugins/react-native-principal/skills/react-native-standards/references/stack-radar.md" \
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
    LAST_REVIEWED=$(awk '/last_reviewed:/{sub(/.*last_reviewed:[[:space:]]*/, ""); gsub(/["'\'']/, ""); gsub(/^[[:space:]]+|[[:space:]]+$/, ""); print; exit}' "$RADAR_FILE" || true)
    INTERVAL=$(awk '/review_interval_days:/{sub(/.*review_interval_days:[[:space:]]*/, ""); gsub(/["'\'']/, ""); gsub(/^[[:space:]]+|[[:space:]]+$/, ""); print; exit}' "$RADAR_FILE" || true)
    INTERVAL=${INTERVAL:-90}

    if [ -n "$LAST_REVIEWED" ]; then
        # Calculate days since last review
        LAST_TS=$(date -d "$LAST_REVIEWED" +%s 2>/dev/null || date -j -f "%Y-%m-%d" "$LAST_REVIEWED" +%s 2>/dev/null || echo "0")
        NOW_TS=$(date +%s)
        if [ "$LAST_TS" != "0" ] && [ "$NOW_TS" -gt "$LAST_TS" ]; then
            DAYS_ELAPSED=$(( (NOW_TS - LAST_TS) / 86400 ))
            if [ "$DAYS_ELAPSED" -ge "$INTERVAL" ]; then
                CONTEXT_LINES+=("${#CONTEXT_LINES[@]}. Stack radar was last reviewed ${DAYS_ELAPSED} days ago (due every ${INTERVAL} days). Run /rn-radar to check for ecosystem updates.")
            fi
        fi
    fi
fi

# ── Emit in the requested dialect ─────────────────────────────────────────────
MSG=$(printf '%s\n' "${CONTEXT_LINES[@]}")

case "$DIALECT" in
    antigravity)
        jq -n --arg msg "$MSG" '{
            "injectSteps": [{"systemMessage": {"systemMessage": $msg}}],
            "terminationBehavior": ""
        }'
        ;;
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
