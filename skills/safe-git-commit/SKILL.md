---
name: safe-git-commit
description: >-
  Plan atomic, reviewable Git commits (150-300 line sweet spot, 500 line cap)
  and run a deterministic pre-commit audit blocking secrets (via gitleaks),
  host paths/identities, and transient working docs before committing. Use
  whenever preparing to stage or commit changes in any Git repository.
---

# Safe & Atomic Git Commit（原子提交与安全门禁）

> Upstream inspiration: open-source `atomic-commits` skills (`nullswan/atomic-commits`, `ericmjl/skills`) and `gitleaks` pre-commit workflows.
> Key adaptations:
> 1. Adds a deterministic pre-commit audit script (`scripts/pre-commit-audit.sh`) combining `gitleaks` + host-privacy scan + working-doc blocking + line-budget checks.
> 2. Encodes the 150–300 line sweet spot / 500 line hard cap with explicit buildability and artifact-type exceptions.
> 3. Handles multi-repo / submodule commit ordering cleanly.

## Mandatory Rules Before Any `git commit`

### 1. Inspect First — Never Blanket-Stage
- Run `git status` and `git diff --stat` to inspect every changed and untracked file.
- **Never** run `git add -A` or `git add .` when unrelated edits, untracked scratch files, or multiple logical changes exist in the working tree. Stage explicitly by file path (or patch hunk).
- Leave unowned/unrelated working-tree changes untouched.

### 2. Split into Atomic Commits
- Group staged changes by **single logical responsibility** (e.g., core feature, bug fix, refactor, tests, formal docs).
- **Line-count budget (net additions + deletions on core code)**:
  - **Sweet spot**: `150–300` lines.
  - **Warning threshold**: `400` lines.
  - **Hard cap**: `500` lines — split into smaller logical commits unless the user explicitly waives the cap.
- **Two rational exceptions**:
  1. **Atomic & buildable beats line count**: never split a single cohesive change into intermediate commits that fail to compile or break basic tests just to stay under 500 lines.
  2. **Separate by artifact type**: pure tests, formal documentation, generated files/lockfiles, or pure mechanical renames should be their own commits so they do not inflate core-logic commit counts.
- **Submodules**: commit inside submodules first, then commit the superproject's submodule pointer update as a dedicated tiny commit.
- **Commit messages**: concise, imperative, descriptive of *why/what*. Do **not** add unsolicited AI attribution footers (e.g., `Co-authored-by: ...`).

### 3. Run the Deterministic Pre-Commit Audit Script
Before **every** `git commit`, run the bundled audit script from this skill's directory against the current repository's staged index:

```bash
<path-to-this-skill>/scripts/pre-commit-audit.sh
```

What the script enforces automatically on `git diff --cached`:
1. **Secrets & credentials**: runs `gitleaks protect --staged --no-banner` if `gitleaks` is installed; otherwise warns and runs built-in regex + sensitive-filename checks (`.env`, `*.pem`, `*.key`, private key blocks, common API token prefixes).
2. **Host privacy & portability**: flags hardcoded local user paths (`/home/<user>`, `/Users/<user>`, `/data/<user>/`, `C:\Users\<user>`), current username, hostname, and `git config user.email`.
3. **Transient working docs & scratch files**: blocks `.workdocs/`, `.omc/`, `HANDOFF*`, `SCRATCH*`, `NOTES*`, `TODO*.md`, date-stamped drafts (`*-20YYYYMMDD*.md`), `*.log`, `*.tmp`, `*.bak`, `.DS_Store`.
4. **Line-count budget**: reports core-code and total diff lines, failing above `500` lines unless explicitly overridden (`--max-lines <N>`).

If the audit fails:
- Unstage offending files or fix the leak immediately.
- Only use explicit override flags (`--allow-docs`, `--allow-privacy`, `--max-lines N`) when the user has explicitly reviewed and approved the exception.

### 4. Semantic Review & Push Guardrail
- For every newly staged `.md` file, confirm it is **formal repository documentation** (`README.md`, `docs/<stable-doc>.md`) rather than a temporary working note.
- If the repository provides its own portability/lint/test gate (e.g., `scripts/check-repository-portability.sh`), run it before committing.
- **Never run `git push`** unless the user explicitly approves pushing.
