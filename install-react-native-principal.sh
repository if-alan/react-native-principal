#!/bin/bash
# Install the Principal React Native Engineer toolkit for Claude Code, Cursor, opencode, Antigravity,
# Codex, Gemini CLI, Gemini.app upload zips, and Claude Desktop upload zips.
# Codex, Gemini CLI, and Gemini.app get the skills and commands only (no sub-agents or hooks).
# Usage: bash install-react-native-principal.sh [--target claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|gemini-app|all] [--docs-root <path>] [--orchestrator <model>] [--analyzer <model>] [--implementer <model>] [--reviewer <model>] [--cursor-analyzer <id>] [--cursor-implementer <id>] [--cursor-reviewer <id>] [--cursor-project <path>] [--antigravity-analyzer <name>] [--antigravity-implementer <name>] [--antigravity-reviewer <name>] [--antigravity-researcher <name>] [--antigravity-codebase <name>] [--uninstall [--dry-run]]
# Works on any Mac/Linux machine. Idempotent — safe to run multiple times.
#
# --orchestrator / --analyzer / --implementer / --reviewer <haiku|sonnet|opus|default>  (Claude Code only)
#   Permanent models, one per role, saved in ~/.config/ai-kit/react-native-principal-models and reused by
#   later runs. orchestrator: /rn-implement. analyzer: rn-triage-analyzer. implementer:
#   rn-implementer. reviewer: rn-standards-critic (/code-review follows the critic).
#   Files with a setting are installed as copies. `default` goes back to the repo's symlink.
#
# --cursor-analyzer / --cursor-implementer / --cursor-reviewer <model-id[key=value,...]|default>  (Cursor only)
#   The same roles for Cursor, saved in ~/.config/ai-kit/react-native-principal-cursor-models. The ID is
#   written as the `model:` of the ~/.cursor/agents copy; IDs: cursor-agent --list-models. `default`
#   goes back to the repo default (cursor_default_model); `inherit` follows the session model.
#   No orchestrator flag: pick that model in Cursor's model picker.
#
# --cursor-project <path>  (Cursor only)
#   Also copy the rn agents into <path>/.cursor/agents/ (cursor-agent does not load the user folder),
#   with the same models. With --uninstall, also removes the unedited ones there. In a git repo it
#   hides them with a marked block in info/exclude (shared by all worktrees), never .gitignore.
#
# --antigravity-analyzer / --antigravity-implementer / --antigravity-reviewer / --antigravity-researcher /
# --antigravity-codebase <"Gemini Name (Effort)"|inherit|default>  (Antigravity only)
#   One per agent except rn-principal, which follows the session model. Saved in
#   ~/.config/ai-kit/react-native-principal-antigravity-models. researcher: rn-radar-researcher.
#   codebase: rn-codebase-analyzer. The other three are the same roles as above.
#   Names: second column of `agy models`. The name goes into the agent's description, which tells the
#   calling agent what to pass to invoke_subagent: frontmatter `model:` takes only tiers and would
#   override that. `default` goes back to antigravity_default_model; `inherit` follows the session model.
#   No orchestrator flag: use /model or agy --model.
#
# What it installs:
#   Skills:   react-native-standards, react-native-triage, react-native-docs
#   Agents:   rn-principal (orchestrator), rn-triage-analyzer, rn-implementer, rn-codebase-analyzer,
#             rn-standards-critic, rn-radar-researcher
#   Commands: /rn, /rn-implement, /rn-docs, /rn-scaffold, /rn-radar
#   Hook:     detect-rn-context (UserPromptSubmit / sessionStart / chat.message / PreInvocation)
#
# Strategy:
#   Claude          — symlinks (source of truth stays in this repo); copies for files with a model setting
#   Cursor          — skill/command symlinks; agents are copies with `model:` set from a Cursor model
#                     setting or the repo default, and removed for agents that have neither
#   opencode        — copies with rewritten frontmatter (mode: subagent for agents)
#   Antigravity     — plugin bundle (~/.gemini/config/plugins/react-native-principal) with symlinked skills,
#                     slash-command skills, native-tool agent frontmatter (sub-agent model named in `description`), and
#                     PreInvocation hook
#   Claude Desktop  — upload zips in ~/.claude-desktop-uploads/ (<name>/SKILL.md). Agents and the
#                     context hook are skipped (Desktop has no sub-agents or hooks).

set -e

TARGET="all"
UNINSTALL=false
DRY_RUN=false
DOCS_ROOT_ARG=""
CURSOR_PROJECT=""

# Permanent model per role. FLAG_<role>: this run's flag. MODEL_<role>: the model to install.
MODEL_ROLES="orchestrator analyzer implementer reviewer"
MODEL_FLAGS="--orchestrator, --analyzer, --implementer, --reviewer"
MODEL_FLAGS_USED=false
for role in $MODEL_ROLES; do
    printf -v "FLAG_$role" '%s' ""
    printf -v "MODEL_$role" '%s' ""
done

# $1 = --<role>, $2 = its value.
set_model_flag() {
    case "$2" in
        haiku|sonnet|opus|default) ;;
        *) echo "Invalid $1 '$2' (use haiku|sonnet|opus|default)" >&2; exit 1 ;;
    esac
    printf -v "FLAG_${1#--}" '%s' "$2"
    MODEL_FLAGS_USED=true
}

# The same for Cursor, where a role takes any model ID. No orchestrator: Cursor command
# files have no `model` field.
CURSOR_MODEL_ROLES="analyzer implementer reviewer"
CURSOR_MODEL_FLAGS="--cursor-analyzer, --cursor-implementer, --cursor-reviewer"
CURSOR_MODEL_FLAGS_USED=false
for role in $CURSOR_MODEL_ROLES; do
    printf -v "CURSOR_FLAG_$role" '%s' ""
    printf -v "CURSOR_MODEL_$role" '%s' ""
done

# A model ID with optional [key=value,...]. The strict character set keeps the value safe
# to write into YAML and to pass to awk -v.
valid_cursor_model() {
    local LC_ALL=C
    local param='[A-Za-z0-9_-]+=[A-Za-z0-9._-]+'
    local re="^[A-Za-z0-9][A-Za-z0-9._-]*(\\[$param(,$param)*\\])?\$"
    [[ "$1" =~ $re ]]
}

# $1 = --cursor-<role>, $2 = its value.
set_cursor_model_flag() {
    case "$2" in
        haiku|sonnet|opus)
            echo "Invalid $1 '$2': that is a Claude alias. Use a Cursor model ID (cursor-agent --list-models)." >&2
            exit 1
            ;;
    esac
    if ! valid_cursor_model "$2"; then
        echo "Invalid $1 '$2' (use a model ID from cursor-agent --list-models, optionally with [key=value,...], or default)" >&2
        exit 1
    fi
    printf -v "CURSOR_FLAG_${1#--cursor-}" '%s' "$2"
    CURSOR_MODEL_FLAGS_USED=true
}

# The same for Antigravity, where a role takes a Gemini display name. No orchestrator: skills
# have no `model` field.
AGY_MODEL_ROLES="analyzer implementer reviewer researcher codebase"
AGY_MODEL_FLAGS="--antigravity-analyzer, --antigravity-implementer, --antigravity-reviewer, --antigravity-researcher, --antigravity-codebase"
AGY_MODEL_FLAGS_USED=false
for role in $AGY_MODEL_ROLES; do
    printf -v "AGY_FLAG_$role" '%s' ""
    printf -v "AGY_MODEL_$role" '%s' ""
done

# `inherit` or a display name such as "Gemini Neon (High)". The strict shape keeps the value
# safe to write into the YAML description.
valid_agy_model() {
    local LC_ALL=C
    local re='^Gemini( [A-Za-z0-9.]+)+ \((Low|Medium|High|XHigh)\)$'
    [ "$1" = "inherit" ] || [[ "$1" =~ $re ]]
}

# $1 = --antigravity-<role>, $2 = its value.
set_agy_model_flag() {
    if [ "$2" != "default" ] && ! valid_agy_model "$2"; then
        echo "Invalid $1 '$2' (use a quoted Gemini name from the second column of \`agy models\`, such as \"Gemini Neon (High)\", or inherit or default). Model IDs, tiers, Claude models, and Orchestrator do not work here." >&2
        exit 1
    fi
    printf -v "AGY_FLAG_${1#--antigravity-}" '%s' "$2"
    AGY_MODEL_FLAGS_USED=true
}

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
        --orchestrator=*|--analyzer=*|--implementer=*|--reviewer=*) set_model_flag "${1%%=*}" "${1#*=}" ;;
        --orchestrator|--analyzer|--implementer|--reviewer)
            set_model_flag "$1" "${2:-}"
            shift
            ;;
        --cursor-analyzer=*|--cursor-implementer=*|--cursor-reviewer=*) set_cursor_model_flag "${1%%=*}" "${1#*=}" ;;
        --cursor-analyzer|--cursor-implementer|--cursor-reviewer)
            set_cursor_model_flag "$1" "${2:-}"
            shift
            ;;
        --cursor-project=*|--cursor-project)
            if [ "$1" = "--cursor-project" ]; then
                CURSOR_PROJECT="${2:-}"
                shift
            else
                CURSOR_PROJECT="${1#*=}"
            fi
            [ -n "$CURSOR_PROJECT" ] || { echo "--cursor-project needs a path" >&2; exit 1; }
            ;;
        --cursor-orchestrator|--cursor-orchestrator=*)
            echo "There is no --cursor-orchestrator: Cursor command files have no model field. Pick the orchestrator model in Cursor's model picker." >&2
            exit 1
            ;;
        --antigravity-analyzer=*|--antigravity-implementer=*|--antigravity-reviewer=*|--antigravity-researcher=*|--antigravity-codebase=*) set_agy_model_flag "${1%%=*}" "${1#*=}" ;;
        --antigravity-analyzer|--antigravity-implementer|--antigravity-reviewer|--antigravity-researcher|--antigravity-codebase)
            set_agy_model_flag "$1" "${2:-}"
            shift
            ;;
        --antigravity-orchestrator|--antigravity-orchestrator=*)
            echo "There is no --antigravity-orchestrator: Antigravity skills have no model field. Pick the orchestrator model with /model or agy --model." >&2
            exit 1
            ;;
        --uninstall) UNINSTALL=true ;;
        --dry-run) DRY_RUN=true ;;
        -h|--help)
            echo "Usage: bash install-react-native-principal.sh [--target claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|gemini-app|all] [--docs-root <path>] [--orchestrator <model>] [--analyzer <model>] [--implementer <model>] [--reviewer <model>] [--cursor-analyzer <id>] [--cursor-implementer <id>] [--cursor-reviewer <id>] [--cursor-project <path>] [--antigravity-analyzer <name>] [--antigravity-implementer <name>] [--antigravity-reviewer <name>] [--antigravity-researcher <name>] [--antigravity-codebase <name>] [--uninstall [--dry-run]]"
            exit 0
            ;;
        *) echo "Unknown option: $1 (use --target claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|gemini-app|all and optional --docs-root <path>)" >&2; exit 1 ;;
    esac
    shift
