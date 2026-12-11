#!/usr/bin/env bash
# Non-destructive cross-agent installer for agent-kit (AGY / Codex / dsh).
#
# Guarantees:
#   - Skills: per-skill symlink into ~/.agents/skills/<name> (canonical, read
#     by Codex / dsh) and ~/.gemini/config/skills/<name> (for AGY, which does
#     not read ~/.agents/skills globally); NEVER links the whole directory and
#     NEVER overwrites an existing unrelated skill.
#   - AGY rule: dedicated symlink ~/.gemini/config/rules/agent-kit-core.md;
#     NEVER touches ~/.gemini/GEMINI.md or other rule files.
#   - Codex / dsh rules: idempotent BEGIN/END managed marker block in
#     ~/.codex/AGENTS.md and ~/.dsh/AGENTS.md, with timestamped .bak backup
#     before the first modification; NEVER overwrites user content outside markers.

set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
RULE_SRC="$SCRIPT_DIR/rules/core-collaboration.md"
SKILLS_SRC_DIR="$SCRIPT_DIR/skills"
UPSTREAM_MANIFEST="$SCRIPT_DIR/upstream-skills.txt"

TARGET_HOME="$HOME"
DRY_RUN=0
UNINSTALL=0
WITH_GLOBAL_GITIGNORE=0
ONLY_TARGETS=""
EXPLICIT_ONLY=0

CONFLICTS=0

usage() {
    cat <<'EOF'
Usage: install.sh [options]

Options:
  --dry-run                 Preview all actions without modifying any files
  --uninstall               Remove ONLY symlinks and managed blocks created by agent-kit
  --only <csv>              Comma-separated targets: skills,agy,codex,dsh (default: auto-detect all)
  --with-global-gitignore   Also add `.workdocs/` to global gitignore (~/.config/git/ignore)
  --home <dir>              Override target home directory (default: $HOME)
  -h, --help                Show this help message
EOF
}

while (($# > 0)); do
    case "$1" in
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        --uninstall)
            UNINSTALL=1
            shift
            ;;
        --with-global-gitignore)
            WITH_GLOBAL_GITIGNORE=1
            shift
            ;;
        --only)
            ONLY_TARGETS=${2:?missing value for --only}
            EXPLICIT_ONLY=1
            shift 2
            ;;
        --home)
            TARGET_HOME=${2:?missing value for --home}
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "ERROR: unknown option: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

target_enabled() {
    local t=$1
    if ((EXPLICIT_ONLY == 0)); then
        return 0
    fi
    case ",$ONLY_TARGETS," in
        *",$t,"*) return 0 ;;
        *) return 1 ;;
    esac
}

log_info() { printf '[agent-kit] %s\n' "$1"; }
log_plan() {
    if ((DRY_RUN == 1)); then
        printf '[DRY-RUN]   %s\n' "$1"
    else
        printf '[APPLY]     %s\n' "$1"
    fi
}
log_skip() { printf '[SKIP]      %s\n' "$1"; }
log_conflict() {
    printf '[CONFLICT]  %s\n' "$1" >&2
    CONFLICTS=$((CONFLICTS + 1))
}

# Safely install or uninstall a single symlink without ever clobbering foreign targets.
manage_symlink() {
    local src=$1
    local dst=$2
    local label=$3

    if ((UNINSTALL == 1)); then
        if [[ -L "$dst" ]]; then
            local current
            current=$(readlink "$dst")
            if [[ "$current" == "$src" ]]; then
                log_plan "remove symlink $dst -> $src ($label)"
                if ((DRY_RUN == 0)); then
                    rm "$dst"
                fi
            else
                log_skip "$dst points elsewhere ($current); untouched"
            fi
        elif [[ -e "$dst" ]]; then
            log_skip "$dst is not a symlink; untouched"
        else
            log_skip "$dst does not exist ($label)"
        fi
        return
    fi

    if [[ -L "$dst" ]]; then
        local current
        current=$(readlink "$dst")
        if [[ "$current" == "$src" ]]; then
            log_skip "$dst already linked to $src ($label)"
            return
        fi
        log_conflict "$dst is an existing symlink to '$current' (not overwritten)"
        return
    fi

    if [[ -e "$dst" ]]; then
        log_conflict "$dst already exists and is not managed by agent-kit (not overwritten)"
        return
    fi

    log_plan "symlink $dst -> $src ($label)"
    if ((DRY_RUN == 0)); then
        mkdir -p "$(dirname "$dst")"
        ln -s "$src" "$dst"
    fi
}

