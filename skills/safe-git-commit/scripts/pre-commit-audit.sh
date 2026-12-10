#!/usr/bin/env bash
# Deterministic pre-commit audit for the safe-git-commit skill.
# Inspects ONLY staged changes (git diff --cached) for:
#   1. Secrets & credentials (gitleaks if installed + built-in fallback patterns)
#   2. Host privacy & portability leaks (local paths, username, hostname, email)
#   3. Transient working docs & scratch files (.workdocs/, HANDOFF*, *.log, etc.)
#   4. Atomic commit line-count budget (sweet spot <=300, warn >300, fail >500 core lines)

set -euo pipefail

MAX_LINES=500
WARN_LINES=300
ALLOW_DOCS=0
ALLOW_PRIVACY=0
SKIP_GITLEAKS=0

usage() {
    cat <<'EOF'
Usage: pre-commit-audit.sh [options]

Options:
  --max-lines <N>    Hard cap for staged core-code net lines (default: 500)
  --warn-lines <N>   Sweet-spot warning threshold (default: 300)
  --allow-docs       Allow staged paths matching transient-doc patterns
  --allow-privacy    Allow host path/identity matches (use only with explicit approval)
  --skip-gitleaks    Skip gitleaks even if installed (still runs built-in checks)
  -h, --help         Show this help message
EOF
}

while (($# > 0)); do
    case "$1" in
        --max-lines)
            MAX_LINES=${2:?missing value for --max-lines}
            shift 2
            ;;
        --warn-lines)
            WARN_LINES=${2:?missing value for --warn-lines}
            shift 2
            ;;
        --allow-docs)
            ALLOW_DOCS=1
            shift
            ;;
        --allow-privacy)
            ALLOW_PRIVACY=1
            shift
            ;;
        --skip-gitleaks)
            SKIP_GITLEAKS=1
            shift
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

if ! git rev-parse --git-dir >/dev/null 2>&1; then
    echo "FAIL: not inside a Git repository" >&2
    exit 1
fi

STAGED_FILES=$(git diff --cached --name-only --diff-filter=ACMRD)
if [[ -z "$STAGED_FILES" ]]; then
    echo "FAIL: no staged changes found (use explicit 'git add <file>' first)" >&2
    exit 1
fi

FAILURES=0
WARNINGS=0

pass() { printf '[PASS] %s\n' "$1"; }
warn() { printf '[WARN] %s\n' "$1" >&2; WARNINGS=$((WARNINGS + 1)); }
fail() { printf '[FAIL] %s\n' "$1" >&2; FAILURES=$((FAILURES + 1)); }

# Collect staged added lines formatted as "file:line_content" (excludes +++ headers)
ADDED_LINES=$(git diff --cached -U0 --no-color --diff-filter=ACMR | awk '
    /^\+\+\+ b\// { file = substr($0, 7); next }
    /^\+\+\+ /    { next }
    /^\+/         { print file ":" substr($0, 2) }
')

# ---------------------------------------------------------------------------
# 1. Secrets & Sensitive Files
# ---------------------------------------------------------------------------
secret_file_hits=""
while IFS= read -r path; do
    [[ -z "$path" ]] && continue
    base=$(basename "$path")
    lower=$(printf '%s' "$base" | tr '[:upper:]' '[:lower:]')
    case "$lower" in
        .env|.env.*)
            case "$lower" in
                .env.example|.env.sample|.env.template) ;;
                *) secret_file_hits+="$path"$'\n' ;;
            esac
            ;;
        *.pem|*.key|*.p12|*.pfx|id_rsa|id_ed25519|id_ecdsa|credentials.json|secrets.json|secrets.yaml|secrets.yml)
            secret_file_hits+="$path"$'\n'
            ;;
    esac
done <<< "$STAGED_FILES"

if [[ -n "$secret_file_hits" ]]; then
    fail "Sensitive credential file(s) staged:"
    printf '%s' "$secret_file_hits" | sed 's/^/  - /' >&2
fi

if ((SKIP_GITLEAKS == 0)) && command -v gitleaks >/dev/null 2>&1; then
    if gitleaks protect --staged --no-banner --redact >/dev/null 2>&1; then
        pass "gitleaks secret scan"
    else
        fail "gitleaks detected potential secret(s) in staged changes (run 'gitleaks protect --staged' for details)"
    fi
else
    if ((SKIP_GITLEAKS == 0)); then
        warn "gitleaks not installed; running built-in regex fallback (recommended: install gitleaks)"
    fi
fi

# Built-in high-confidence secret regexes (always run as safety net)
SECRET_REGEX='(-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----|AKIA[0-9A-Z]{16}|(ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|xox[baprs]-[A-Za-z0-9-]{10,}|sk-[A-Za-z0-9_-]{24,})'
secret_content_hits=$(printf '%s\n' "$ADDED_LINES" | grep -nE "$SECRET_REGEX" || true)
if [[ -n "$secret_content_hits" ]]; then
    fail "Built-in secret pattern matched in staged added lines:"
    printf '%s\n' "$secret_content_hits" | head -n 10 | sed 's/^/  /' >&2
elif [[ -z "$secret_file_hits" ]]; then
    pass "Built-in secret pattern check"
fi