done

if $DRY_RUN && ! $UNINSTALL; then
    echo "--dry-run only works together with --uninstall" >&2
    exit 1
fi
if $UNINSTALL && [ -n "$DOCS_ROOT_ARG" ]; then
    echo "--docs-root cannot be combined with --uninstall" >&2
    exit 1
fi

validate_target() {
    local item
    IFS=',' read -ra _targets <<< "$TARGET"
    for item in "${_targets[@]}"; do
        case "$item" in
            claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|gemini-app|all) ;;
            *) echo "Invalid --target '$TARGET' (use claude|claude-desktop|cursor|opencode|antigravity|codex|gemini|gemini-app|all)" >&2; exit 1 ;;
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

if $MODEL_FLAGS_USED; then
    if $UNINSTALL; then
        echo "Model flags ($MODEL_FLAGS) cannot be used with --uninstall" >&2
        exit 1
    fi
    if ! has_target claude; then
        echo "Model flags ($MODEL_FLAGS) only apply to the claude target (got --target $TARGET)" >&2
        exit 1
    fi
fi

if $CURSOR_MODEL_FLAGS_USED; then
    if $UNINSTALL; then
        echo "Model flags ($CURSOR_MODEL_FLAGS) cannot be used with --uninstall" >&2
        exit 1
    fi
    if ! has_target cursor; then
        echo "Model flags ($CURSOR_MODEL_FLAGS) only apply to the cursor target (got --target $TARGET)" >&2
        exit 1
    fi
fi

if $AGY_MODEL_FLAGS_USED; then
    if $UNINSTALL; then
        echo "Model flags ($AGY_MODEL_FLAGS) cannot be used with --uninstall" >&2
        exit 1
    fi
    if ! has_target antigravity; then
        echo "Model flags ($AGY_MODEL_FLAGS) only apply to the antigravity target (got --target $TARGET)" >&2
        exit 1
    fi
fi

if [ -n "$CURSOR_PROJECT" ]; then
    if ! has_target cursor; then
        echo "--cursor-project only applies to the cursor target (got --target $TARGET)" >&2
        exit 1
    fi
    if [ ! -d "$CURSOR_PROJECT" ]; then
        echo "--cursor-project: not a directory: $CURSOR_PROJECT" >&2
        exit 1
    fi
    CURSOR_PROJECT="$(CDPATH='' cd -- "$CURSOR_PROJECT" && pwd -P)"
    for dir in "$HOME/.cursor/agents" "$(dirname "$0")/agents"; do
        if [ "$CURSOR_PROJECT/.cursor/agents" -ef "$dir" ]; then
            echo "--cursor-project: $CURSOR_PROJECT/.cursor/agents is $dir; pick a project folder." >&2
            exit 1
        fi
    done
fi

# ── Permanent model settings (Claude Code) ───────────────────────────────
MODELS_FILE="$HOME/.config/ai-kit/react-native-principal-models"
# A pristine copy of each file generated for a setting: tells ours from a hand edit.
MODEL_COPIES_DIR="$HOME/.config/ai-kit/react-native-principal-copies"

# True when $2 is still exactly what was generated for $1 (path under ~/.claude).
model_copy_unchanged() {
    [ -f "$2" ] && [ ! -L "$2" ] && cmp -s "$MODEL_COPIES_DIR/$1" "$2"
}

# Cursor's settings and copies are separate: an older installer drops keys it does not know from
# the Claude file, and a Claude uninstall deletes that file.
CURSOR_MODELS_FILE="$HOME/.config/ai-kit/react-native-principal-cursor-models"
CURSOR_COPIES_DIR="$HOME/.config/ai-kit/react-native-principal-cursor-copies"
# Records for --cursor-project copies, one folder per project path. Kept apart from the folder
# above, which an uninstall empties.
CURSOR_PROJECT_COPIES_DIR="$HOME/.config/ai-kit/react-native-principal-cursor-project-copies"
CURSOR_AGENTS="rn-principal rn-triage-analyzer rn-implementer rn-codebase-analyzer rn-standards-critic rn-radar-researcher"

# True when $2 is still exactly what was generated for agent file $1. $3 = records folder.
cursor_copy_unchanged() {
    [ -f "$2" ] && [ ! -L "$2" ] && cmp -s "${3:-$CURSOR_COPIES_DIR}/$1" "$2"
}

# Repo default Cursor model for agent $1; nothing for an agent that follows the session model.
cursor_default_model() {
    case "$1" in
        rn-triage-analyzer|rn-implementer|rn-codebase-analyzer) echo "grok-4.7-medium" ;;
        rn-standards-critic|rn-radar-researcher) echo "grok-4.7-high" ;;
    esac
}

# Antigravity's settings. The uninstall compares against a reference install in an empty home:
# the exported path lets that run write the same agents as this one.
AGY_MODELS_FILE="$HOME/.config/ai-kit/react-native-principal-antigravity-models"
if $UNINSTALL; then
    export AI_KIT_UNINSTALL_AGY_MODELS="$AGY_MODELS_FILE"
else
    AGY_MODELS_FILE="${AI_KIT_UNINSTALL_AGY_MODELS:-$AGY_MODELS_FILE}"
fi

# Repo default Antigravity model for agent $1; nothing for an agent that follows the session model.
antigravity_default_model() {
    case "$1" in
        rn-triage-analyzer|rn-radar-researcher|rn-codebase-analyzer) echo "Gemini Neon (Medium)" ;;
        rn-implementer) echo "Gemini Helium (High)" ;;
        rn-standards-critic) echo "Gemini Carbon (Medium)" ;;
    esac
}

# Print file $1 with its frontmatter `model:` line removed.
without_model_line() {
    awk 'NR==1 && $0=="---" {infm=1; print; next}
         infm==1 && $0=="---" {infm=0; print; next}
         infm==1 && /^model:/ {next}
         {print}' "$1"
}

docs_config_file() {
    printf '%s/rn-principal/docs-root\n' "${XDG_CONFIG_HOME:-$HOME/.config}"
}

UNINSTALL_NAME="react-native-principal"
# Tool folders that keep a shared ~/.agents/skills link alive.
UNINSTALL_AGENTS_USERS=".claude/skills .cursor/skills"
# "shared config|script its hook runs"
UNINSTALL_HOOKS=(
    ".claude/settings.json|.claude/scripts/detect-rn-context.sh"
    ".cursor/hooks.json|.cursor/hooks/detect-rn-context-rn.sh"
)