# Safely inject, update, or remove a managed BEGIN/END block inside a single file.
manage_marker_block() {
    local dst=$1
    local block_id=$2
    local content_file=$3
    local label=$4

    python3 - "$dst" "$block_id" "$content_file" "$UNINSTALL" "$DRY_RUN" "$label" <<'PY'
import datetime
import os
import shutil
import sys

dst, block_id, content_file, uninstall_s, dry_run_s, label = sys.argv[1:7]
uninstall = uninstall_s == "1"
dry_run = dry_run_s == "1"

begin_marker = f"<!-- BEGIN {block_id} (managed by agent-kit/install.sh; do not edit inside) -->"
end_marker = f"<!-- END {block_id} -->"

def prefix(action):
    if action == "plan":
        return "[DRY-RUN]  " if dry_run else "[APPLY]    "
    return f"[{action}]".ljust(11)

exists = os.path.exists(dst)
existing = ""
if exists:
    if os.path.islink(dst):
        print(f"[CONFLICT]  {dst} is a symlink; refusing to mutate single-file rule ({label})", file=sys.stderr)
        sys.exit(2)
    with open(dst, "r", encoding="utf-8") as f:
        existing = f.read()

has_begin = begin_marker in existing
has_end = end_marker in existing

if has_begin != has_end:
    print(f"[CONFLICT]  {dst} has malformed managed markers for {block_id}; please inspect manually", file=sys.stderr)
    sys.exit(2)

if uninstall:
    if not exists or not has_begin:
        print(f"[SKIP]      {dst} has no managed block ({label})")
        sys.exit(0)
    pre, rest = existing.split(begin_marker, 1)
    _, post = rest.split(end_marker, 1)
    new_text = (pre.rstrip("\n") + "\n\n" + post.lstrip("\n")).strip("\n")
    if new_text:
        new_text += "\n"
    if not new_text:
        print(f"{prefix('plan')} remove empty {dst} after stripping managed block ({label})")
        if not dry_run:
            os.remove(dst)
    else:
        print(f"{prefix('plan')} strip managed block from {dst}, preserving user content ({label})")
        if not dry_run:
            with open(dst, "w", encoding="utf-8") as f:
                f.write(new_text)
    sys.exit(0)

with open(content_file, "r", encoding="utf-8") as f:
    body = f.read().strip("\n")

managed_block = f"{begin_marker}\n{body}\n{end_marker}\n"

if not exists:
    print(f"{prefix('plan')} create {dst} with managed block ({label})")
    if not dry_run:
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        with open(dst, "w", encoding="utf-8") as f:
            f.write(managed_block)
    sys.exit(0)

if has_begin:
    pre, rest = existing.split(begin_marker, 1)
    _, post = rest.split(end_marker, 1)
    new_text = pre + managed_block.rstrip("\n") + post
    if new_text == existing:
        print(f"[SKIP]      {dst} managed block already up to date ({label})")
        sys.exit(0)
    print(f"{prefix('plan')} update managed block in-place in {dst} ({label})")
    if not dry_run:
        with open(dst, "w", encoding="utf-8") as f:
            f.write(new_text)
    sys.exit(0)

# File exists without managed block yet -> backup only if non-empty, then append
if existing.strip():
    ts = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    backup = f"{dst}.bak.{ts}"
    new_text = existing.rstrip("\n") + "\n\n" + managed_block
    print(f"{prefix('plan')} backup {dst} -> {backup} and append managed block ({label})")
    if not dry_run:
        shutil.copy2(dst, backup)
        with open(dst, "w", encoding="utf-8") as f:
            f.write(new_text)
else:
    print(f"{prefix('plan')} populate empty {dst} with managed block ({label})")
    if not dry_run:
        with open(dst, "w", encoding="utf-8") as f:
            f.write(managed_block)
PY
    local rc=$?
    if ((rc == 2)); then
        CONFLICTS=$((CONFLICTS + 1))
    elif ((rc != 0)); then
        exit "$rc"
    fi
}

# Optional global gitignore management for `.workdocs/`
manage_global_gitignore() {
    local excludes_file
    excludes_file=$(HOME="$TARGET_HOME" git config --global --path --get core.excludesfile 2>/dev/null || true)
    if [[ -z "$excludes_file" ]]; then
        excludes_file="$TARGET_HOME/.config/git/ignore"
        if ((UNINSTALL == 0)); then
            log_plan "set global git core.excludesfile = $excludes_file"
            if ((DRY_RUN == 0)); then
                mkdir -p "$(dirname "$excludes_file")"
                HOME="$TARGET_HOME" git config --global core.excludesfile "$excludes_file"
            fi
        fi
    fi

    local begin="# BEGIN agent-kit:workdocs"
    local end="# END agent-kit:workdocs"

    python3 - "$excludes_file" "$begin" "$end" "$UNINSTALL" "$DRY_RUN" <<'PY'
import os, sys

path, begin, end, uninstall_s, dry_run_s = sys.argv[1:6]
uninstall = uninstall_s == "1"
dry_run = dry_run_s == "1"
pfx = "[DRY-RUN]  " if dry_run else "[APPLY]    "

exists = os.path.exists(path)
text = open(path, "r", encoding="utf-8").read() if exists else ""

if uninstall:
    if begin not in text or end not in text:
        print(f"[SKIP]      {path} has no agent-kit gitignore block")
        sys.exit(0)
    pre, rest = text.split(begin, 1)
    _, post = rest.split(end, 1)
    new_text = (pre.rstrip("\n") + "\n" + post.lstrip("\n")).strip("\n")
    if new_text:
        new_text += "\n"
    print(f"{pfx} remove agent-kit `.workdocs/` block from {path}")
    if not dry_run:
        with open(path, "w", encoding="utf-8") as f:
            f.write(new_text)
    sys.exit(0)

# Check if already ignored via managed block or user line
lines = [ln.strip() for ln in text.splitlines()]
if begin in text or ".workdocs/" in lines or ".workdocs" in lines:
    print(f"[SKIP]      {path} already ignores .workdocs/")
    sys.exit(0)

block = f"{begin}\n.workdocs/\n{end}\n"
sep = "\n" if text and not text.endswith("\n") else ""
new_text = text + sep + block
print(f"{pfx} add `.workdocs/` to global gitignore {path}")
if not dry_run:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(new_text)
PY
}

