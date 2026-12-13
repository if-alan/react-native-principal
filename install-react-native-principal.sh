#!/bin/bash
# Install the Principal React Native Engineer toolkit for Claude Code, Cursor, opencode, Antigravity,
# and Claude Desktop upload zips.
# Usage: bash install-react-native-principal.sh [--target claude|claude-desktop|cursor|opencode|antigravity|all] [--docs-root <path>]
# Works on any Mac/Linux machine. Idempotent — safe to run multiple times.
#
# What it installs:
#   Skills:   react-native-standards, react-native-triage, react-native-docs
#   Agents:   rn-principal (orchestrator), rn-codebase-analyzer, rn-standards-critic, rn-radar-researcher
#   Commands: /rn, /rn-triage, /rn-docs, /rn-scaffold, /rn-radar
#   Hook:     detect-rn-context (UserPromptSubmit / sessionStart / chat.message / PreInvocation)
#
# Strategy:
#   Claude + Cursor — symlinks (source of truth stays in this repo)
#   opencode        — copies with rewritten frontmatter (mode: subagent for agents)
#   Antigravity     — plugin bundle (~/.gemini/config/plugins/react-native-principal) with symlinked skills,
#                     slash-command skills, native-tool agent frontmatter, and PreInvocation hook
#   Claude Desktop  — upload zips in ~/.claude-desktop-uploads/ (<name>/SKILL.md). Agents and the
#                     context hook are skipped (Desktop has no sub-agents or hooks).

set -e

TARGET="all"
DOCS_ROOT_ARG=""
while [ $# -gt 0 ]; do
    case "$1" in
        --target=*) TARGET="${1#*=}" ;;
        --target)
            shift
            [ -n "${1:-}" ] || { echo "--target requires a value" >&2; exit 1; }
            TARGET="$1"
            ;;
        --docs-root=*) DOCS_ROOT_ARG="${1#*=}" ;;
        --docs-root)
            shift
            DOCS_ROOT_ARG="${1:-}"
            if [ -z "$DOCS_ROOT_ARG" ]; then
                echo "--docs-root needs a path" >&2
                exit 1
            fi
            ;;
        -h|--help)
            echo "Usage: bash install-react-native-principal.sh [--target claude|claude-desktop|cursor|opencode|antigravity|all] [--docs-root <path>]"
            exit 0
            ;;
        *) echo "Unknown option: $1 (use --target claude|claude-desktop|cursor|opencode|antigravity|all and optional --docs-root <path>)" >&2; exit 1 ;;
    esac
    shift
done

validate_target() {
    local item
    IFS=',' read -ra _targets <<< "$TARGET"
    for item in "${_targets[@]}"; do
        case "$item" in
            claude|claude-desktop|cursor|opencode|antigravity|all) ;;
            *) echo "Invalid --target '$TARGET' (use claude|claude-desktop|cursor|opencode|antigravity|all)" >&2; exit 1 ;;
        esac
    done
}
validate_target

has_target() {
    local needle="$1"
    local item
    IFS=',' read -ra _tlist <<< "$TARGET"
    for item in "${_tlist[@]}"; do
        if [ "$item" = "all" ] || [ "$item" = "$needle" ]; then
            return 0
        fi
    done
    return 1
}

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

# Print a file's content minus its leading YAML frontmatter block.
body_of() {
    awk 'NR==1 && $0=="---" {infm=1; next}
         infm==1            { if ($0=="---") infm=2; next }
         {print}' "$1"
}

# Claude Desktop rejects a zip whose root is SKILL.md. The skill folder must be the
# top entry (<name>/SKILL.md). Skip rewrite when extracted files match.
# (Duplicated from skills/install-skills.sh on purpose — each folder stays self-contained.)
CLAUDE_DESKTOP_UPLOADS_DIR="$HOME/.claude-desktop-uploads"

