#!/bin/bash
# Install the Principal React Native Engineer toolkit for Claude Code, Cursor, and opencode.
# Usage: bash install-react-native-principal.sh [--target claude|cursor|opencode|all]
# Works on any Mac/Linux machine. Idempotent — safe to run multiple times.
#
# What it installs:
#   Skills:   react-native-standards, react-native-triage, react-native-docs
#   Agents:   rn-principal (orchestrator), rn-codebase-analyzer, rn-standards-critic, rn-radar-researcher
#   Commands: /rn, /rn-triage, /rn-docs, /rn-scaffold, /rn-radar
#   Hook:     detect-rn-context (UserPromptSubmit / sessionStart / chat.message)
#
# Strategy:
#   Claude + Cursor — symlinks (source of truth stays in this repo)
#   opencode        — copies with rewritten frontmatter (mode: subagent for agents)

set -e

TARGET="all"
while [ $# -gt 0 ]; do
    case "$1" in
        --target=*) TARGET="${1#*=}" ;;
        --target)   shift; TARGET="$1" ;;
        *) echo "Unknown option: $1 (use --target claude|cursor|opencode|all)" >&2; exit 1 ;;
    esac
    shift
done

case "$TARGET" in
    claude|cursor|opencode|all) ;;
    *) echo "Invalid --target '$TARGET' (use claude|cursor|opencode|all)" >&2; exit 1 ;;
esac

has_target() { [ "$TARGET" = "all" ] || [[ "$TARGET" == *"$1"* ]]; }

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"

# ──────────────────────────────────────────────────────────────────────────────
# Helpers (mirrors skills/install-skills.sh conventions)
# ──────────────────────────────────────────────────────────────────────────────

require_jq_warn() {
    if ! command -v jq &>/dev/null; then
        echo ""
        echo "WARNING: jq is not installed. Cannot auto-update $1."
        echo "Install jq (brew install jq / apt install jq) and re-run, or add the entry manually."
        return 1
    fi
    return 0
}

# Idempotently create a symlink: source → target.
ensure_symlink() {
    local source="$1"
    local target="$2"
    local pad="${3:-}"
    local parent
    parent="$(dirname "$target")"
    mkdir -p "$parent"

    if [ -L "$target" ]; then
        local current
        current="$(readlink "$target")"
        if [ "$current" = "$source" ]; then
            echo "${pad}Already linked correctly, skipping."
            return 0
        fi
        echo "${pad}Replacing stale symlink ($current → $source)."
        rm "$target"
    elif [ -e "$target" ]; then
        local backup="${target}.bak-${STAMP}"
        echo "${pad}Backing up existing file/dir → $backup"
        mv "$target" "$backup"
    fi

    ln -s "$source" "$target"
    echo "${pad}Linked $source → $target"
}

# Cursor worker agents are copies: drop Claude's `model: sonnet` alias so Cursor
# inherits the session model. Replace an older symlink on re-run.
write_cursor_worker() {
    local source="$1"
    local target="$2"
    local pad="${3:-}"
    local tmp
    local parent
    parent="$(dirname "$target")"
    mkdir -p "$parent"
    tmp="$(mktemp)"
    awk '
        NR==1 && $0=="---" { print; infm=1; next }
        infm==1 && $0=="---" { print; infm=0; next }
        infm==1 && $0 ~ /^model:/ { next }
        { print }
    ' "$source" > "$tmp"

    if [ -f "$target" ] && [ ! -L "$target" ] && cmp -s "$tmp" "$target"; then
        echo "${pad}Already current, skipping."
        rm -f "$tmp"
        return 0
    fi

    if [ -L "$target" ]; then
        echo "${pad}Replacing symlink with a generated copy."
        rm "$target"
    elif [ -e "$target" ] && { [ ! -f "$target" ] || ! grep -q '^readonly: true$' "$target"; }; then
        local backup="${target}.bak-${STAMP}"
        echo "${pad}Backing up existing file → $backup"
        mv "$target" "$backup"
    fi

    cp "$tmp" "$target"
    rm -f "$tmp"
    echo "${pad}Wrote $target (model line removed)"
}

# Print a file's content minus its leading YAML frontmatter block.
body_of() {
    awk 'NR==1 && $0=="---" {infm=1; next}
         infm==1            { if ($0=="---") infm=2; next }
         {print}' "$1"
}