# The docs folder setting and its write permissions. The docs themselves are never touched.
uninstall_extra() {
    local config docs_root dir copy
    uninstall_rn_triage_command
    if has_target antigravity; then
        unlink_t3_antigravity_plugins
        if [ -f "$AGY_MODELS_FILE" ]; then uninstall_remove "$AGY_MODELS_FILE"; fi
    fi
    # Model copies and the saved choice must be removed even when the docs config
    # is already gone: the docs-config check below returns early.
    if has_target claude; then
        if [ -f "$MODELS_FILE" ]; then uninstall_remove "$MODELS_FILE"; fi
        if ! $DRY_RUN && [ -d "$MODEL_COPIES_DIR" ]; then
            for copy in "$MODEL_COPIES_DIR"/*/*; do
                rm -f "$copy"
            done
            rmdir "$MODEL_COPIES_DIR"/* "$MODEL_COPIES_DIR" 2>/dev/null || true
        fi
    fi
    if has_target cursor; then
        if [ -f "$CURSOR_MODELS_FILE" ]; then uninstall_remove "$CURSOR_MODELS_FILE"; fi
        if ! $DRY_RUN && [ -d "$CURSOR_COPIES_DIR" ]; then
            rm -f "$CURSOR_COPIES_DIR"/*
            rmdir "$CURSOR_COPIES_DIR" 2>/dev/null || true
        fi
        if [ -n "$CURSOR_PROJECT" ]; then uninstall_cursor_project; fi
    fi
    config="$(docs_config_file)"
    if uninstall_gone "$config"; then return 0; fi
    docs_root="$(sed -n '1p' "$config" | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    if [ -n "$docs_root" ]; then
        if has_target claude && [ -f "$HOME/.claude/settings.json" ]; then
            uninstall_edit_json "$HOME/.claude/settings.json" "the docs folder permission ($docs_root)" "$docs_root" \
                'if .permissions.additionalDirectories? then .permissions.additionalDirectories -= [$v] else . end' || true
        fi
        if has_target cursor && [ -f "$HOME/.cursor/sandbox.json" ]; then
            uninstall_edit_json "$HOME/.cursor/sandbox.json" "the docs folder permission ($docs_root)" "$docs_root" \
                'if .additionalReadwritePaths? then .additionalReadwritePaths -= [$v] else . end' || true
        fi
    fi
    for dir in .claude/skills .cursor/skills .config/opencode/skills .gemini/config/plugins/react-native-principal/skills; do
        if ! uninstall_gone "$HOME/$dir/react-native-docs"; then
            uninstall_keep "$config" "still used by ~/$dir/react-native-docs"
            return 0
        fi
    done
    uninstall_remove "$config"
    echo "    Docs in $docs_root are left untouched."
}

# The --cursor-project block in the repo's info/exclude, which all its worktrees share.
EXCLUDE_BEGIN="# >>> react-native-principal"
EXCLUDE_END="# <<< react-native-principal"
EXCLUDE_PATTERN="**/.cursor/agents/rn-*"

# Prints the info/exclude path for folder $1; fails when $1 is not in a git work tree.
project_exclude_file() {
    local path
    [ "$(git -C "$1" rev-parse --is-inside-work-tree 2>/dev/null)" = "true" ] || return 1
    path="$(git -C "$1" rev-parse --git-path info/exclude)" || return 1
    case "$path" in
        /*) echo "$path" ;;
        *) echo "$1/$path" ;;
    esac
}

add_project_exclude() {
    local file tracked
    if ! file="$(project_exclude_file "$CURSOR_PROJECT")"; then
        echo "    Not a git repo: no exclude entry added."
        return 0
    fi
    tracked="$(git -C "$CURSOR_PROJECT" ls-files -- '.cursor/agents/rn-*')"
    if [ -n "$tracked" ]; then
        echo "    The project tracks .cursor/agents/rn-* files: no exclude entry added."
        return 0
    fi
    if [ -f "$file" ] && grep -qxF "$EXCLUDE_BEGIN" "$file"; then
        echo "    Already hidden from git by $file, skipping."
        return 0
    fi
    mkdir -p "$(dirname "$file")"
    # Keep the block off an unterminated last line.
    if [ -s "$file" ] && [ -n "$(tail -c 1 "$file")" ]; then echo >> "$file"; fi
    printf '%s\n' "$EXCLUDE_BEGIN" "$EXCLUDE_PATTERN" "$EXCLUDE_END" >> "$file"
    echo "    Hidden from git: added $EXCLUDE_PATTERN to $file (shared by all worktrees)."
}

# Drop the block, unless another installed project (a worktree or subfolder) shares the file.
remove_project_exclude() {
    local file record other other_file rest
    file="$(project_exclude_file "$CURSOR_PROJECT")" || return 0
    [ -f "$file" ] || return 0
    grep -qxF "$EXCLUDE_BEGIN" "$file" && grep -qxF "$EXCLUDE_END" "$file" || return 0
    while IFS= read -r record; do
        other="$(dirname "${record#"$CURSOR_PROJECT_COPIES_DIR"}")"
        [ "$other" != "$CURSOR_PROJECT" ] && [ -f "$other/.cursor/agents/$(basename "$record")" ] || continue
        other_file="$(project_exclude_file "$other")" || continue
        if [ "$other_file" -ef "$file" ]; then
            uninstall_keep "$file" "exclude block still used by $other"
            return 0
        fi
    done < <(find "$CURSOR_PROJECT_COPIES_DIR" -type f -name 'rn-*.md' 2>/dev/null)
    if $DRY_RUN; then
        echo "    Would remove the react-native-principal block from $file"
        return 0
    fi
    rest="$(mktemp)"
    awk -v b="$EXCLUDE_BEGIN" -v e="$EXCLUDE_END" '$0==b{skip=1} !skip{print} $0==e{skip=0}' "$file" > "$rest"
    cat "$rest" > "$file"
    rm -f "$rest"
    echo "    Removed the react-native-principal block from $file"
}

# Remove the --cursor-project copies that are still as written. Edited files and links are kept.
uninstall_cursor_project() {
    local records="$CURSOR_PROJECT_COPIES_DIR$CURSOR_PROJECT" agent name target dir
    for agent in $CURSOR_AGENTS; do
        name="$agent.md"
        target="$CURSOR_PROJECT/.cursor/agents/$name"
        if [ -e "$target" ] || [ -L "$target" ]; then
            if ! cursor_copy_unchanged "$name" "$target" "$records"; then
                uninstall_keep "$target" "edited, or not written by this installer"
                continue
            fi
            uninstall_remove "$target"
        fi
        if ! $DRY_RUN; then rm -f "$records/$name"; fi
    done
    remove_project_exclude
    if $DRY_RUN; then return 0; fi
    dir="$records"
    while [[ "$dir" == "$CURSOR_PROJECT_COPIES_DIR"* ]] && rmdir "$dir" 2>/dev/null; do
        dir="$(dirname "$dir")"
    done
}

# /rn-triage was the workflow command. It is now /rn-implement, and react-native-triage stays as the
# gate-only skill. Prints the files an earlier install left for the selected targets, one per line:
# a link into this folder, or a generated copy with the old command's markers. Anything else is the
# user's own file and is reported on stderr, never listed.
stale_rn_triage_files() {
    local paths=() p
    if has_target claude; then paths+=("$HOME/.claude/commands/rn-triage.md"); fi
    if has_target cursor; then paths+=("$HOME/.cursor/commands/rn-triage.md"); fi
    if has_target opencode; then paths+=("$HOME/.config/opencode/commands/rn-triage.md"); fi
    if has_target antigravity; then
        paths+=("$HOME/.gemini/config/plugins/react-native-principal/skills/rn-triage/SKILL.md")
    fi
    if has_target codex; then paths+=("$HOME/.codex/prompts/rn-triage.md"); fi
    if has_target gemini; then paths+=("$HOME/.gemini/commands/rn-triage.toml"); fi
    if has_target claude-desktop; then paths+=("$HOME/.claude-desktop-uploads/rn-triage.zip"); fi
    if has_target gemini-app; then paths+=("$HOME/.gemini/gemini-app-uploads/rn-triage.zip"); fi
    for p in ${paths[@]+"${paths[@]}"}; do
        if [ ! -e "$p" ] && [ ! -L "$p" ]; then continue; fi
        if is_our_rn_triage "$p"; then
            printf '%s\n' "$p"
        else
            echo "    Kept: $p (not created by this installer)" >&2
        fi
    done
}

is_our_rn_triage() {
    local source="$UNINSTALL_ROOT/commands/rn-triage.md"
    if [ -L "$1" ]; then
        [ "$(readlink "$1")" = "$source" ]
        return
    fi
    [ -f "$1" ] || return 1
    case "$1" in
        *.toml)
            [ "$(sed 1d "$1")" = "$(printf 'prompt = """\nRead and follow %s and apply it to this task.\n"""' "$source")" ]
            ;;
        *.zip)
            [ "$(unzip -Z1 "$1" 2>/dev/null | grep -cv '/$')" = "1" ] \
                && unzip -p "$1" 2>/dev/null | has_rn_triage_markers
            ;;
        *) has_rn_triage_markers < "$1" ;;
    esac
}

# Every published version of the old command had all three.
has_rn_triage_markers() {
    awk '/^# \/rn-triage$/ { a = 1 }
         index($0, "agents/rn-standards-critic.md") { b = 1 }
         index($0, "react-native-triage/SKILL.md") { c = 1 }
         END { exit !(a && b && c) }'
}

# Install pass.
retire_rn_triage_command() {
    local p
    while IFS= read -r p; do
        [ -n "$p" ] || continue
        rm -f "$p"
        echo "    Removed retired command: $p"
        case "$p" in */rn-triage/SKILL.md) rmdir "$(dirname "$p")" 2>/dev/null || true ;; esac
    done < <(stale_rn_triage_files)
}

# Uninstall pass, for an install that was never upgraded.
uninstall_rn_triage_command() {
    local p
    while IFS= read -r p; do
        [ -n "$p" ] || continue
        if ! uninstall_gone "$p"; then uninstall_remove "$p"; fi
    done < <(stale_rn_triage_files)
}

# A model copy differs from what the reference run writes, so it is matched and removed here.
uninstall_held() {
    local name
    case "$1" in
        # Cursor's records decide what is ours: uninstall_extra removes them after the matching.
        .config/ai-kit/react-native-principal-cursor-copies/*) return 0 ;;
        .claude/agents/*|.claude/commands/*)
            if model_copy_unchanged "${1#.claude/}" "$HOME/$1"; then
                uninstall_remove "$HOME/$1"
                return 0
            fi
            ;;
        .cursor/agents/*)
            name="${1#.cursor/agents/}"
            # The second test matches a copy from an older installer: no `model:` line, no record.
            if cursor_copy_unchanged "$name" "$HOME/$1" \
                || { [ -f "$HOME/$1" ] && [ ! -L "$HOME/$1" ] \
                    && without_model_line "$UNINSTALL_ROOT/agents/$name" | cmp -s - "$HOME/$1"; }; then
                uninstall_remove "$HOME/$1"
                return 0
            fi
            ;;
    esac
    return 1
}

# Windows platform helpers (identical in every installer so each folder stays self-contained).
is_windows() {
    case "$(uname -s)" in
        MINGW*|MSYS*|CYGWIN*) return 0 ;;
    esac
    return 1
}

make_dir_link() {
    local source="$1" target="$2"
    if is_windows; then
        MSYS_NO_PATHCONV=1 cmd.exe /c mklink /J "$(cygpath -w "$target")" "$(cygpath -w "$source")" >/dev/null
    else
        ln -s "$source" "$target"
    fi
}

managed_copy_record() {
    case "$1" in
        "$HOME/"*) printf '%s/.config/ai-kit/managed-copies/%s\n' "$HOME" "${1#"$HOME"/}" ;;
    esac
}

write_windows_hook_wrapper() {
    local sh_path="$1"
    local cmd_path="${sh_path%.sh}.cmd"
    printf '%s\r\n' \
        '@echo off' \
        'setlocal' \
        'set "B="' \
        'if exist "%ProgramFiles%\Git\bin\bash.exe" set "B=%ProgramFiles%\Git\bin\bash.exe"' \
        'if not defined B if exist "%ProgramFiles(x86)%\Git\bin\bash.exe" set "B=%ProgramFiles(x86)%\Git\bin\bash.exe"' \
        'if not defined B if exist "%LocalAppData%\Programs\Git\bin\bash.exe" set "B=%LocalAppData%\Programs\Git\bin\bash.exe"' \
        'if not defined B if exist "%UserProfile%\scoop\apps\git\current\bin\bash.exe" set "B=%UserProfile%\scoop\apps\git\current\bin\bash.exe"' \
        'if not defined B for /f "delims=" %%G in ('"'"'where git.exe 2^>nul'"'"') do if not defined B if exist "%%~dpG..\bin\bash.exe" set "B=%%~dpG..\bin\bash.exe"' \
        'if not defined B (' \
        '    if "%~1"=="--antigravity" echo {}' \
        '    exit /b 0' \
        ')' \
        '"%B%" "%~dpn0.sh" %*' \
        'exit /b %ERRORLEVEL%' > "$cmd_path"
}

has_zip_tool() {
    command -v zip >/dev/null 2>&1 || { is_windows && command -v powershell.exe >/dev/null 2>&1 && command -v cygpath >/dev/null 2>&1; }
}

create_zip_dotnet() {
    local src_dir="$1" dest_zip="$2" prefix="${3:-}"
    AI_KIT_ZIP_SRC="$(cygpath -w "$src_dir")" \
    AI_KIT_ZIP_DST="$(cygpath -w "$dest_zip")" \
    AI_KIT_ZIP_PFX="$prefix" \
    powershell.exe -NoProfile -NonInteractive -Command '
        $ErrorActionPreference = "Stop"
        Add-Type -AssemblyName System.IO.Compression
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $src = (Get-Item -LiteralPath $env:AI_KIT_ZIP_SRC).FullName.TrimEnd("\")
        $dst = $env:AI_KIT_ZIP_DST
        $pfx = $env:AI_KIT_ZIP_PFX
        $zip = [System.IO.Compression.ZipFile]::Open($dst, [System.IO.Compression.ZipArchiveMode]::Create)
        try {
            foreach ($f in Get-ChildItem -LiteralPath $src -Recurse -File -Force) {
                $rel = $f.FullName.Substring($src.Length + 1) -replace "\\", "/"
                if ($rel -match "(^|/)(\.DS_Store|__MACOSX(/|$))") { continue }
                $entry = if ($pfx) { "$pfx/$rel" } else { $rel }
                [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, $entry, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
            }
        } finally {
            $zip.Dispose()
        }
    '
}

# T3 Code runs Antigravity with its own profile, which reads plugins only from <profile>/config/plugins.
# Identical in every installer that writes Antigravity plugins.
T3_AGY_PROFILES="$HOME/.t3/userdata/providers/antigravity"
T3_AGY_PLUGINS_SRC="$HOME/.gemini/config/plugins"

# Link each existing T3 Code profile's config/plugins to the shared plugin folder.
# Only profiles that already have a config folder are touched. A real folder is never replaced.
link_t3_antigravity_plugins() {
    local profile config plugins
    [ -d "$T3_AGY_PROFILES" ] || return 0
    for profile in "$T3_AGY_PROFILES"/*/; do
        config="${profile%/}/config"
        [ -d "$config" ] || continue
        plugins="$config/plugins"
        if [ -L "$plugins" ] && { [ "$(readlink "$plugins")" = "$T3_AGY_PLUGINS_SRC" ] || [ "$plugins" -ef "$T3_AGY_PLUGINS_SRC" ]; }; then
            echo "    T3 Code profile already linked: $plugins"
        elif [ -e "$plugins" ] || [ -L "$plugins" ]; then
            echo "    WARNING: $plugins exists and does not link to $T3_AGY_PLUGINS_SRC. Left unchanged."
        else
            mkdir -p "$T3_AGY_PLUGINS_SRC"
            make_dir_link "$T3_AGY_PLUGINS_SRC" "$plugins"
            echo "    Linked T3 Code profile plugins: $plugins → $T3_AGY_PLUGINS_SRC"
        fi
    done
}