# ---------------------------------------------------------------------------
# Main Execution
# ---------------------------------------------------------------------------
MODE_LABEL="INSTALL"
((UNINSTALL == 1)) && MODE_LABEL="UNINSTALL"
((DRY_RUN == 1)) && MODE_LABEL="$MODE_LABEL (DRY-RUN)"
log_info "Mode: $MODE_LABEL | Target HOME: $TARGET_HOME"

# 1. Shared Skills (~/.agents/skills/<name>) — natively discovered by Codex, dsh
if target_enabled "skills"; then
    for skill_dir in "$SKILLS_SRC_DIR"/*; do
        [[ -d "$skill_dir" && -f "$skill_dir/SKILL.md" ]] || continue
        skill_name=$(basename "$skill_dir")
        manage_symlink "$skill_dir" "$TARGET_HOME/.agents/skills/$skill_name" "shared skill: $skill_name"
    done
fi

# 2. AGY (Antigravity) global rule & skills — dedicated symlinks in ~/.gemini/config/
#    Antigravity reads global skills from ~/.gemini/config/skills/ (not ~/.agents/skills/).
if target_enabled "agy"; then
    if [[ -d "$TARGET_HOME/.gemini" || "$EXPLICIT_ONLY" == "1" ]]; then
        manage_symlink "$RULE_SRC" "$TARGET_HOME/.gemini/config/rules/agent-kit-core.md" "AGY global rule"
        for skill_dir in "$SKILLS_SRC_DIR"/*; do
            [[ -d "$skill_dir" && -f "$skill_dir/SKILL.md" ]] || continue
            skill_name=$(basename "$skill_dir")
            manage_symlink "$skill_dir" "$TARGET_HOME/.gemini/config/skills/$skill_name" "AGY global skill: $skill_name"
        done
    else
        log_skip "AGY directory $TARGET_HOME/.gemini not found (use --only agy to create)"
    fi
fi

# 3. Codex global rule — managed block in ~/.codex/AGENTS.md
if target_enabled "codex"; then
    if [[ -d "$TARGET_HOME/.codex" || "$EXPLICIT_ONLY" == "1" ]]; then
        manage_marker_block "$TARGET_HOME/.codex/AGENTS.md" "agent-kit:core-collaboration" "$RULE_SRC" "Codex global rule"
    else
        log_skip "Codex directory $TARGET_HOME/.codex not found (use --only codex to create)"
    fi
fi

# 4. dsh (DeepSeek Harness) global rule — managed block in ~/.dsh/AGENTS.md
if target_enabled "dsh"; then
    if [[ -d "$TARGET_HOME/.dsh" || "$EXPLICIT_ONLY" == "1" ]]; then
        manage_marker_block "$TARGET_HOME/.dsh/AGENTS.md" "agent-kit:core-collaboration" "$RULE_SRC" "dsh global rule"
    else
        log_skip "dsh directory $TARGET_HOME/.dsh not found (use --only dsh to create)"
    fi
fi

# 5. Optional global gitignore for `.workdocs/`
if ((WITH_GLOBAL_GITIGNORE == 1)); then
    manage_global_gitignore
fi

# 6. Informational dependency checks (read-only)
if ((UNINSTALL == 0)); then
    if command -v gitleaks >/dev/null 2>&1; then
        log_info "External tool check: gitleaks found ($(command -v gitleaks))"
    else
        log_info "External tool hint: 'gitleaks' not found on PATH (safe-git-commit will use regex fallback; install gitleaks for full secret scanning)"
    fi
    if [[ -f "$UPSTREAM_MANIFEST" ]]; then
        active_upstream=$(grep -Ev '^[[:space:]]*(#|$)' "$UPSTREAM_MANIFEST" || true)
        if [[ -n "$active_upstream" ]]; then
            log_info "Note: upstream-skills.txt contains external skill entries to sync separately"
        fi
    fi
fi

if ((CONFLICTS > 0)); then
    log_info "Completed with ${CONFLICTS} conflict(s) skipped (existing files were NOT overwritten)."
    exit 2
fi

log_info "Done."