# ---------------------------------------------------------------------------
# 2. Transient Working Docs & Scratch Files
# ---------------------------------------------------------------------------
doc_hits=""
while IFS= read -r path; do
    [[ -z "$path" ]] && continue
    base=$(basename "$path")
    matched=0
    case "$path" in
        .workdocs/*|*/.workdocs/*|.omc/*|*/.omc/*) matched=1 ;;
    esac
    case "$base" in
        HANDOFF*|SCRATCH*|NOTES*|TODO*.md|WIP*.md|*.log|*.tmp|*.bak|*.bak.*|.DS_Store)
            matched=1
            ;;
    esac
    if ((matched == 0)) && printf '%s\n' "$base" | grep -qE '^.*-20[0-9]{6}.*\.md$'; then
        matched=1
    fi
    if ((matched == 1)); then
        doc_hits+="$path"$'\n'
    fi
done <<< "$(git diff --cached --name-only --diff-filter=ACMR)"

if [[ -n "$doc_hits" ]]; then
    if ((ALLOW_DOCS == 1)); then
        warn "Transient/scratch file(s) allowed via --allow-docs:"
        printf '%s' "$doc_hits" | sed 's/^/  - /' >&2
    else
        fail "Transient working doc(s) or scratch file(s) staged (pass --allow-docs only with explicit user approval):"
        printf '%s' "$doc_hits" | sed 's/^/  - /' >&2
    fi
else
    pass "No transient working docs or scratch files staged"
fi

# ---------------------------------------------------------------------------
# 3. Host Privacy & Portability Leaks
# ---------------------------------------------------------------------------
if ((ALLOW_PRIVACY == 1)); then
    warn "Host privacy & portability check skipped via --allow-privacy"
else
    privacy_fail=0
    PATH_REGEX='(/home/[a-zA-Z0-9._-]+/|/Users/[a-zA-Z0-9._-]+/|/data/[a-zA-Z0-9._-]+/|[A-Za-z]:\\Users\\[a-zA-Z0-9._-]+\\)'
    path_hits=$(printf '%s\n' "$ADDED_LINES" | grep -E "$PATH_REGEX" || true)
    if [[ -n "$path_hits" ]]; then
        fail "Hardcoded local user/workspace path detected in staged lines:"
        printf '%s\n' "$path_hits" | head -n 10 | sed 's/^/  /' >&2
        privacy_fail=1
    fi

    check_identity() {
        local label=$1
        local val=$2
        [[ -z "$val" ]] && return
        ((${#val} < 3)) && return
        [[ "$val" == "localhost" ]] && return
        local hits
        hits=$(printf '%s\n' "$ADDED_LINES" | grep -Fw -- "$val" || true)
        if [[ -n "$hits" ]]; then
            fail "Host identity ($label='$val') detected in staged lines:"
            printf '%s\n' "$hits" | head -n 10 | sed 's/^/  /' >&2
            privacy_fail=1
        fi
    }

    check_identity "username" "$(id -un 2>/dev/null || true)"
    check_identity "hostname" "$(hostname 2>/dev/null || true)"
    check_identity "git-email" "$(git config --get user.email 2>/dev/null || true)"

    if ((privacy_fail == 0)); then
        pass "Host privacy & portability check"
    fi
fi

# ---------------------------------------------------------------------------
# 4. Atomic Commit Line-Count Budget
# ---------------------------------------------------------------------------
read -r TOTAL_LINES CORE_LINES <<< "$(git diff --cached --numstat --diff-filter=ACMRD | awk '
    $1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+$/ {
        n = $1 + $2
        total += n
        f = $3
        is_non_core = (f ~ /\.md$/ || f ~ /(^|\/)tests?\// || f ~ /(^|\/)test_[^\/]+$/ || f ~ /_test\.[^\/]+$/ || f ~ /(package-lock\.json|yarn\.lock|pnpm-lock\.yaml|Cargo\.lock|poetry\.lock)$/)
        if (!is_non_core) {
            core += n
        }
    }
    END { printf "%d %d\n", total + 0, core + 0 }
')"

if ((CORE_LINES > MAX_LINES)); then
    fail "Staged core-code diff is ${CORE_LINES} lines (total: ${TOTAL_LINES}), exceeding hard cap ${MAX_LINES}. Split into atomic commits or pass --max-lines with user approval."
elif ((CORE_LINES > WARN_LINES)); then
    warn "Staged core-code diff is ${CORE_LINES} lines (total: ${TOTAL_LINES}) — above ${WARN_LINES}-line sweet spot, within ${MAX_LINES}-line cap"
elif ((TOTAL_LINES > MAX_LINES)); then
    warn "Staged core-code diff is ${CORE_LINES} lines (OK), but total diff including docs/tests is ${TOTAL_LINES} lines — confirm separation is clean"
else
    pass "Commit size budget (core: ${CORE_LINES} lines, total: ${TOTAL_LINES} lines; sweet spot <=${WARN_LINES}, cap <=${MAX_LINES})"
fi

echo "---"
if ((FAILURES > 0)); then
    echo "AUDIT FAILED: ${FAILURES} failure(s), ${WARNINGS} warning(s)." >&2
    exit 1
fi
echo "AUDIT PASSED: 0 failures, ${WARNINGS} warning(s)."