# True while any plugin file is left in the shared folder. plugin.json manifests do not count:
# the uninstall removes a manifest once its own plugin folder is empty.
t3_plugins_in_use() {
    local entry
    while IFS= read -r entry; do
        if ! uninstall_gone "$entry"; then return 0; fi
    done < <(find "$T3_AGY_PLUGINS_SRC" ! -type d ! -name .DS_Store ! -name plugin.json 2>/dev/null)
    return 1
}

# Uninstall pass only. Removes a T3 link that points at the shared folder, unless another
# installed component still has plugin files there.
unlink_t3_antigravity_plugins() {
    local profile plugins
    [ -d "$T3_AGY_PROFILES" ] || return 0
    for profile in "$T3_AGY_PROFILES"/*/; do
        plugins="${profile%/}/config/plugins"
        if [ ! -L "$plugins" ] || { [ "$(readlink "$plugins")" != "$T3_AGY_PLUGINS_SRC" ] && [ ! "$plugins" -ef "$T3_AGY_PLUGINS_SRC" ]; }; then continue; fi
        if uninstall_gone "$plugins"; then continue; fi
        if t3_plugins_in_use; then
            uninstall_keep "$plugins" "other ai-kit plugins still use the shared plugin folder"
        else
            uninstall_remove "$plugins"
        fi
    done
}

# >>> uninstall helpers >>>
# Identical in every installer on purpose: each folder stays self-contained.
#
# --uninstall runs this same installer into an empty temporary HOME to learn what it
# creates, then removes only what matches from the real HOME. No second file list to
# keep in sync. Anything that differs (edited, or from another version) is kept.
# Folders are never deleted, only reported when they end up empty.
UNINSTALL_SELF="$0"
UNINSTALL_ROOT="$(cd "$(dirname "$0")" && pwd)"
UNINSTALL_STAMP="${AI_KIT_UNINSTALL_STAMP:-$(date +%Y%m%d-%H%M%S)}"
UNINSTALL_REMOVED=0
UNINSTALL_KEPT=0
UNINSTALL_BACKUPS=()

# True when a path is absent, or a dry run already listed it for removal.
uninstall_gone() {
    if [ ! -e "$1" ] && [ ! -L "$1" ]; then return 0; fi
    grep -qxF -- "$1" "$UNINSTALL_PLAN"
}

uninstall_keep() {
    echo "    Kept: $1 ($2)"
    UNINSTALL_KEPT=$((UNINSTALL_KEPT + 1))
}

uninstall_remove() {
    local backup
    if $DRY_RUN; then
        echo "    Would remove: $1"
    else
        rm -f "$1"
        echo "    Removed: $1"
    fi
    printf '%s\n' "$1" >> "$UNINSTALL_PLAN"
    UNINSTALL_REMOVED=$((UNINSTALL_REMOVED + 1))
    for backup in "$1".bak-*; do
        if [ -e "$backup" ]; then UNINSTALL_BACKUPS+=("$backup"); fi
    done
}

# Apply a jq filter ($v = value) to a shared config file, with a backup.
# Returns 1 when the file could not be handled, so callers can keep what it points to.
uninstall_edit_json() {
    local file="$1" what="$2" value="$3" filter="$4" before after backup
    if ! command -v jq >/dev/null 2>&1; then
        echo "    WARNING: jq is not installed. Remove $what from $file by hand, then re-run."
        return 1
    fi
    if ! before="$(jq . "$file" 2>/dev/null)" || ! after="$(jq --arg v "$value" "$filter" "$file" 2>/dev/null)"; then
        echo "    WARNING: could not parse $file. Remove $what from it by hand, then re-run."
        return 1
    fi
    before="${before//$'\r'/}"
    after="${after//$'\r'/}"
    if [ "$before" = "$after" ]; then return 0; fi
    UNINSTALL_REMOVED=$((UNINSTALL_REMOVED + 1))
    if $DRY_RUN; then
        echo "    Would remove $what from $file"
        return 0
    fi
    backup="$file.bak-$UNINSTALL_STAMP"
    if [ ! -e "$backup" ]; then cp -p "$file" "$backup"; fi
    # Redirect instead of mv, so a symlinked config and its permissions survive.
    printf '%s\n' "$after" > "$file"
    echo "    Removed $what from $file (backup: $backup)"
}

# Drop hook entries whose command runs $v (or its Windows .cmd wrapper), in Claude (nested) and Cursor (flat) layouts.
UNINSTALL_HOOK_FILTER='
    def norm: ((.command? // "") | tostring | gsub("\\\\"; "/"));
    def mine: (norm | contains($v) or (($v | endswith(".sh")) and contains($v | sub("\\.sh$"; ".cmd"))));
    def clean:
        if type == "array" then
            map(select(mine | not)
                | if ((.hooks? // null) | type) == "array" and (.hooks | any(.[]; mine))
                  then (.hooks |= map(select(mine | not))) | select(.hooks | length > 0)
                  else . end)
        else . end;
    if (.hooks? | type) == "object" then
        .hooks |= with_entries(.value as $old | .value |= clean
            | select(.value != [] or $old == []))
    else . end'

uninstall_same_zip() {
    local pair
    pair="$(mktemp -d "$UNINSTALL_WORK/zip.XXXXXX")"
    unzip -q "$1" -d "$pair/a" 2>/dev/null && unzip -q "$2" -d "$pair/b" 2>/dev/null \
        && diff -rq "$pair/a" "$pair/b" >/dev/null 2>&1
}

# Generated files can embed the HOME they were written for; compare with it swapped back.
uninstall_same_file() {
    local home_escaped
    if cmp -s "$1" "$2"; then return 0; fi
    case "$1" in *.zip) uninstall_same_zip "$1" "$2"; return ;; esac
    grep -qF -- "$UNINSTALL_REF" "$1" || return 1
    home_escaped="$(printf '%s' "$HOME" | sed 's/[&|\\]/\\&/g')"
    LC_ALL=C sed "s|$UNINSTALL_REF|$home_escaped|g" "$1" | cmp -s - "$2"
}

uninstall_cleanup_managed_record() {
    local record="$HOME/.config/ai-kit/managed-copies/$1" dir
    [ -f "$record" ] || return 0
    if ! $DRY_RUN; then
        rm -f "$record"
        dir="$(dirname "$record")"
        while [ "$dir" != "$HOME/.config/ai-kit" ] && [ "$dir" != "$HOME" ] && [ "$dir" != "/" ]; do
            rmdir "$dir" 2>/dev/null || break
            dir="$(dirname "$dir")"
        done
    fi
}

# Remove one path (relative to HOME) if it is still what this installer creates.
uninstall_path() {
    local ref="$UNINSTALL_REF/$1" real="$HOME/$1" record="$HOME/.config/ai-kit/managed-copies/$1" link
    if uninstall_gone "$real"; then
        if [ ! -e "$real" ] && [ ! -L "$real" ]; then
            uninstall_cleanup_managed_record "$1"
        fi
        return 0
    fi
    # Optional hook: true when another installer still needs this path (it reports why).
    if declare -F uninstall_held >/dev/null && uninstall_held "$1"; then return 0; fi
    if printf '%s' "$UNINSTALL_PROTECTED" | grep -qxF -- "$1"; then
        uninstall_keep "$real" "its hook entry is still registered"
    elif [ -L "$real" ]; then
        link="$(readlink "$real")"
        if [ -L "$ref" ] && { [ "$link" = "$(readlink "$ref")" ] || [ "$real" -ef "$ref" ]; }; then
            uninstall_remove "$real"
        elif [[ "$link" == "$UNINSTALL_ROOT/"* ]]; then
            uninstall_remove "$real"
        else
            uninstall_keep "$real" "links elsewhere: $link"
        fi
    elif [ -L "$ref" ]; then
        uninstall_keep "$real" "not a link created by this installer"
    elif [ -f "$real" ] && { uninstall_same_file "$ref" "$real" || { [ -f "$record" ] && cmp -s "$record" "$real"; }; }; then
        uninstall_remove "$real"
        uninstall_cleanup_managed_record "$1"
    else
        uninstall_keep "$real" "differs from what this installer writes"
    fi
}

# ~/.agents/skills is shared by several tools: keep the link while another one uses it.
uninstall_agents_skill() {
    local name source dir user record
    name="$(basename "$1")"
    source="$(readlink "$UNINSTALL_REF/$1" 2>/dev/null || true)"
    if [ -z "$source" ]; then
        uninstall_path "$1"
        return 0
    fi
    for dir in $UNINSTALL_AGENTS_USERS; do
        case "$dir" in
            */prompts) user="$HOME/$dir/$name.md"; record="$HOME/.config/ai-kit/managed-copies/$dir/$name.md" ;;
            *) user="$HOME/$dir/$name"; record="" ;;
        esac
        if uninstall_gone "$user"; then continue; fi
        if [ -L "$user" ]; then
            if [ "$user" -ef "$source" ] || [ "$user" -ef "$source/SKILL.md" ]; then
                if ! uninstall_gone "$HOME/$1"; then
                    uninstall_keep "$HOME/$1" "still used by ~/$dir"
                fi
                return 0
            fi
        elif [ -n "$record" ] && [ -f "$user" ] && { cmp -s "$user" "$source/SKILL.md" || { [ -f "$record" ] && cmp -s "$record" "$user"; }; }; then
            if ! uninstall_gone "$HOME/$1"; then
                uninstall_keep "$HOME/$1" "still used by ~/$dir"
            fi
            return 0
        fi
    done
    uninstall_path "$1"
}

# True when a folder holds no files or links, other than $2 (optional) and .DS_Store.
uninstall_dir_clear() {
    local entry
    while IFS= read -r entry; do
        if [ "$entry" != "${2:-}" ] && ! uninstall_gone "$entry"; then return 1; fi
    done < <(find "$1" ! -type d ! -name .DS_Store)
}

