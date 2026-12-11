#!/usr/bin/env bash
# Isolated self-test suite for agent-kit.
# Runs entirely inside a temporary directory under /tmp; never touches real $HOME.

set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO_ROOT=$(cd "$SCRIPT_DIR/.." && pwd)
INSTALLER="$REPO_ROOT/install.sh"
AUDIT="$REPO_ROOT/skills/safe-git-commit/scripts/pre-commit-audit.sh"

TMP_ROOT=$(mktemp -d /tmp/agent-kit-test.XXXXXX)
trap 'rm -rf "$TMP_ROOT"' EXIT

PASS_COUNT=0
assert_eq() {
    local actual=$1 expected=$2 msg=$3
    if [[ "$actual" != "$expected" ]]; then
        echo "ASSERT FAIL: $msg (expected='$expected', actual='$actual')" >&2
        exit 1
    fi
    PASS_COUNT=$((PASS_COUNT + 1))
}

assert_file_exists() {
    local p=$1 msg=$2
    if [[ ! -e "$p" && ! -L "$p" ]]; then
        echo "ASSERT FAIL: $msg (missing: $p)" >&2
        exit 1
    fi
    PASS_COUNT=$((PASS_COUNT + 1))
}

assert_not_exists() {
    local p=$1 msg=$2
    if [[ -e "$p" || -L "$p" ]]; then
        echo "ASSERT FAIL: $msg (should not exist: $p)" >&2
        exit 1
    fi
    PASS_COUNT=$((PASS_COUNT + 1))
}

# ===========================================================================
# Part 1: install.sh tests (dry-run, non-destructive install, idempotency,
#         conflict protection, global gitignore, clean uninstall)
# ===========================================================================
FAKE_HOME="$TMP_ROOT/fake-home"
mkdir -p "$FAKE_HOME/.agents/skills/ccf-existing" \
         "$FAKE_HOME/.gemini/config/skills/agy-existing" \
         "$FAKE_HOME/.codex" \
         "$FAKE_HOME/.dsh"

printf 'existing third-party skill\n' > "$FAKE_HOME/.agents/skills/ccf-existing/SKILL.md"
printf 'existing agy skill\n' > "$FAKE_HOME/.gemini/config/skills/agy-existing/SKILL.md"
printf '# My Existing AGY GEMINI.md\nKeep me untouched.\n' > "$FAKE_HOME/.gemini/GEMINI.md"
printf '# My Existing Codex Rules\nDo not overwrite me.\n' > "$FAKE_HOME/.codex/AGENTS.md"
printf '# My Existing dsh Rules\nKeep my dsh settings.\n' > "$FAKE_HOME/.dsh/AGENTS.md"

echo "== Test 1: --dry-run makes zero changes =="
"$INSTALLER" --home "$FAKE_HOME" --dry-run --with-global-gitignore >/dev/null
assert_not_exists "$FAKE_HOME/.agents/skills/doc-driven-workflow" "dry-run must not link skills"
assert_not_exists "$FAKE_HOME/.agents/skills/paper-brief-zh" "dry-run must not link paper-brief-zh"
assert_not_exists "$FAKE_HOME/.gemini/config/rules/agent-kit-core.md" "dry-run must not link AGY rule"
assert_not_exists "$FAKE_HOME/.gemini/config/skills/doc-driven-workflow" "dry-run must not link AGY skills"
assert_not_exists "$FAKE_HOME/.gemini/config/skills/paper-brief-zh" "dry-run must not link AGY paper-brief-zh"
assert_eq "$(grep -c 'BEGIN agent-kit' "$FAKE_HOME/.codex/AGENTS.md" || true)" "0" "dry-run must not edit Codex AGENTS.md"
assert_not_exists "$FAKE_HOME/.config/git/ignore" "dry-run must not create global gitignore"