write_claude_desktop_skill_zip() {
    local name="$1"
    local source_dir="$2"
    local dest="$CLAUDE_DESKTOP_UPLOADS_DIR/$name.zip"
    local base
    base="$(basename "$source_dir")"
    if [ "$base" != "$name" ]; then
        echo "      ERROR: skill directory '$base' must be named '$name' (Claude requires the folder name to match SKILL.md)." >&2
        exit 1
    fi
    if ! command -v zip >/dev/null 2>&1; then
        echo "      WARNING: zip is missing. Zip the folder '$name' from its parent so the archive contains $name/SKILL.md."
        echo "      Source folder: $source_dir"
        return 0
    fi
    mkdir -p "$CLAUDE_DESKTOP_UPLOADS_DIR"
    local tmp="${dest}.tmp-${STAMP}"
    rm -f "$tmp"
    (
        cd "$(dirname "$source_dir")" || exit 1
        zip -qr -X "$tmp" "$name" -x '*.DS_Store' -x '*/.DS_Store' -x '__MACOSX/*' -x '*/__MACOSX/*'
    )
    if [ -f "$dest" ]; then
        local extracted
        extracted="$(mktemp -d "${TMPDIR:-/tmp}/claude-desktop-zip.XXXXXX")"
        if unzip -q "$dest" -d "$extracted" \
            && diff -rq -x '.DS_Store' -x '__MACOSX' "$source_dir" "$extracted/$name" >/dev/null 2>&1; then
            rm -rf "$extracted"
            rm -f "$tmp"
            echo "      Upload zip already matches, skipping → $dest"
            return 0
        fi
        rm -rf "$extracted"
    fi
    mv "$tmp" "$dest"
    echo "      Upload zip → $dest"
}