run_uninstall() {
    local spec config script rel dir link item files empty=()
    UNINSTALL_WORK="$(mktemp -d "${TMPDIR:-/tmp}/ai-kit-uninstall.XXXXXX")"
    trap 'rm -rf "$UNINSTALL_WORK"' EXIT
    UNINSTALL_REF="$UNINSTALL_WORK/home"
    UNINSTALL_PLAN="${AI_KIT_UNINSTALL_PLAN:-$UNINSTALL_WORK/plan}"
    UNINSTALL_PROTECTED=""
    files="$UNINSTALL_WORK/files"
    mkdir "$UNINSTALL_REF"
    touch "$UNINSTALL_PLAN"

    echo "==> Uninstalling $UNINSTALL_NAME (target: $TARGET$(if $DRY_RUN; then echo ', dry run'; fi))"
    if ! env -u XDG_CONFIG_HOME HOME="$UNINSTALL_REF" bash "$UNINSTALL_SELF" --target "$TARGET" \
        </dev/null >"$UNINSTALL_WORK/log" 2>&1; then
        echo "ERROR: could not work out what $UNINSTALL_NAME installs. Nothing was removed." >&2
        tail -n 20 "$UNINSTALL_WORK/log" >&2
        exit 1
    fi
    (cd "$UNINSTALL_REF" && find . \( -type f -o -type l \) | sed 's|^\./||' | LC_ALL=C sort) > "$files"

    # Hook entries go first, so a config never points at a script that is already gone.
    for spec in ${UNINSTALL_HOOKS[@]+"${UNINSTALL_HOOKS[@]}"}; do
        config="${spec%%|*}"
        script="${spec#*|}"
        if [ ! -f "$UNINSTALL_REF/$config" ] || ! grep -qF -- "$(basename "${script%.sh}")" "$HOME/$config" 2>/dev/null; then
            continue
        fi
        if ! uninstall_edit_json "$HOME/$config" "the $(basename "$script") hook" "$script" "$UNINSTALL_HOOK_FILTER"; then
            UNINSTALL_PROTECTED="$UNINSTALL_PROTECTED$script"$'\n'
            case "$script" in
                *.sh) UNINSTALL_PROTECTED="$UNINSTALL_PROTECTED${script%.sh}.cmd"$'\n' ;;
            esac
        fi
    done

    while IFS= read -r rel; do
        case "$rel" in
            .claude/settings.json|.cursor/hooks.json|.cursor/sandbox.json) ;; # shared configs
            .config/ai-kit/managed-copies/*) ;;                               # handled with its target
            .agents/skills/*|.gemini/config/plugins/*/plugin.json) ;;         # handled below
            *) uninstall_path "$rel" ;;
        esac
    done < "$files"

    while IFS= read -r rel; do
        uninstall_agents_skill "$rel"
    done < <(grep '^\.agents/skills/' "$files" || true)

    # Dangling links into this folder: skills or commands renamed or deleted since the install.
    while IFS= read -r dir; do
        for link in "$HOME/$dir"/*; do
            if [ -L "$link" ] && [ ! -e "$link" ] && [[ "$(readlink "$link")" == "$UNINSTALL_ROOT/"* ]] \
                && ! uninstall_gone "$link"; then
                uninstall_remove "$link"
            fi
        done
    done < <(cd "$UNINSTALL_REF" && find . -type l -exec dirname {} \; | sed 's|^\./||' | sort -u)

    if declare -F uninstall_extra >/dev/null; then uninstall_extra; fi

    # A plugin manifest can be shared (rules + skills): remove it with the last plugin file.
    while IFS= read -r rel; do
        if uninstall_gone "$HOME/$rel"; then continue; fi
        if uninstall_dir_clear "$(dirname "$HOME/$rel")" "$HOME/$rel"; then
            uninstall_path "$rel"
        else
            uninstall_keep "$HOME/$rel" "other files in this plugin still need it"
        fi
    done < <(grep '^\.gemini/config/plugins/.*/plugin\.json$' "$files" || true)

    while IFS= read -r dir; do
        if [ -d "$HOME/$dir" ] && uninstall_dir_clear "$HOME/$dir"; then empty+=("$HOME/$dir"); fi
    done < <(sed -n -E 's#^(\.gemini/config/plugins/[^/]+|\.gemini/plugins/[^/]+|\.gemini/gemini-app-uploads|\.claude-desktop-uploads)/.*#\1#p' "$files" | sort -u)

    if [ ${#empty[@]} -gt 0 ]; then
        echo "    Empty kit folders left in place (safe to delete by hand):"
        for item in "${empty[@]}"; do echo "      $item"; done
    fi
    if [ ${#UNINSTALL_BACKUPS[@]} -gt 0 ]; then
        echo "    Backups from earlier installs (not restored; move one back if you want it):"
        for item in "${UNINSTALL_BACKUPS[@]}"; do echo "      $item"; done
    fi
    if $DRY_RUN; then
        echo "==> Dry run: $UNINSTALL_REMOVED to remove, $UNINSTALL_KEPT to keep. Nothing was changed."
    else
        echo "==> $UNINSTALL_NAME: $UNINSTALL_REMOVED removed, $UNINSTALL_KEPT kept."
    fi
    if [ "$UNINSTALL_KEPT" -gt 0 ]; then
        echo "    For files kept as \"differs\": delete them by hand, or re-run the installer (it replaces them) and uninstall again."
    fi
}

if $UNINSTALL; then
    run_uninstall
    exit 0
fi
# <<< uninstall helpers <<<

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"

# ──────────────────────────────────────────────────────────────────────────────
# Helpers (mirrors skills/install-skills.sh conventions)
# ──────────────────────────────────────────────────────────────────────────────

require_jq_warn() {
    if ! command -v jq &>/dev/null; then
        echo ""
        echo "WARNING: jq is not installed. Cannot auto-update $1."
        if is_windows; then
            echo "Install jq (winget install jqlang.jq) and re-run, or add the entry manually."
        else
            echo "Install jq (brew install jq / apt install jq) and re-run, or add the entry manually."
        fi
        return 1
    fi
    return 0
}

# Idempotently symlink source → target (on Windows: junction for dirs, managed copy for files).
# $3 = indent for output. (Identical in every installer on purpose — each folder stays self-contained.)
ensure_symlink() {
    local source="$1"
    local target="$2"
    local pad="${3:-}"
    local parent
    parent="$(dirname "$target")"

    mkdir -p "$parent"

    if is_windows && [ ! -d "$source" ]; then
        local record
        record="$(managed_copy_record "$target")"
        if [ -f "$target" ] && [ ! -L "$target" ]; then
            if cmp -s "$source" "$target"; then
                if [ -n "$record" ] && { [ ! -f "$record" ] || ! cmp -s "$source" "$record"; }; then
                    mkdir -p "$(dirname "$record")"
                    cp "$source" "$record"
                fi
                echo "${pad}Already up to date, skipping."
                return 0
            fi
            if [ -n "$record" ] && [ -f "$record" ] && cmp -s "$record" "$target"; then
                cp "$source" "$target"
                cp "$source" "$record"
                echo "${pad}Updated managed copy."
                return 0
            fi
            local backup="${target}.bak-${STAMP}"
            echo "${pad}Backing up existing file → $backup"
            mv "$target" "$backup"
        elif [ -L "$target" ]; then
            echo "${pad}Replacing existing symlink ($(readlink "$target"))."
            rm -f "$target"
        elif [ -e "$target" ]; then
            local backup="${target}.bak-${STAMP}"
            echo "${pad}Backing up existing file/dir → $backup"
            mv "$target" "$backup"
        fi
        cp "$source" "$target"
        if [ -n "$record" ]; then
            mkdir -p "$(dirname "$record")"
            cp "$source" "$record"
        fi
        echo "${pad}Copied (managed)."
        return 0
    fi

    # Already the correct symlink/junction — skip.
    if [ -L "$target" ]; then
        local current
        current="$(readlink "$target")"
        if [ "$current" = "$source" ] || { [ -e "$source" ] && [ "$target" -ef "$source" ]; }; then
            echo "${pad}Already linked correctly, skipping."
            return 0
        fi
        echo "${pad}Replacing existing symlink ($current)."
        rm -f "$target"
    elif [ -e "$target" ]; then
        local backup="${target}.bak-${STAMP}"
        echo "${pad}Backing up existing file/dir → $backup"
        mv "$target" "$backup"
    fi

    if is_windows; then
        make_dir_link "$source" "$target"
        echo "${pad}Linked (junction)."
    else
        ln -s "$source" "$target"
        echo "${pad}Linked."
    fi
}

# Print a file's content minus its leading YAML frontmatter block.
body_of() {
    awk 'NR==1 && $0=="---" {infm=1; next}
         infm==1            { if ($0=="---") infm=2; next }
         {print}' "$1"
}

# Print file $1 with its frontmatter `model:` line set to $2.
with_model_line() {
    awk -v model="$2" '
        NR==1 && $0=="---" {infm=1; print; next}
        infm==1 && $0=="---" {infm=0; if (!done) print "model: " model; print; next}
        infm==1 && /^model:/ {print "model: " model; done=1; next}
        {print}' "$1"
}

# Copy an agent to a non-Claude target with its `model:` frontmatter line removed.
# Claude aliases (sonnet, haiku) are not valid in other tools, so the copy lets each
# tool use its own default model. Idempotent: skips when content is unchanged, and
# removes a stale symlink first so the write never reaches the repo source.
ensure_agent_copy_without_model() {
    local source="$1"
    local target="$2"
    local pad="${3:-}"
    local tmp
    tmp="$(mktemp)"
    without_model_line "$source" > "$tmp"

    mkdir -p "$(dirname "$target")"
    if [ -L "$target" ]; then
        rm "$target"
    fi
    if [ -f "$target" ] && cmp -s "$tmp" "$target"; then
        rm -f "$tmp"
        echo "${pad}Already up to date, skipping."
        return 0
    fi
    if [ -e "$target" ]; then
        local backup="${target}.bak-${STAMP}"
        echo "${pad}Backing up existing file/dir → $backup"
        mv "$target" "$backup"
    fi
    mv "$tmp" "$target"
    echo "${pad}Written copy without model line → $target"
}

# Read the saved models. Parsed, never sourced: unknown lines and values are ignored.
load_model_settings() {
    local key value
    if [ ! -f "$MODELS_FILE" ]; then return 0; fi
    while IFS='=' read -r key value || [ -n "$key" ]; do
        case "$value" in
            haiku|sonnet|opus) ;;
            *) echo "    WARNING: ignoring '$key=$value' in $MODELS_FILE"; continue ;;
        esac
        case "$key" in
            orchestrator|analyzer|implementer|reviewer) printf -v "MODEL_$key" '%s' "$value" ;;
        esac
    done < "$MODELS_FILE"
}

# Print <role>=<model> for each role with a setting.
list_model_settings() {
    local role var
    for role in $MODEL_ROLES; do
        var="MODEL_$role"
        if [ -n "${!var}" ]; then echo "$role=${!var}"; fi
    done
}

# Save the current models; no file when every role uses the repo default.
write_model_settings() {
    local settings
    settings="$(list_model_settings)"
    if [ -z "$settings" ]; then
        rm -f "$MODELS_FILE"
        return 0
    fi
    mkdir -p "$(dirname "$MODELS_FILE")"
    printf '%s\n' "$settings" > "$MODELS_FILE"
}