echo "== Test 2: non-destructive install preserves existing content =="
"$INSTALLER" --home "$FAKE_HOME" --with-global-gitignore >/dev/null
assert_file_exists "$FAKE_HOME/.agents/skills/doc-driven-workflow/SKILL.md" "doc-driven-workflow linked"
assert_file_exists "$FAKE_HOME/.agents/skills/safe-git-commit/SKILL.md" "safe-git-commit linked"
assert_file_exists "$FAKE_HOME/.agents/skills/paper-brief-zh/SKILL.md" "paper-brief-zh linked"
assert_eq "$(cat "$FAKE_HOME/.agents/skills/ccf-existing/SKILL.md")" "existing third-party skill" "existing skill untouched"
assert_file_exists "$FAKE_HOME/.gemini/config/rules/agent-kit-core.md" "AGY rule symlinked"
assert_file_exists "$FAKE_HOME/.gemini/config/skills/doc-driven-workflow/SKILL.md" "AGY doc-driven-workflow linked"
assert_file_exists "$FAKE_HOME/.gemini/config/skills/safe-git-commit/SKILL.md" "AGY safe-git-commit linked"
assert_file_exists "$FAKE_HOME/.gemini/config/skills/paper-brief-zh/SKILL.md" "AGY paper-brief-zh linked"
assert_eq "$(cat "$FAKE_HOME/.gemini/config/skills/agy-existing/SKILL.md")" "existing agy skill" "existing AGY skill untouched"
assert_eq "$(grep -c 'Keep me untouched' "$FAKE_HOME/.gemini/GEMINI.md")" "1" "AGY GEMINI.md untouched"
assert_eq "$(grep -c 'Do not overwrite me' "$FAKE_HOME/.codex/AGENTS.md")" "1" "Codex user rules preserved"
assert_eq "$(grep -c 'BEGIN agent-kit:core-collaboration' "$FAKE_HOME/.codex/AGENTS.md")" "1" "Codex marker injected"
assert_eq "$(grep -c 'Keep my dsh settings' "$FAKE_HOME/.dsh/AGENTS.md")" "1" "dsh user rules preserved"
assert_eq "$(grep -c 'BEGIN agent-kit:core-collaboration' "$FAKE_HOME/.dsh/AGENTS.md")" "1" "dsh marker injected"
assert_eq "$(ls "$FAKE_HOME/.codex"/AGENTS.md.bak.* | wc -l | tr -d ' ')" "1" "Codex backup created once"
assert_eq "$(grep -c '^\.workdocs/$' "$FAKE_HOME/.config/git/ignore")" "1" "global gitignore has .workdocs/"

echo "== Test 3: idempotent re-run =="
codex_before=$(cat "$FAKE_HOME/.codex/AGENTS.md")
"$INSTALLER" --home "$FAKE_HOME" --with-global-gitignore >/dev/null
codex_after=$(cat "$FAKE_HOME/.codex/AGENTS.md")
assert_eq "$codex_after" "$codex_before" "re-run is byte-identical"
assert_eq "$(ls "$FAKE_HOME/.codex"/AGENTS.md.bak.* | wc -l | tr -d ' ')" "1" "re-run does not create extra backup"

echo "== Test 4: --uninstall cleanly restores original files =="
"$INSTALLER" --home "$FAKE_HOME" --uninstall --with-global-gitignore >/dev/null
assert_not_exists "$FAKE_HOME/.agents/skills/doc-driven-workflow" "doc-driven-workflow unlinked"
assert_not_exists "$FAKE_HOME/.agents/skills/safe-git-commit" "safe-git-commit unlinked"
assert_not_exists "$FAKE_HOME/.agents/skills/paper-brief-zh" "paper-brief-zh unlinked"
assert_not_exists "$FAKE_HOME/.gemini/config/rules/agent-kit-core.md" "AGY rule unlinked"
assert_not_exists "$FAKE_HOME/.gemini/config/skills/doc-driven-workflow" "AGY doc-driven-workflow unlinked"
assert_not_exists "$FAKE_HOME/.gemini/config/skills/safe-git-commit" "AGY safe-git-commit unlinked"
assert_not_exists "$FAKE_HOME/.gemini/config/skills/paper-brief-zh" "AGY paper-brief-zh unlinked"
assert_eq "$(cat "$FAKE_HOME/.agents/skills/ccf-existing/SKILL.md")" "existing third-party skill" "third-party skill intact after uninstall"
assert_eq "$(cat "$FAKE_HOME/.gemini/config/skills/agy-existing/SKILL.md")" "existing agy skill" "existing AGY skill intact after uninstall"
assert_eq "$(cat "$FAKE_HOME/.codex/AGENTS.md")" $'# My Existing Codex Rules\nDo not overwrite me.' "Codex AGENTS.md restored cleanly"
assert_eq "$(cat "$FAKE_HOME/.dsh/AGENTS.md")" $'# My Existing dsh Rules\nKeep my dsh settings.' "dsh AGENTS.md restored cleanly"
assert_eq "$(grep -c '\.workdocs/' "$FAKE_HOME/.config/git/ignore" || true)" "0" "global gitignore block removed"

echo "== Test 5: conflict protection never overwrites foreign skill =="
CONFLICT_HOME="$TMP_ROOT/conflict-home"
mkdir -p "$CONFLICT_HOME/.agents/skills/safe-git-commit" \
         "$CONFLICT_HOME/.gemini/config/skills/paper-brief-zh"