# ──────────────────────────────────────────────────────────────────────────────
echo "==> Installing react-native-principal toolkit (target: $TARGET)"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Claude Code
# ──────────────────────────────────────────────────────────────────────────────
install_claude() {
    local CLAUDE_DIR="$HOME/.claude"

    echo "==> [claude] Installing skills..."
    for skill in react-native-standards react-native-triage react-native-docs; do
        echo "    → $CLAUDE_DIR/skills/$skill"
        ensure_symlink "$SCRIPT_DIR/skills/$skill" "$CLAUDE_DIR/skills/$skill" "      "
    done

    echo "==> [claude] Installing agents..."
    mkdir -p "$CLAUDE_DIR/agents"
    for agent in rn-principal rn-codebase-analyzer rn-standards-critic rn-radar-researcher; do
        echo "    → $CLAUDE_DIR/agents/$agent.md"
        ensure_symlink "$SCRIPT_DIR/agents/$agent.md" "$CLAUDE_DIR/agents/$agent.md" "      "
    done

    echo "==> [claude] Installing commands..."
    mkdir -p "$CLAUDE_DIR/commands"
    for cmd in rn rn-triage rn-docs rn-scaffold rn-radar; do
        echo "    → $CLAUDE_DIR/commands/$cmd.md"
        ensure_symlink "$SCRIPT_DIR/commands/$cmd.md" "$CLAUDE_DIR/commands/$cmd.md" "      "
    done

    echo "==> [claude] Installing hook script..."
    mkdir -p "$CLAUDE_DIR/scripts"
    cp "$SCRIPT_DIR/hooks/detect-rn-context.sh" "$CLAUDE_DIR/scripts/detect-rn-context.sh"
    chmod +x "$CLAUDE_DIR/scripts/detect-rn-context.sh"
    echo "    Done: $CLAUDE_DIR/scripts/detect-rn-context.sh"

    echo "==> [claude] Updating settings.json..."
    local SETTINGS_FILE="$CLAUDE_DIR/settings.json"
    if [ ! -f "$SETTINGS_FILE" ]; then
        echo '{}' > "$SETTINGS_FILE"
    fi

    if ! require_jq_warn "$SETTINGS_FILE"; then
        echo "Manually add to ~/.claude/settings.json under hooks.UserPromptSubmit[0].hooks:"
        echo '  {"type":"command","command":"~/.claude/scripts/detect-rn-context.sh","timeout":5}'
        return 0
    fi

    local HOOK_CMD="$CLAUDE_DIR/scripts/detect-rn-context.sh"
    local HOOK_ENTRY="{\"type\":\"command\",\"command\":\"$HOOK_CMD\",\"timeout\":5}"

    if jq -e ".hooks.UserPromptSubmit[0].hooks[]? | select(.command | contains(\"detect-rn-context\"))" \
        "$SETTINGS_FILE" >/dev/null 2>&1; then
        echo "    Hook already exists, skipping."
    else
        local UPDATED
        UPDATED=$(jq --argjson hook "$HOOK_ENTRY" '
            if .hooks.UserPromptSubmit then
                .hooks.UserPromptSubmit[0].hooks += [$hook]
            else
                .hooks = (.hooks // {}) |
                .hooks.UserPromptSubmit = [{"hooks": [$hook]}]
            end
        ' "$SETTINGS_FILE")
        echo "$UPDATED" > "$SETTINGS_FILE"
        echo "    Hook added to settings.json."
    fi
}

# ──────────────────────────────────────────────────────────────────────────────
# Cursor
# ──────────────────────────────────────────────────────────────────────────────
install_cursor() {
    local CURSOR_DIR="$HOME/.cursor"

    echo "==> [cursor] Installing skills..."
    mkdir -p "$CURSOR_DIR/skills"
    for skill in react-native-standards react-native-triage react-native-docs; do
        echo "    → $CURSOR_DIR/skills/$skill"
        ensure_symlink "$SCRIPT_DIR/skills/$skill" "$CURSOR_DIR/skills/$skill" "      "
        # Remove leftover links from an earlier install into Cursor's bundled skills-cursor/ dir.
        local stale="$CURSOR_DIR/skills-cursor/$skill"
        if [ -L "$stale" ]; then
            local current
            current="$(readlink "$stale")"
            if [ "$current" = "$SCRIPT_DIR/skills/$skill" ]; then
                rm "$stale"
                echo "      Removed stale bundled-dir link: $stale"
            fi
        fi
    done

    echo "==> [cursor] Installing agents..."
    mkdir -p "$CURSOR_DIR/agents"
    echo "    → $CURSOR_DIR/agents/rn-principal.md"
    ensure_symlink "$SCRIPT_DIR/agents/rn-principal.md" "$CURSOR_DIR/agents/rn-principal.md" "      "
    for agent in rn-codebase-analyzer rn-standards-critic rn-radar-researcher; do
        echo "    → $CURSOR_DIR/agents/$agent.md"
        write_cursor_worker "$SCRIPT_DIR/agents/$agent.md" "$CURSOR_DIR/agents/$agent.md" "      "
    done

    echo "==> [cursor] Installing commands..."
    mkdir -p "$CURSOR_DIR/commands"
    for cmd in rn rn-triage rn-docs rn-scaffold rn-radar; do
        echo "    → $CURSOR_DIR/commands/$cmd.md"
        ensure_symlink "$SCRIPT_DIR/commands/$cmd.md" "$CURSOR_DIR/commands/$cmd.md" "      "
    done

    echo "==> [cursor] Installing hook script..."
    mkdir -p "$CURSOR_DIR/hooks"
    cp "$SCRIPT_DIR/hooks/detect-rn-context.sh" "$CURSOR_DIR/hooks/detect-rn-context-rn.sh"
    chmod +x "$CURSOR_DIR/hooks/detect-rn-context-rn.sh"
    echo "    Done: $CURSOR_DIR/hooks/detect-rn-context-rn.sh"

    echo "==> [cursor] Updating hooks.json..."
    local HOOKS_FILE="$CURSOR_DIR/hooks.json"
    if [ ! -f "$HOOKS_FILE" ]; then
        echo '{"version":1,"hooks":{}}' > "$HOOKS_FILE"
    fi

    if ! require_jq_warn "$HOOKS_FILE"; then
        echo "Manually add to ~/.cursor/hooks.json under hooks.sessionStart:"
        echo "  {\"command\": \"$CURSOR_DIR/hooks/detect-rn-context-rn.sh --json\"}"
        echo "Remove any beforeSubmitPrompt entry whose command contains detect-rn-context-rn."
        return 0
    fi

    local HOOK_CMD="$CURSOR_DIR/hooks/detect-rn-context-rn.sh --json"
    local UPDATED
    UPDATED=$(jq --arg cmd "$HOOK_CMD" '
        if .hooks.beforeSubmitPrompt then
            .hooks.beforeSubmitPrompt |= map(select((.command // "") | contains("detect-rn-context-rn") | not))
        else . end
        | if ((.hooks.sessionStart // []) | map(.command // "") | any(contains("detect-rn-context-rn")))
          then .
          else .hooks.sessionStart = ((.hooks.sessionStart // []) + [{"command": $cmd}])
          end
    ' "$HOOKS_FILE")
    echo "$UPDATED" > "$HOOKS_FILE"
    echo "    Hook registered under hooks.sessionStart."
}

# ──────────────────────────────────────────────────────────────────────────────
# opencode
# ──────────────────────────────────────────────────────────────────────────────
install_opencode() {
    local OC_DIR="$HOME/.config/opencode"

    echo "==> [opencode] Installing skills..."
    for skill in react-native-standards react-native-triage react-native-docs; do
        echo "    → $OC_DIR/skills/$skill"
        ensure_symlink "$SCRIPT_DIR/skills/$skill" "$OC_DIR/skills/$skill" "      "
        local stale="$OC_DIR/skill/$skill"
        if [ -L "$stale" ]; then
            local current
            current="$(readlink "$stale")"
            if [ "$current" = "$SCRIPT_DIR/skills/$skill" ]; then
                rm "$stale"
                echo "      Removed stale singular-path link: $stale"
            fi
        fi
    done
    if [ -d "$OC_DIR/skill" ]; then
        rmdir "$OC_DIR/skill" 2>/dev/null || true
    fi

    echo "==> [opencode] Installing agents..."
    mkdir -p "$OC_DIR/agents"
    for agent in rn-principal rn-codebase-analyzer rn-standards-critic rn-radar-researcher; do
        local SRC="$SCRIPT_DIR/agents/$agent.md"
        local DEST="$OC_DIR/agents/$agent.md"
        local DESC=""
        local MODE="subagent"
        local PERMS=""
        DESC=$(awk '/^description:/{sub(/^description:[[:space:]]*/, ""); print; exit}' "$SRC")
        if [ "$agent" = "rn-principal" ]; then
            MODE="primary"
        fi
        case "$agent" in
            rn-codebase-analyzer|rn-standards-critic)
                PERMS=$'permission:\n  edit: deny\n  bash: deny\n  webfetch: deny\n  websearch: deny\n  task: deny\n'
                ;;
            rn-radar-researcher)
                PERMS=$'permission:\n  edit: deny\n  bash: deny\n  webfetch: allow\n  websearch: allow\n  task: deny\n'
                ;;
        esac
        {
            printf -- '---\ndescription: %s\nmode: %s\n' "$DESC" "$MODE"
            if [ -n "$PERMS" ]; then
                printf '%s' "$PERMS"
            fi
            printf -- '---\n\n'
            body_of "$SRC"
        } > "$DEST"
        echo "    Written: $DEST (mode: $MODE)"
    done

    echo "==> [opencode] Installing commands..."
    mkdir -p "$OC_DIR/commands"
    for cmd in rn rn-triage rn-docs rn-scaffold rn-radar; do
        local SRC="$SCRIPT_DIR/commands/$cmd.md"
        local DEST="$OC_DIR/commands/$cmd.md"
        local DESC=""
        DESC=$(awk '/^description:/{sub(/^description:[[:space:]]*/, ""); print; exit}' "$SRC")
        {
            printf -- '---\ndescription: %s\n---\n\n' "$DESC"
            body_of "$SRC"
        } > "$DEST"
        echo "    Written: $DEST"
    done

    echo "==> [opencode] Writing chat.message plugin..."
    mkdir -p "$OC_DIR/plugins"
    cat > "$OC_DIR/plugins/rn-context.js" << 'PLUGIN_EOF'
// Injects React Native context reminder when the prompt is RN-related.
// chat.message is still emitted by the opencode runtime (Plugin.trigger in
// session/prompt.ts). The public events list omits it; keep this event while
// that trigger exists.
// Kill switch: export RN_AGENT_DISABLED=1
const RN_RE = /react.native|expo|metro|hermes|eas.build|eas.update|nativewind|reanimated|navigation.*screen|screen.*navigation|expo.router|turbomodule|fabric|jsi|mmkv|flashlist|legendlist/i

export const RnContextPlugin = async () => {
  return {
    "chat.message": async (input, output) => {
      try {
        if (process.env.RN_AGENT_DISABLED === "1") return
        const text = output.parts
          .filter((p) => p.type === "text")
          .map((p) => p.text ?? "")
          .join("\n")
        if (!text || !RN_RE.test(text)) return
        output.parts.push({
          type: "text",
          text: "SYSTEM NOTE [Principal React Native Engineer]: Act as agent rn-principal. Load skill react-native-standards. Run /rn-triage (or /rn) before implementing. Read docs/MEMORIES.md and docs/TECH.md if they exist. Also read any **/docs/MEMORIES.md under a feature, shared module, or docs/flows/ unit you touch.",
        })
      } catch {
        // never break the chat flow on hook failure
      }
    },
  }
}
PLUGIN_EOF
    echo "    Done: $OC_DIR/plugins/rn-context.js"
}

# ──────────────────────────────────────────────────────────────────────────────
# Cross-agent skill directories
# ──────────────────────────────────────────────────────────────────────────────
install_cross_agent_skills() {
    echo "==> [agents] Installing cross-agent skill symlinks..."
    for skill in react-native-standards react-native-triage react-native-docs; do
        echo "    → $HOME/.agents/skills/$skill"
        ensure_symlink "$SCRIPT_DIR/skills/$skill" "$HOME/.agents/skills/$skill" "      "
    done
}

# ──────────────────────────────────────────────────────────────────────────────
# Run
# ──────────────────────────────────────────────────────────────────────────────
has_target claude   && install_claude
has_target cursor   && install_cursor
has_target opencode && install_opencode

# Cross-agent skills installed for claude and cursor targets
if has_target claude || has_target cursor; then
    install_cross_agent_skills
fi

echo ""
echo "==> Done! Principal React Native Engineer toolkit installed (target: $TARGET)"
echo ""
echo "Installed:"
echo "  Skills:   react-native-standards, react-native-triage, react-native-docs"
echo "  Agents:   rn-principal (orchestrator), rn-codebase-analyzer, rn-standards-critic, rn-radar-researcher"
echo "  Commands: /rn, /rn-triage, /rn-docs, /rn-scaffold, /rn-radar"
echo "  Hook:     detect-rn-context (auto-injects when working on RN projects)"
echo ""
echo "Restart Claude Code / Cursor / opencode to activate hooks and commands."
echo ""
echo "Quick start:"
echo "  In a React Native project:"
echo "    /rn                — route to the right workflow"
echo "    /rn-docs           — analyse and document the codebase"
echo "    /rn-docs --scope <feature-dir-or-slug>  — feature-scale FEATURE.md"
echo "    /rn-triage <task>  — triage a change before implementing"
echo "    /rn-scaffold <type> <name> — scaffold a new feature, screen, or hook"
echo "    /rn-radar          — check for ecosystem updates"