# Apply this run's flags over the saved models and save the result.
save_model_settings() {
    local role var
    if ! $MODEL_FLAGS_USED; then return 0; fi
    for role in $MODEL_ROLES; do
        var="FLAG_$role"
        if [ -n "${!var}" ]; then printf -v "MODEL_$role" '%s' "${!var#default}"; fi
    done
    write_model_settings
}

# Install one Claude agent or command ($1 = path under the repo and under ~/.claude).
# Without a model for it: a symlink. With one: a copy with the `model:` line replaced.
# Our own unchanged copy is replaced without a backup; anything else is backed up.
ensure_claude_file() {
    local rel="$1"
    local pad="${2:-}"
    local source="$SCRIPT_DIR/$rel"
    local target="$HOME/.claude/$rel"
    local record="$MODEL_COPIES_DIR/$rel"
    local model="" tmp

    case "$rel" in
        commands/rn-implement.md) model="$MODEL_orchestrator" ;;
        agents/rn-triage-analyzer.md) model="$MODEL_analyzer" ;;
        agents/rn-implementer.md) model="$MODEL_implementer" ;;
        agents/rn-standards-critic.md) model="$MODEL_reviewer" ;;
    esac

    if [ -z "$model" ]; then
        if model_copy_unchanged "$rel" "$target"; then rm "$target"; fi
        ensure_symlink "$source" "$target" "$pad"
        rm -f "$record"
        return 0
    fi

    mkdir -p "$(dirname "$target")" "$(dirname "$record")"
    tmp="$(mktemp)"
    with_model_line "$source" "$model" > "$tmp"
    chmod 644 "$tmp"

    if [ -L "$target" ]; then
        rm "$target"
    elif [ -f "$target" ] && cmp -s "$tmp" "$target"; then
        if ! cmp -s "$tmp" "$record"; then cp "$tmp" "$record"; fi
        rm -f "$tmp"
        echo "${pad}Already up to date (model: $model), skipping."
        return 0
    elif [ -e "$target" ] && ! model_copy_unchanged "$rel" "$target" \
        && ! { local mrec; mrec="$(managed_copy_record "$target")"; [ -n "$mrec" ] && [ -f "$mrec" ] && cmp -s "$mrec" "$target"; }; then
        local backup="${target}.bak-${STAMP}"
        echo "${pad}Backing up existing file/dir → $backup"
        mv "$target" "$backup"
    fi
    cp "$tmp" "$record"
    mv "$tmp" "$target"
    echo "${pad}Written copy with model: $model."
}

# The Cursor counterparts of load/list/write/save_model_settings above.
load_cursor_model_settings() {
    local key value
    if [ ! -f "$CURSOR_MODELS_FILE" ]; then return 0; fi
    # Split on the first `=` only: bracket options contain more of them.
    while IFS='=' read -r key value || [ -n "$key" ]; do
        if ! valid_cursor_model "$value"; then
            echo "    WARNING: ignoring '$key=$value' in $CURSOR_MODELS_FILE"
            continue
        fi
        case "$key" in
            analyzer|implementer|reviewer) printf -v "CURSOR_MODEL_$key" '%s' "$value" ;;
        esac
    done < "$CURSOR_MODELS_FILE"
}

list_cursor_model_settings() {
    local role var
    for role in $CURSOR_MODEL_ROLES; do
        var="CURSOR_MODEL_$role"
        if [ -n "${!var}" ]; then echo "$role=${!var}"; fi
    done
}

save_cursor_model_settings() {
    local role var settings
    if ! $CURSOR_MODEL_FLAGS_USED; then return 0; fi
    for role in $CURSOR_MODEL_ROLES; do
        var="CURSOR_FLAG_$role"
        if [ -z "${!var}" ]; then continue; fi
        if [ "${!var}" = "default" ]; then
            printf -v "CURSOR_MODEL_$role" '%s' ""
        else
            printf -v "CURSOR_MODEL_$role" '%s' "${!var}"
        fi
    done
    settings="$(list_cursor_model_settings)"
    if [ -z "$settings" ]; then
        rm -f "$CURSOR_MODELS_FILE"
        return 0
    fi
    mkdir -p "$(dirname "$CURSOR_MODELS_FILE")"
    printf '%s\n' "$settings" > "$CURSOR_MODELS_FILE"
}

# Install one Cursor agent ($1 = its name). The model is the saved setting, else the repo default.
# Without one: the copy with no `model:` line. With one: a copy with that line. Our own unchanged
# copy is replaced without a backup.
# $3 / $4 = agents and records folders of a --cursor-project (default: the user-level ones).
ensure_cursor_agent() {
    local name="$1.md"
    local pad="${2:-}"
    local source="$SCRIPT_DIR/agents/$name"
    local target="${3:-$HOME/.cursor/agents}/$name"
    local records="${4:-$CURSOR_COPIES_DIR}"
    local record="$records/$name"
    local model="" tmp

    case "$1" in
        rn-triage-analyzer) model="$CURSOR_MODEL_analyzer" ;;
        rn-implementer) model="$CURSOR_MODEL_implementer" ;;
        rn-standards-critic) model="$CURSOR_MODEL_reviewer" ;;
    esac
    if [ -z "$model" ]; then model="$(cursor_default_model "$1")"; fi

    if [ -z "$model" ]; then
        if cursor_copy_unchanged "$name" "$target" "$records" \
            && ! without_model_line "$source" | cmp -s - "$target"; then
            rm "$target"
        fi
        ensure_agent_copy_without_model "$source" "$target" "$pad"
        # A project uninstall has only the record to go by.
        if [ -n "${4:-}" ]; then
            mkdir -p "$records"
            cp "$target" "$record"
        else
            rm -f "$record"
        fi
        return 0
    fi

    mkdir -p "$(dirname "$target")" "$(dirname "$record")"
    tmp="$(mktemp)"
    with_model_line "$source" "$model" > "$tmp"
    chmod 644 "$tmp"

    if [ -L "$target" ]; then
        rm "$target"
    elif [ -f "$target" ] && cmp -s "$tmp" "$target"; then
        if ! cmp -s "$tmp" "$record"; then cp "$tmp" "$record"; fi
        rm -f "$tmp"
        echo "${pad}Already up to date (model: $model), skipping."
        return 0
    elif [ -e "$target" ] && ! cursor_copy_unchanged "$name" "$target" "$records" \
        && ! without_model_line "$source" | cmp -s - "$target"; then
        local backup="${target}.bak-${STAMP}"
        echo "${pad}Backing up existing file/dir → $backup"
        mv "$target" "$backup"
    fi
    cp "$tmp" "$record"
    mv "$tmp" "$target"
    echo "${pad}Written copy with model: $model."
}

# The --cursor-project copies. Unlike the user folder, a link here is the project's own: back it up.
install_cursor_project() {
    local agents="$CURSOR_PROJECT/.cursor/agents"
    local records="$CURSOR_PROJECT_COPIES_DIR$CURSOR_PROJECT"
    local agent target

    echo "==> [cursor] Installing project agents..."
    mkdir -p "$agents"
    for agent in $CURSOR_AGENTS; do
        target="$agents/$agent.md"
        echo "    → $target"
        if [ -L "$target" ]; then
            echo "      Backing up existing link → $target.bak-$STAMP"
            mv "$target" "$target.bak-$STAMP"
        fi
        ensure_cursor_agent "$agent" "      " "$agents" "$records"
    done
    add_project_exclude
    echo "    Re-run with --cursor-project after updating the toolkit or changing a model."
}

# The Antigravity counterparts of load/list/write/save_model_settings above.
load_agy_model_settings() {
    local key value
    if [ ! -f "$AGY_MODELS_FILE" ]; then return 0; fi
    while IFS='=' read -r key value || [ -n "$key" ]; do
        if ! valid_agy_model "$value"; then
            echo "    WARNING: ignoring '$key=$value' in $AGY_MODELS_FILE"
            continue
        fi
        case "$key" in
            analyzer|implementer|reviewer|researcher|codebase) printf -v "AGY_MODEL_$key" '%s' "$value" ;;
        esac
    done < "$AGY_MODELS_FILE"
}

list_agy_model_settings() {
    local role var
    for role in $AGY_MODEL_ROLES; do
        var="AGY_MODEL_$role"
        if [ -n "${!var}" ]; then echo "$role=${!var}"; fi
    done
}

save_agy_model_settings() {
    local role var settings
    if ! $AGY_MODEL_FLAGS_USED; then return 0; fi
    for role in $AGY_MODEL_ROLES; do
        var="AGY_FLAG_$role"
        if [ -n "${!var}" ]; then printf -v "AGY_MODEL_$role" '%s' "${!var#default}"; fi
    done
    settings="$(list_agy_model_settings)"
    if [ -z "$settings" ]; then
        rm -f "$AGY_MODELS_FILE"
        return 0
    fi
    mkdir -p "$(dirname "$AGY_MODELS_FILE")"
    printf '%s\n' "$settings" > "$AGY_MODELS_FILE"
}

# Print the description suffix that names the model of agent $1: the saved setting, else the repo
# default. Nothing for `inherit` or an agent with neither. The wording follows Antigravity's own built-in agents.
agy_model_instruction() {
    local model=""
    case "$1" in
        rn-triage-analyzer) model="$AGY_MODEL_analyzer" ;;
        rn-implementer) model="$AGY_MODEL_implementer" ;;
        rn-standards-critic) model="$AGY_MODEL_reviewer" ;;
        rn-radar-researcher) model="$AGY_MODEL_researcher" ;;
        rn-codebase-analyzer) model="$AGY_MODEL_codebase" ;;
    esac
    if [ -z "$model" ]; then model="$(antigravity_default_model "$1")"; fi
    if [ -z "$model" ] || [ "$model" = "inherit" ]; then return 0; fi
    printf " For this agent, instead of defaulting to 'inherit', pass Model \"%s\" by default unless the user asks for a different model (if \"%s\" is not among invoke_subagent's Model choices, omit Model)." "$model" "$model"
}

# rn-implement for tools with no command files (Antigravity, Claude Desktop, Gemini.app): the command
# body with the triage standard appended, so its "load react-native-triage" steps resolve. The
# references sit in this skill's own folder, so their paths are rewritten.
write_implement_skill_md() {
    local out="$1"
    if [ -L "$out" ]; then rm "$out"; fi
    {
        cat << 'IMPL_FM_EOF'
---
name: rn-implement
description: "Full React Native / Expo change workflow (/rn-implement): triage gate, implementation, standards critic, memories and tech debt, optional code review. Use only when the user asks for this workflow or for triage before a change. Includes the 7-step triage standard."
---

IMPL_FM_EOF
        body_of "$SCRIPT_DIR/commands/rn-implement.md" \
            | sed 's|react-native-triage/references/|references/|g'
        printf '\n---\n\n'
        body_of "$SCRIPT_DIR/skills/react-native-triage/SKILL.md"
    } > "$out"
}