printf 'custom user version\n' > "$CONFLICT_HOME/.agents/skills/safe-git-commit/SKILL.md"
printf 'custom agy version\n' > "$CONFLICT_HOME/.gemini/config/skills/paper-brief-zh/SKILL.md"
set +e
"$INSTALLER" --home "$CONFLICT_HOME" --only skills,agy >/dev/null 2>&1
rc=$?
set -e
assert_eq "$rc" "2" "installer returns exit 2 on conflict"
assert_eq "$(cat "$CONFLICT_HOME/.agents/skills/safe-git-commit/SKILL.md")" "custom user version" "foreign skill not overwritten"
assert_eq "$(cat "$CONFLICT_HOME/.gemini/config/skills/paper-brief-zh/SKILL.md")" "custom agy version" "foreign AGY skill not overwritten"
assert_file_exists "$CONFLICT_HOME/.agents/skills/doc-driven-workflow/SKILL.md" "non-conflicting skill still linked"
assert_file_exists "$CONFLICT_HOME/.gemini/config/skills/safe-git-commit/SKILL.md" "non-conflicting AGY skill still linked"

# ===========================================================================
# Part 2: pre-commit-audit.sh tests
# ===========================================================================
TEST_REPO="$TMP_ROOT/sample-repo"
mkdir -p "$TEST_REPO"
git -C "$TEST_REPO" init -q
git -C "$TEST_REPO" config user.name "Test Author"
git -C "$TEST_REPO" config user.email "author@example.com"

run_audit() {
    (cd "$TEST_REPO" && "$AUDIT" --skip-gitleaks "$@" >/dev/null 2>&1)
}

echo "== Test 6: clean small commit passes (initial commit without HEAD) =="
printf 'int add(int a, int b) { return a + b; }\n' > "$TEST_REPO/math.c"
git -C "$TEST_REPO" add math.c
run_audit
git -C "$TEST_REPO" commit -q -m "init math"
PASS_COUNT=$((PASS_COUNT + 1))

echo "== Test 7: secret file (.env) blocked =="
printf 'DB_PASS=dummy\n' > "$TEST_REPO/.env"
git -C "$TEST_REPO" add .env
if run_audit; then
    echo "ASSERT FAIL: .env should have failed audit" >&2
    exit 1
fi
git -C "$TEST_REPO" reset -q HEAD .env
rm "$TEST_REPO/.env"
PASS_COUNT=$((PASS_COUNT + 1))

echo "== Test 8: secret token content blocked =="
# Assemble synthetic test token dynamically so this test file itself stays clean
tok="ghp_"$(printf 'A1b2C3d4E5f6G7h8I9j0K1L2')
printf 'const char *t = "%s";\n' "$tok" > "$TEST_REPO/leak.c"
git -C "$TEST_REPO" add leak.c
if run_audit; then
    echo "ASSERT FAIL: synthetic token should have failed audit" >&2
    exit 1
fi
git -C "$TEST_REPO" reset -q HEAD leak.c
rm "$TEST_REPO/leak.c"
PASS_COUNT=$((PASS_COUNT + 1))

echo "== Test 9: hardcoded host path blocked =="
fake_path="/""home""/alice/workspace/proj"
printf 'path=%s\n' "$fake_path" > "$TEST_REPO/cfg.txt"
git -C "$TEST_REPO" add cfg.txt
if run_audit; then
    echo "ASSERT FAIL: hardcoded local path should have failed audit" >&2
    exit 1
fi
git -C "$TEST_REPO" reset -q HEAD cfg.txt
rm "$TEST_REPO/cfg.txt"
PASS_COUNT=$((PASS_COUNT + 1))

echo "== Test 10: transient working docs blocked (.workdocs & HANDOFF) =="
mkdir -p "$TEST_REPO/.workdocs"
printf 'draft notes\n' > "$TEST_REPO/.workdocs/plan.md"
git -C "$TEST_REPO" add -f .workdocs/plan.md
if run_audit; then
    echo "ASSERT FAIL: .workdocs/plan.md should have failed audit" >&2
    exit 1
fi
run_audit --allow-docs
git -C "$TEST_REPO" reset -q HEAD .workdocs/plan.md
rm -rf "$TEST_REPO/.workdocs"
PASS_COUNT=$((PASS_COUNT + 1))

echo "== Test 11: core line cap (500) enforced, tests separated =="
seq 1 520 | awk '{printf "int f_%d(void) { return %d; }\n", $1, $1}' > "$TEST_REPO/big.c"
git -C "$TEST_REPO" add big.c
if run_audit; then
    echo "ASSERT FAIL: 520-line core commit should fail default 500 cap" >&2
    exit 1
fi
run_audit --max-lines 600
git -C "$TEST_REPO" reset -q HEAD big.c
rm "$TEST_REPO/big.c"

mkdir -p "$TEST_REPO/tests"
seq 1 550 | awk '{printf "/* test line %d */\n", $1}' > "$TEST_REPO/tests/big_test.c"
git -C "$TEST_REPO" add tests/big_test.c
run_audit
git -C "$TEST_REPO" reset -q HEAD tests/big_test.c
rm -rf "$TEST_REPO/tests"
PASS_COUNT=$((PASS_COUNT + 1))

echo "ALL TESTS PASSED (${PASS_COUNT} assertions)"