write_command_skill_zip() {
    local cmd="$1"
    local stage="$2"
    mkdir -p "$stage/$cmd"
    cp "$SCRIPT_DIR/commands/$cmd.md" "$stage/$cmd/SKILL.md"
    echo "    → $CLAUDE_DESKTOP_UPLOADS_DIR/$cmd.zip"
    write_claude_desktop_skill_zip "$cmd" "$stage/$cmd"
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
    for agent in rn-principal rn-codebase-analyzer rn-standards-critic rn-radar-researcher; do
        echo "    → $CURSOR_DIR/agents/$agent.md"
        ensure_symlink "$SCRIPT_DIR/agents/$agent.md" "$CURSOR_DIR/agents/$agent.md" "      "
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
          text: "SYSTEM NOTE [Principal React Native Engineer]: Act as agent rn-principal. Load skill react-native-standards. Run /rn-triage (or /rn) before implementing. From the project root, run react-native-docs/scripts/rn-docs-dir.sh --read and use its docs_dir. Read {docs_dir}/PRODUCT.md, STRUCTURE.md, TECH.md, MEMORIES.md, and TECH_DEBT.md when they exist — they beat the skills. Missing files do not block. Also read unit FEATURE.md and MEMORIES.md that apply to files you touch. Do not scan every unit. If none of that set exists and the app has other docs, offer once to create it with /rn-docs. If he declines, those repo docs beat the skills for this session and you do not write agent docs. Do not write agent docs into the app repo.",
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
# Antigravity — plugin (~/.gemini/config/plugins/react-native-principal)
# ──────────────────────────────────────────────────────────────────────────────
install_antigravity() {
    local PLUGIN_DIR="$HOME/.gemini/config/plugins/react-native-principal"

    echo "==> [antigravity] Installing plugin at $PLUGIN_DIR..."
    mkdir -p "$PLUGIN_DIR/skills" "$PLUGIN_DIR/agents" "$PLUGIN_DIR/hooks"

    cat > "$PLUGIN_DIR/plugin.json" << 'PLUGIN_EOF'
{
  "name": "react-native-principal",
  "displayName": "Principal React Native Engineer",
  "version": "1.0.0",
  "description": "Principal-level React Native / Expo engineering: triage-first workflow, architecture standards, external branch-aware docs, scaffolding, and stack radar.",
  "suggestedPrompts": [
    "Triage this React Native feature change before implementing",
    "Analyze and document this Expo / React Native project",
    "Scaffold a new React Native screen following project structure"
  ]
}
PLUGIN_EOF

    echo "==> [antigravity] Installing skills..."
    for skill in react-native-standards react-native-triage react-native-docs; do
        echo "    → $PLUGIN_DIR/skills/$skill"
        ensure_symlink "$SCRIPT_DIR/skills/$skill" "$PLUGIN_DIR/skills/$skill" "      "
    done

    echo "==> [antigravity] Exposing slash commands as skills..."
    for cmd in rn rn-triage rn-docs rn-scaffold rn-radar; do
        echo "    → $PLUGIN_DIR/skills/$cmd/SKILL.md"
        ensure_symlink "$SCRIPT_DIR/commands/$cmd.md" "$PLUGIN_DIR/skills/$cmd/SKILL.md" "      "
    done

    echo "==> [antigravity] Installing agents..."
    for agent in rn-principal rn-codebase-analyzer rn-standards-critic rn-radar-researcher; do
        local SRC="$SCRIPT_DIR/agents/$agent.md"
        local DEST="$PLUGIN_DIR/agents/$agent.md"
        local DESC=""
        local MAIN_AGENT="false"
        local SUBAGENT="true"
        local READONLY_LINE=""
        local TOOLS=""
        DESC=$(awk '/^description:/{sub(/^description:[[:space:]]*/, ""); print; exit}' "$SRC")
        case "$agent" in
            rn-principal)
                MAIN_AGENT="true"
                TOOLS="[read_file, edit_file, write_file, run_command, manage_task, search_web, invoke_subagent, manage_subagents, send_message, ask_question]"
                ;;
            rn-codebase-analyzer|rn-standards-critic)
                READONLY_LINE=$'readonly: true\n'
                TOOLS="[read_file, run_command]"
                ;;
            rn-radar-researcher)
                READONLY_LINE=$'readonly: true\n'
                TOOLS="[read_file, run_command, search_web]"
                ;;
        esac
        if [ -L "$DEST" ]; then
            rm "$DEST"
        fi
        {
            printf -- '---\nname: %s\ndescription: %s\nsubagent: %s\nmainAgent: %s\n' "$agent" "$DESC" "$SUBAGENT" "$MAIN_AGENT"
            if [ -n "$READONLY_LINE" ]; then
                printf '%s' "$READONLY_LINE"
            fi
            printf 'tools: %s\n---\n\n' "$TOOLS"
            body_of "$SRC"
        } > "$DEST"
        echo "    Written: $DEST (mainAgent: $MAIN_AGENT)"
    done

    echo "==> [antigravity] Installing PreInvocation hook..."
    cp "$SCRIPT_DIR/hooks/detect-rn-context.sh" "$PLUGIN_DIR/hooks/detect-rn-context.sh"
    chmod +x "$PLUGIN_DIR/hooks/detect-rn-context.sh"
    cat > "$PLUGIN_DIR/hooks.json" << 'HOOKS_EOF'
{
  "detect-rn-context": {
    "PreInvocation": [
      {
        "type": "command",
        "command": "./hooks/detect-rn-context.sh --antigravity",
        "timeout": 5
      }
    ]
  }
}
HOOKS_EOF
    echo "    Done: $PLUGIN_DIR/hooks.json"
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
# Docs folder (per machine, chosen by the user — never hard-coded)
# ──────────────────────────────────────────────────────────────────────────────