# The same skill as a plain folder, for the upload zips.
stage_implement_skill() {
    mkdir -p "$1/references"
    cp "$SCRIPT_DIR"/skills/react-native-triage/references/*.md "$1/references/"
    write_implement_skill_md "$1/SKILL.md"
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
    if ! has_zip_tool; then
        echo "      WARNING: zip is missing. Zip the folder '$name' from its parent so the archive contains $name/SKILL.md."
        echo "      Source folder: $source_dir"
        return 0
    fi
    mkdir -p "$CLAUDE_DESKTOP_UPLOADS_DIR"
    local tmp="${dest}.tmp-${STAMP}"
    rm -f "$tmp"
    if command -v zip >/dev/null 2>&1; then
        (
            cd "$(dirname "$source_dir")" || exit 1
            zip -qr -X "$tmp" "$name" -x '*.DS_Store' -x '*/.DS_Store' -x '__MACOSX/*' -x '*/__MACOSX/*'
        )
    else
        create_zip_dotnet "$source_dir" "$tmp" "$name"
    fi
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
    local models

    load_model_settings
    save_model_settings
    models="$(list_model_settings)"
    if [ -n "$models" ]; then
        echo "==> [claude] Permanent models: ${models//$'\n'/ } (other roles: repo default)"
    fi

    echo "==> [claude] Installing skills..."
    for skill in react-native-standards react-native-triage react-native-docs; do
        echo "    → $CLAUDE_DIR/skills/$skill"
        ensure_symlink "$SCRIPT_DIR/skills/$skill" "$CLAUDE_DIR/skills/$skill" "      "
    done

    echo "==> [claude] Installing agents..."
    mkdir -p "$CLAUDE_DIR/agents"
    for agent in rn-principal rn-triage-analyzer rn-implementer rn-codebase-analyzer rn-standards-critic rn-radar-researcher; do
        echo "    → $CLAUDE_DIR/agents/$agent.md"
        ensure_claude_file "agents/$agent.md" "      "
    done

    echo "==> [claude] Installing commands..."
    mkdir -p "$CLAUDE_DIR/commands"
    for cmd in rn rn-implement rn-docs rn-scaffold rn-radar; do
        echo "    → $CLAUDE_DIR/commands/$cmd.md"
        ensure_claude_file "commands/$cmd.md" "      "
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
    case "$HOOK_CMD" in
        *" "*) HOOK_CMD="\"$HOOK_CMD\"" ;;
    esac

    if jq -e ".hooks.UserPromptSubmit[0].hooks[]? | select(.command | contains(\"detect-rn-context\"))" \
        "$SETTINGS_FILE" >/dev/null 2>&1; then
        echo "    Hook already exists, skipping."
    else
        local UPDATED
        UPDATED=$(jq --arg cmd "$HOOK_CMD" '
            {"type":"command","command":$cmd,"timeout":5} as $hook |
            if .hooks.UserPromptSubmit then
                .hooks.UserPromptSubmit[0].hooks += [$hook]
            else
                .hooks = (.hooks // {}) |
                .hooks.UserPromptSubmit = [{"hooks": [$hook]}]
            end
        ' "$SETTINGS_FILE")
        UPDATED="${UPDATED//$'\r'/}"
        printf '%s\n' "$UPDATED" > "$SETTINGS_FILE"
        echo "    Hook added to settings.json."
    fi
}

# ──────────────────────────────────────────────────────────────────────────────
# Cursor
# ──────────────────────────────────────────────────────────────────────────────
install_cursor() {
    local CURSOR_DIR="$HOME/.cursor"
    local models

    load_cursor_model_settings
    save_cursor_model_settings
    models="$(list_cursor_model_settings)"
    if [ -n "$models" ]; then
        echo "==> [cursor] Permanent models: ${models//$'\n'/ } (other roles: repo default)"
    fi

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
    for agent in $CURSOR_AGENTS; do
        echo "    → $CURSOR_DIR/agents/$agent.md"
        ensure_cursor_agent "$agent" "      "
    done

    if [ -n "$CURSOR_PROJECT" ]; then install_cursor_project; fi

    echo "==> [cursor] Installing commands..."
    mkdir -p "$CURSOR_DIR/commands"
    for cmd in rn rn-implement rn-docs rn-scaffold rn-radar; do
        echo "    → $CURSOR_DIR/commands/$cmd.md"
        ensure_symlink "$SCRIPT_DIR/commands/$cmd.md" "$CURSOR_DIR/commands/$cmd.md" "      "
    done

    echo "==> [cursor] Installing hook script..."
    mkdir -p "$CURSOR_DIR/hooks"
    cp "$SCRIPT_DIR/hooks/detect-rn-context.sh" "$CURSOR_DIR/hooks/detect-rn-context-rn.sh"
    chmod +x "$CURSOR_DIR/hooks/detect-rn-context-rn.sh"
    local HOOK_CMD="$CURSOR_DIR/hooks/detect-rn-context-rn.sh --json"
    if is_windows; then
        write_windows_hook_wrapper "$CURSOR_DIR/hooks/detect-rn-context-rn.sh"
        local HOOK_WIN
        HOOK_WIN="$(cygpath -w "$CURSOR_DIR/hooks/detect-rn-context-rn.cmd")"
        HOOK_CMD="& '${HOOK_WIN//\'/\'\'}' --json"
    fi
    echo "    Done: $CURSOR_DIR/hooks/detect-rn-context-rn.sh"

    echo "==> [cursor] Updating hooks.json..."
    local HOOKS_FILE="$CURSOR_DIR/hooks.json"
    if [ ! -f "$HOOKS_FILE" ]; then
        echo '{"version":1,"hooks":{}}' > "$HOOKS_FILE"
    fi

    if ! require_jq_warn "$HOOKS_FILE"; then
        echo "Manually add to ~/.cursor/hooks.json under hooks.sessionStart:"
        echo "  {\"command\": \"$HOOK_CMD\"}"
        echo "Remove any beforeSubmitPrompt entry whose command contains detect-rn-context-rn."
        return 0
    fi

    local UPDATED
    UPDATED=$(jq --arg cmd "$HOOK_CMD" '
        if .hooks.beforeSubmitPrompt then
            .hooks.beforeSubmitPrompt |= map(select((.command // "") | contains("detect-rn-context-rn") | not))
        else . end
        | if ((.hooks.sessionStart // []) | map(.command // "") | any(contains("detect-rn-context-rn")))
          then .hooks.sessionStart |= map(if ((.command // "") | contains("detect-rn-context-rn")) then .command = $cmd else . end)
          else .hooks.sessionStart = ((.hooks.sessionStart // []) + [{"command": $cmd}])
          end
    ' "$HOOKS_FILE")
    UPDATED="${UPDATED//$'\r'/}"
    printf '%s\n' "$UPDATED" > "$HOOKS_FILE"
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
    for agent in rn-principal rn-triage-analyzer rn-implementer rn-codebase-analyzer rn-standards-critic rn-radar-researcher; do
        local SRC="$SCRIPT_DIR/agents/$agent.md"
        local DEST="$OC_DIR/agents/$agent.md"
        local DESC=""
        local MODE="subagent"
        local PERMS=""
        DESC=$(awk '/^description:/{sub(/^description:[[:space:]]*/, ""); print; exit}' "$SRC")
        DESC="${DESC//$'\r'/}"
        if [ "$agent" = "rn-principal" ]; then
            MODE="primary"
        fi
        case "$agent" in
            rn-triage-analyzer)
                PERMS=$'permission:\n  edit: deny\n  task: deny\n'
                ;;
            rn-implementer)
                PERMS=$'permission:\n  task: deny\n'
                ;;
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
    for cmd in rn rn-implement rn-docs rn-scaffold rn-radar; do
        local SRC="$SCRIPT_DIR/commands/$cmd.md"
        local DEST="$OC_DIR/commands/$cmd.md"
        local DESC=""
        DESC=$(awk '/^description:/{sub(/^description:[[:space:]]*/, ""); print; exit}' "$SRC")
        DESC="${DESC//$'\r'/}"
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
const RN_STRONG_RE = /react.native|\bexpo\b|expo.router|eas.build|eas.update|nativewind|turbomodule|flashlist|legendlist/i
const RN_WEAK_RE = /\bmetro\b|\bhermes\b|\bjsi\b|\bfabric\b|mmkv|reanimated|navigation.*screen|screen.*navigation/i

