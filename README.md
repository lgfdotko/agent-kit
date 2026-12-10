# agent-kit

Personal, cross-agent rules and skills repository (Single Source of Truth) targeting **Antigravity (AGY)**, **Codex**, and **DeepSeek Harness (`dsh`)**.

## Design Goals

1. **Thin global rule, zero bloat**: Keep always-on instructions under ~40 lines so strong foundation models are guided by sharp guardrails rather than bogged down by rigid ceremony.
2. **Open-standard skills**: Follow the [Agent Skills (`SKILL.md`)](https://agentskills.io) layout so skills share a single `~/.agents/skills/` directory natively across AGY, Codex, and `dsh`.
3. **Non-destructive installation**: Never overwrite pre-existing third-party skills or pre-existing user `AGENTS.md` / `GEMINI.md` files.
4. **Deterministic safety gates**: Pair LLM instructions with real shell checks (`gitleaks`, host-privacy checks, transient-doc blocking, line-count budgets).

## Repository Layout

```text
agent-kit/
├── README.md
├── install.sh                                  # Non-destructive cross-agent installer
├── upstream-skills.txt                         # Optional manifest for verbatim 3rd-party skills
├── rules/
│   └── core-collaboration.md                   # Thin always-on rule (~35 lines)
├── skills/
│   ├── doc-driven-workflow/                    # Working docs under .workdocs/ (never tracked)
│   │   ├── SKILL.md
│   │   └── references/workdoc-template.md
│   └── safe-git-commit/                        # Atomic commits + deterministic audit gate
│       ├── SKILL.md
│       └── scripts/pre-commit-audit.sh
└── tests/
    └── test-kit.sh                             # Isolated temp-$HOME & git audit self-tests
```

## Upstream Attribution

| Component | Upstream Reference | Adaptation Summary |
| :--- | :--- | :--- |
| `rules/core-collaboration.md` | `obra/superpowers` | Distilled only 3 high-leverage guardrails (align-first, source-of-truth/fail-fast probing, verify-before-completion) + Tech Leader reporting style; dropped heavy mandatory workflows. |
| `skills/doc-driven-workflow` | `OthmanAdi/planning-with-files` | Relocated transient docs into `.workdocs/` (via local `.git/info/exclude` or global gitignore), added Git rollback checkpoints and open-issue ledgers. |
| `skills/safe-git-commit` | `atomic-commits` + `gitleaks` | Combined atomic commit splitting (150–300 sweet spot / 500 cap) with a deterministic `pre-commit-audit.sh` script (`gitleaks` + host privacy + working-doc blocking). |

## Cross-Agent Mapping

| Source in `agent-kit` | AGY (Antigravity) | Codex | dsh (DeepSeek Harness) | Non-Destructive Mechanism |
| :--- | :--- | :--- | :--- | :--- |
| `skills/<name>/` | `~/.agents/skills/<name>` | *(shared)* | *(shared)* | Per-skill symlink; skips and warns on naming conflict |
| `rules/core-collaboration.md` | `~/.gemini/config/rules/agent-kit-core.md` | `~/.codex/AGENTS.md` | `~/.dsh/AGENTS.md` | Dedicated rule symlink for AGY; idempotent `BEGIN/END` marker block + `.bak` backup for single-file `AGENTS.md` |

## Usage

Always preview first with `--dry-run`:

```bash
./install.sh --dry-run
```

Install into detected agents (AGY / Codex / `dsh`):

```bash
./install.sh
```

Optional flags:

```bash
# Limit to specific targets (comma-separated: skills,agy,codex,dsh)
./install.sh --only skills,agy,codex

# Also add `.workdocs/` to your global gitignore (~/.config/git/ignore)
./install.sh --with-global-gitignore

# Cleanly remove ONLY symlinks and managed marker blocks created by agent-kit
./install.sh --uninstall
```

### Recommended External Tool

Install [`gitleaks`](https://github.com/gitleaks/gitleaks) for full secret scanning in `safe-git-commit` (the audit script falls back to built-in regex checks if `gitleaks` is absent, with a warning).

## Verification

Run the isolated self-test suite (uses a temporary `$HOME` in `/tmp` and never touches your real config):

```bash
./tests/test-kit.sh
```