# Absolute path. Bash 3.2: no realpath, no readlink -f.
expand_docs_path() {
    local p="$1"
    local part result=""
    case "$p" in
        "~") p="$HOME" ;;
        "~/"*) p="$HOME/${p#~/}" ;;
    esac
    case "$p" in
        /*) ;;
        *) p="$(pwd)/$p" ;;
    esac
    local IFS=/
    for part in $p; do
        case "$part" in
            ""|".") ;;
            "..")
                case "$result" in
                    ""|"/") result="/" ;;
                    *) result="${result%/*}"; [ -n "$result" ] || result="/" ;;
                esac
                ;;
            *)
                if [ "$result" = "/" ] || [ -z "$result" ]; then
                    result="/$part"
                else
                    result="$result/$part"
                fi
                ;;
        esac
    done
    [ -n "$result" ] || result="/"
    # Match rn-docs-dir.sh: physical path, including when only the parent exists.
    if [ -d "$result" ]; then
        (cd "$result" && pwd -P)
        return
    fi
    local parent base
    parent="$(dirname "$result")"
    base="$(basename "$result")"
    if [ -d "$parent" ]; then
        printf '%s/%s\n' "$(cd "$parent" && pwd -P)" "$base"
    else
        printf '%s\n' "$result"
    fi
}

docs_config_file() {
    printf '%s/rn-principal/docs-root\n' "${XDG_CONFIG_HOME:-$HOME/.config}"
}

# Echo the git toplevel if $1 (or its nearest existing parent) is inside a work tree.
git_toplevel_of() {
    local dir="$1"
    while [ ! -d "$dir" ] && [ "$dir" != "/" ]; do
        dir="$(dirname "$dir")"
    done
    git -C "$dir" rev-parse --show-toplevel 2>/dev/null || true
}

# Return 0 to keep the path, 1 to skip writing it.
confirm_docs_path() {
    local path="$1"
    local toplevel
    toplevel="$(git_toplevel_of "$path")"
    if [ -z "$toplevel" ]; then
        return 0
    fi
    echo "WARNING: $path is inside the git repo $toplevel."
    echo "Docs commits would belong to that repo, not a separate docs repo."
    if [ -t 0 ]; then
        printf 'Use it anyway? [y/N] '
        local answer=""
        read -r answer || true
        case "$answer" in
            y|Y|yes|YES) return 0 ;;
            *) echo "Docs folder not changed."; return 1 ;;
        esac
    fi
    echo "Continuing because this install is non-interactive."
    return 0
}

apply_docs_permissions() {
    local path="$1"

    if has_target claude; then
        local settings="$HOME/.claude/settings.json"
        mkdir -p "$HOME/.claude"
        if [ ! -f "$settings" ]; then
            echo '{}' > "$settings"
        fi
        if require_jq_warn "$settings"; then
            local updated
            if updated="$(jq --arg path "$path" '
                .permissions.additionalDirectories =
                    ((.permissions.additionalDirectories // []) + [$path] | unique)
            ' "$settings")"; then
                printf '%s\n' "$updated" > "$settings"
                echo "    Claude: additionalDirectories includes $path"
            else
                echo "Could not update $settings. Add this path to permissions.additionalDirectories:"
                echo "  $path"
            fi
        else
            echo "Add this path to permissions.additionalDirectories in $settings:"
            echo "  $path"
        fi
    fi

    if has_target cursor; then
        local sandbox="$HOME/.cursor/sandbox.json"
        mkdir -p "$HOME/.cursor"
        if [ ! -f "$sandbox" ]; then
            printf '%s\n' '{"type":"workspace_readwrite","additionalReadwritePaths":[]}' > "$sandbox"
        fi
        if require_jq_warn "$sandbox"; then
            local updated
            if updated="$(jq --arg path "$path" '
                .additionalReadwritePaths = ((.additionalReadwritePaths // []) + [$path] | unique)
                | if .type == null then .type = "workspace_readwrite" else . end
            ' "$sandbox")"; then
                printf '%s\n' "$updated" > "$sandbox"
                echo "    Cursor: additionalReadwritePaths includes $path"
                local sandbox_type
                sandbox_type="$(jq -r '.type // "workspace_readwrite"' "$sandbox")"
                if [ "$sandbox_type" != "workspace_readwrite" ]; then
                    echo "    WARNING: sandbox.json type is '$sandbox_type'. additionalReadwritePaths applies when type is workspace_readwrite."
                fi
            else
                echo "Could not update $sandbox. Add this path to additionalReadwritePaths:"
                echo "  $path"
            fi
        else
            echo "Add this path to additionalReadwritePaths in $sandbox:"
            echo "  $path"
        fi
    fi

    if has_target antigravity; then
        echo "    Antigravity: grant access to $path when prompted (or add to Permission Grants in Settings)."
    fi
}

configure_docs_root() {
    local config_file existing="" chosen=""
    config_file="$(docs_config_file)"
    if [ -f "$config_file" ]; then
        existing="$(sed -n '1p' "$config_file" | tr -d '\r')"
        existing="$(printf '%s' "$existing" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    fi

    if [ -n "$DOCS_ROOT_ARG" ]; then
        chosen="$DOCS_ROOT_ARG"
    elif [ -n "$existing" ]; then
        chosen="$(expand_docs_path "$existing")"
        echo "==> Docs folder unchanged: $chosen"
        mkdir -p "$(dirname "$config_file")"
        if [ "$chosen" != "$existing" ]; then
            printf '%s\n' "$chosen" > "$config_file"
        fi
        mkdir -p "$chosen"
        apply_docs_permissions "$chosen"
        return 0
    elif [ -t 0 ]; then
        printf 'Folder untuk docs RN? (kosongkan untuk mengatur nanti): '
        read -r chosen || true
        if [ -z "$chosen" ]; then
            echo "Docs folder not set. Re-run with --docs-root <path>, or the agent will ask later."
            return 0
        fi
    else
        echo "==> Docs folder not set (non-interactive)."
        echo "    Re-run: bash install-react-native-principal.sh --docs-root <path>"
        echo "    Or set RN_DOCS_ROOT for one shell. The agent will ask before writing docs."
        return 0
    fi

    chosen="$(expand_docs_path "$chosen")"
    if ! confirm_docs_path "$chosen"; then
        return 0
    fi
    mkdir -p "$(dirname "$config_file")" "$chosen"
    printf '%s\n' "$chosen" > "$config_file"
    echo "==> Docs folder: $chosen"
    echo "    To change it later, re-run with --docs-root <new-path>. Existing docs are not moved."
    apply_docs_permissions "$chosen"
}

# ──────────────────────────────────────────────────────────────────────────────
# Claude Desktop — upload zips only (no agents, no hook)
# ──────────────────────────────────────────────────────────────────────────────
install_claude_desktop() {
    local skill cmd stage
    stage="$(mktemp -d "${TMPDIR:-/tmp}/claude-desktop-rn.XXXXXX")"

    echo "==> [claude-desktop] Packaging skills for upload..."
    echo "    Agents and detect-rn-context are not uploaded (Desktop has no sub-agents or hooks)."

    for skill in react-native-standards react-native-triage react-native-docs; do
        echo "    → $CLAUDE_DESKTOP_UPLOADS_DIR/$skill.zip"
        write_claude_desktop_skill_zip "$skill" "$SCRIPT_DIR/skills/$skill"
    done

    for cmd in rn rn-triage rn-docs rn-scaffold rn-radar; do
        write_command_skill_zip "$cmd" "$stage"
    done

    rm -rf "$stage"
    echo "    Upload each zip via Customize → Skills → Add → Upload skill."
    echo "    If the sidebar says Plugins, use Upload skill there. The archive root must be <name>/SKILL.md."
}

# ──────────────────────────────────────────────────────────────────────────────
# Run
# ──────────────────────────────────────────────────────────────────────────────
has_target claude          && install_claude
has_target claude-desktop  && install_claude_desktop
has_target cursor          && install_cursor
has_target opencode        && install_opencode
has_target antigravity     && install_antigravity

# Cross-agent skills installed for claude and cursor targets
if has_target claude || has_target cursor; then
    install_cross_agent_skills
fi

echo ""
configure_docs_root

echo ""
echo "==> Done! Principal React Native Engineer toolkit installed (target: $TARGET)"
echo ""
echo "Installed:"
echo "  Skills:   react-native-standards, react-native-triage, react-native-docs"
echo "  Agents:   rn-principal (orchestrator), rn-codebase-analyzer, rn-standards-critic, rn-radar-researcher"
echo "  Commands: /rn, /rn-triage, /rn-docs, /rn-scaffold, /rn-radar"
echo "  Hook:     detect-rn-context (auto-injects when working on RN projects)"
echo ""
echo "Restart Claude Code / Cursor / opencode / Antigravity to activate hooks and commands."
if has_target claude-desktop; then
    echo "Claude Desktop does not load files on disk. Upload the zips in ~/.claude-desktop-uploads/."
fi
echo ""
echo "Quick start:"
echo "  In a React Native project:"
echo "    /rn                — route to the right workflow"
echo "    /rn-docs           — analyse and document the codebase"
echo "    /rn-docs --scope <feature-dir-or-slug>  — feature-scale FEATURE.md"
echo "    /rn-triage <task>  — triage a change before implementing"
echo "    /rn-scaffold <type> <name> — scaffold a new feature, screen, or hook"
echo "    /rn-radar          — check for ecosystem updates"