export const RnContextPlugin = async () => {
  return {
    "chat.message": async (input, output) => {
      try {
        if (process.env.RN_AGENT_DISABLED === "1") return
        const text = output.parts
          .filter((p) => p.type === "text")
          .map((p) => p.text ?? "")
          .join("\n")
        // Strong keywords always match. Weak keywords match too: this plugin
        // only sees the chat.message payload, which does not include a project
        // directory, so it cannot suppress weak keywords in native/Flutter trees.
        if (!text || (!RN_STRONG_RE.test(text) && !RN_WEAK_RE.test(text))) return
        output.parts.push({
          type: "text",
          text: "SYSTEM NOTE [Principal React Native Engineer]: Load skill react-native-standards. From the project root, run react-native-docs/scripts/rn-docs-dir.sh --read and use its docs_dir. Read {docs_dir}/PRODUCT.md, STRUCTURE.md, TECH.md, MEMORIES.md, and TECH_DEBT.md when they exist — they beat the skills. Missing files do not block. Also read unit FEATURE.md and MEMORIES.md that apply to files you touch. Do not scan every unit. If none of that set exists and the app has other docs, offer once to create it with /rn-docs. If he declines, those repo docs beat the skills for this session and you do not write agent docs. Do not write agent docs into the app repo.",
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
    local models

    load_agy_model_settings
    save_agy_model_settings
    models="$(list_agy_model_settings)"
    if [ -n "$models" ]; then
        echo "==> [antigravity] Permanent models: ${models//$'\n'/, } (other roles: repo default)"
    fi

    echo "==> [antigravity] Installing plugin at $PLUGIN_DIR..."
    mkdir -p "$PLUGIN_DIR/skills" "$PLUGIN_DIR/agents" "$PLUGIN_DIR/hooks"

    cat > "$PLUGIN_DIR/plugin.json" << 'PLUGIN_EOF'
{
  "name": "react-native-principal",
  "displayName": "Principal React Native Engineer",
  "version": "1.0.0",
  "description": "Principal-level React Native / Expo engineering: opt-in triage workflow, architecture standards, external branch-aware docs, scaffolding, and stack radar.",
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

    # rn-implement carries the triage standard and its references (see write_implement_skill_md).
    mkdir -p "$PLUGIN_DIR/skills/rn-implement/references"
    write_implement_skill_md "$PLUGIN_DIR/skills/rn-implement/SKILL.md"
    echo "    Written: $PLUGIN_DIR/skills/rn-implement/SKILL.md (command + triage standard)"
    local ref
    for ref in "$SCRIPT_DIR"/skills/react-native-triage/references/*.md; do
        ensure_symlink "$ref" "$PLUGIN_DIR/skills/rn-implement/references/$(basename "$ref")" "      "
    done

    echo "==> [antigravity] Exposing remaining slash commands as skills..."
    for cmd in rn rn-docs rn-scaffold rn-radar; do
        echo "    → $PLUGIN_DIR/skills/$cmd/SKILL.md"
        ensure_symlink "$SCRIPT_DIR/commands/$cmd.md" "$PLUGIN_DIR/skills/$cmd/SKILL.md" "      "
    done

    echo "==> [antigravity] Installing agents..."
    for agent in rn-principal rn-triage-analyzer rn-implementer rn-codebase-analyzer rn-standards-critic rn-radar-researcher; do
        local SRC="$SCRIPT_DIR/agents/$agent.md"
        local DEST="$PLUGIN_DIR/agents/$agent.md"
        local DESC=""
        local MAIN_AGENT="false"
        local SUBAGENT="true"
        local READONLY_LINE=""
        local TOOLS=""
        DESC=$(awk '/^description:/{sub(/^description:[[:space:]]*/, ""); print; exit}' "$SRC")
        DESC="${DESC//$'\r'/}$(agy_model_instruction "$agent")"
        case "$agent" in
            rn-principal)
                MAIN_AGENT="true"
                TOOLS="[read_file, edit_file, write_file, run_command, manage_task, search_web, invoke_subagent, manage_subagents, send_message, ask_question]"
                ;;
            rn-triage-analyzer)
                READONLY_LINE=$'readonly: true\n'
                TOOLS="[read_file, run_command, search_web]"
                ;;
            rn-implementer)
                TOOLS="[read_file, edit_file, write_file, run_command, manage_task]"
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
    local AGY_HOOK_CMD="./hooks/detect-rn-context.sh --antigravity"
    if is_windows; then
        write_windows_hook_wrapper "$PLUGIN_DIR/hooks/detect-rn-context.sh"
        AGY_HOOK_CMD='hooks\\detect-rn-context.cmd --antigravity'
    fi
    cat > "$PLUGIN_DIR/hooks.json" << HOOKS_EOF
{
  "detect-rn-context": {
    "PreInvocation": [
      {
        "type": "command",
        "command": "$AGY_HOOK_CMD",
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
        [A-Za-z]:\\*|[A-Za-z]:/*)
            if command -v cygpath >/dev/null 2>&1; then
                p="$(cygpath -u "$p")"
            else
                local drive="${p%%:*}" rest="${p#*:}"
                drive="$(printf '%s' "$drive" | tr '[:upper:]' '[:lower:]')"
                p="/$drive${rest//\\//}"
            fi
            ;;
        \\\\*)
            if command -v cygpath >/dev/null 2>&1; then
                p="$(cygpath -u "$p")"
            fi
            ;;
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
                updated="${updated//$'\r'/}"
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
                updated="${updated//$'\r'/}"
                printf '%s\n' "$updated" > "$sandbox"
                echo "    Cursor: additionalReadwritePaths includes $path"
                local sandbox_type
                sandbox_type="$(jq -r '.type // "workspace_readwrite"' "$sandbox")"
                sandbox_type="${sandbox_type//$'\r'/}"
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

    stage_implement_skill "$stage/rn-implement"
    echo "    → $CLAUDE_DESKTOP_UPLOADS_DIR/rn-implement.zip"
    write_claude_desktop_skill_zip "rn-implement" "$stage/rn-implement"

    for cmd in rn rn-docs rn-scaffold rn-radar; do
        write_command_skill_zip "$cmd" "$stage"
    done

    rm -rf "$stage"
    echo "    Upload each zip via Customize → Skills → Add → Upload skill."
    echo "    If the sidebar says Plugins, use Upload skill there. The archive root must be <name>/SKILL.md."
}

# ──────────────────────────────────────────────────────────────────────────────
# Codex, Gemini CLI, Gemini.app: no sub-agents or hooks here, so each skill and command is
# exposed as a prompt (Codex), a /<name> command (Gemini CLI), or an upload zip (Gemini.app).
# Sub-agents and the context hook are not installed for these tools: the skill text runs inline.
# ──────────────────────────────────────────────────────────────────────────────
CODEX_PROMPTS_DIR="$HOME/.codex/prompts"
GEMINI_COMMANDS_DIR="$HOME/.gemini/commands"
GEMINI_APP_UPLOADS_DIR="$HOME/.gemini/gemini-app-uploads"

# Codex: /prompts:<name>. $2 = source markdown file (a SKILL.md or a command .md).
install_codex_prompt() {
    local name="$1"
    local source="$2"
    local target="$CODEX_PROMPTS_DIR/$name.md"
    echo "    → $target (use as /prompts:$name)"
    ensure_symlink "$source" "$target" "      "
}

# Gemini CLI: /<name>, a TOML command that reads the source file. Same bytes as skills/install-skills.sh,
# so the two installers never rewrite each other's file.
install_gemini_command() {
    local name="$1"
    local source="$2"
    local target="$GEMINI_COMMANDS_DIR/$name.toml"
    local description tmp

    description="$(awk '/^description:/{sub(/^description:[[:space:]]*/, ""); print; exit}' "$source")"
    description="${description//$'\r'/}"
    description="${description//\'/}"

    mkdir -p "$GEMINI_COMMANDS_DIR"
    tmp="${target}.tmp-${STAMP}"
    printf 'description = %s\nprompt = """\nRead and follow %s and apply it to this task.\n"""\n' "'$description'" "$source" > "$tmp"

    if [ -f "$target" ] && cmp -s "$tmp" "$target"; then
        rm "$tmp"
        echo "      Gemini command already up to date, skipping."
        return 0
    fi
    if [ -e "$target" ] && [ ! -L "$target" ]; then
        echo "      Backing up existing Gemini command → ${target}.bak-${STAMP}"
        mv "$target" "${target}.bak-${STAMP}"
    fi
    mv "$tmp" "$target"
    echo "      Generated Gemini command: $target (use as /$name)"
}

# Gemini.app: Customize → Skills → Create → Upload. The archive root must be SKILL.md.
write_gemini_app_upload_zip() {
    local name="$1"
    local source_dir="$2"
    local dest="$GEMINI_APP_UPLOADS_DIR/$name.zip"
    local tmp
    if ! has_zip_tool; then
        echo "      WARNING: zip is missing. Upload this folder instead: $source_dir"
        return 0
    fi
    mkdir -p "$GEMINI_APP_UPLOADS_DIR"
    tmp="${dest}.tmp-${STAMP}"
    rm -f "$tmp"
    if command -v zip >/dev/null 2>&1; then
        (
            cd "$source_dir" || exit 1
            zip -qr -X "$tmp" . -x '*.DS_Store' -x '__MACOSX/*'
        )
    else
        create_zip_dotnet "$source_dir" "$tmp" ""
    fi
    mv "$tmp" "$dest"
    echo "      Upload zip → $dest"
}

# A slash command has no folder of its own: wrap it as <cmd>/SKILL.md first. rn-implement also takes
# the triage standard and its references, because the zip is all Gemini.app sees.
write_gemini_app_command_zip() {
    local cmd="$1"
    local source="$2"
    local stage
    stage="$(mktemp -d "${TMPDIR:-/tmp}/gemini-app-cmd.XXXXXX")"
    if [ "$cmd" = "rn-implement" ]; then
        stage_implement_skill "$stage/$cmd"
    else
        mkdir -p "$stage/$cmd"
        cp "$source" "$stage/$cmd/SKILL.md"
    fi
    write_gemini_app_upload_zip "$cmd" "$stage/$cmd"
    rm -rf "$stage"
}

# Each item is "name|source". A SKILL.md source is a skill folder; anything else is a command.
install_codex_gemini_items() {
    local item name source
    for item in "$@"; do
        name="${item%%|*}"
        source="${item#*|}"
        if has_target codex; then
            install_codex_prompt "$name" "$source"
        fi
        if has_target gemini; then
            install_gemini_command "$name" "$source"
        fi
        if has_target gemini-app; then
            if [ "$(basename "$source")" = "SKILL.md" ]; then
                write_gemini_app_upload_zip "$name" "$(dirname "$source")"
            else
                write_gemini_app_command_zip "$name" "$source"
            fi
        fi
    done
}

# ──────────────────────────────────────────────────────────────────────────────
# Run
# ──────────────────────────────────────────────────────────────────────────────
retire_rn_triage_command
has_target claude          && install_claude
has_target claude-desktop  && install_claude_desktop
has_target cursor          && install_cursor
has_target opencode        && install_opencode
has_target antigravity     && install_antigravity
if has_target antigravity; then
    echo "==> [antigravity] Linking T3 Code profiles to the plugin folder..."
    link_t3_antigravity_plugins
fi

# Codex, Gemini CLI, Gemini.app: skills and commands only (no sub-agents, no hooks)
if has_target codex || has_target gemini || has_target gemini-app; then
    echo "==> [codex/gemini/gemini-app] Exposing skills and commands (no sub-agents or hooks)..."
    install_codex_gemini_items \
        "react-native-standards|$SCRIPT_DIR/skills/react-native-standards/SKILL.md" \
        "react-native-triage|$SCRIPT_DIR/skills/react-native-triage/SKILL.md" \
        "react-native-docs|$SCRIPT_DIR/skills/react-native-docs/SKILL.md" \
        "rn|$SCRIPT_DIR/commands/rn.md" \
        "rn-implement|$SCRIPT_DIR/commands/rn-implement.md" \
        "rn-docs|$SCRIPT_DIR/commands/rn-docs.md" \
        "rn-scaffold|$SCRIPT_DIR/commands/rn-scaffold.md" \
        "rn-radar|$SCRIPT_DIR/commands/rn-radar.md"
fi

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
echo "  Agents:   rn-principal (orchestrator), rn-triage-analyzer, rn-implementer, rn-codebase-analyzer, rn-standards-critic, rn-radar-researcher"
echo "  Commands: /rn, /rn-implement, /rn-docs, /rn-scaffold, /rn-radar"
echo "  Hook:     detect-rn-context (auto-injects when working on RN projects)"
echo ""
echo "Restart Claude Code / Cursor / opencode / Antigravity to activate hooks and commands."
if has_target claude-desktop; then
    echo "Claude Desktop does not load files on disk. Upload the zips in ~/.claude-desktop-uploads/."
fi
if has_target codex; then
    echo "Codex: prompts in ~/.codex/prompts/ (use /prompts:rn, /prompts:rn-implement, ...). No sub-agents or hooks."
fi
if has_target gemini; then
    echo "Gemini CLI: commands in ~/.gemini/commands/ (use /rn, /rn-implement, ...). No sub-agents or hooks."
fi
if has_target gemini-app; then
    echo "Gemini.app: upload each zip in ~/.gemini/gemini-app-uploads/ via Customize → Skills → Create → Upload."
fi
echo ""
echo "Quick start:"
echo "  In a React Native project:"
echo "    /rn                — route to the right workflow"
echo "    /rn-docs           — analyse and document the codebase"
echo "    /rn-docs --scope <feature-dir-or-slug>  — feature-scale FEATURE.md"
echo "    /rn-implement <task> — triage, implement, critic, memories (full workflow)"
echo "    /rn-scaffold <type> <name> — scaffold a new feature, screen, or hook"
echo "    /rn-radar          — check for ecosystem updates"
