# agent-kit

[简体中文](README.md) | English

A personal, cross-agent rules and skills repository (Single Source of Truth) for **Antigravity (AGY)**, **Codex**, and **DeepSeek Harness (`dsh`)**—turning strong foundation models into disciplined senior engineers who **brief clearly, align before coding, verify with real evidence, leave rollback checkpoints, and commit safely**.

---

## What This Kit Does for You

### 1. Tech Leader Communication Style (Fast Alignment & Decision-Making)
Eliminate walls of raw code dumps, file/line clutter, and unexplained jargon:
- For architecture trade-offs, root-cause analysis, design comparisons, and status updates, the agent defaults to a **Senior Engineer → Tech Leader** perspective: **lead with the conclusion, macro framing, and first principles** so you can grasp the picture and decide within 3–5 minutes, drilling into implementation details only on demand.
- Whenever introducing a new architecture or domain concept, it explains **"why it exists and what it does"** in one plain-language sentence plus a minimal flow diagram before diving into code.

### 2. Align First, Code Second (Prevent Drift & Over-Eagerness)
- Before any non-trivial change (architecture choice, boundary shift, ambiguous requirement, or high-risk refactor), the agent aligns goal, assumptions, scope, and acceptance criteria in 3–5 sentences—**no code edits before sign-off**. Clear, unambiguous small edits execute immediately with zero ceremony.
- When inheriting existing code or docs, it verifies directly against source code and experiments rather than blindly trusting prior notes or previous agent edits.
- During read-only probes or trial runs on new targets, it **stops immediately on the first blocker, preserves state, and reports root causes**—never silently patching around failures.

### 3. Verification Before Completion
- Never claims "done / fixed / passed" without freshly executed build or test output (exit code + key output) from the current run.
- Forbids masking failures by skipping verifiers, weakening assertions, or substituting partial toy fixtures for end-to-end acceptance.

### 4. Rollback-Ready, Reproducible Doc-Driven Workflow (`doc-driven-workflow`)
- When a task spans multiple phases or uncovers 3+ coupled issues, working notes live in `.workdocs/<topic>.md` (ignored via global gitignore or local `.git/info/exclude`, **never polluting tracked `.gitignore` or commit history**).
- Uses a compact 4-section template: **Checkpoint (rollback anchor) / Aligned Decisions / Open Issues / Repro & Verify** for effortless rollback, reproduction, and session handoff.

### 5. Atomic Commits & Deterministic Safety Gate (`safe-git-commit`)
- Forbids blanket `git add -A`; splits work into single-responsibility, bisectable atomic commits (core-code sweet spot **150–300 lines**, warning **400**, hard cap **500**; atomic buildability takes precedence, and pure tests/docs are counted separately).
- Runs a deterministic audit script ([`pre-commit-audit.sh`](skills/safe-git-commit/scripts/pre-commit-audit.sh)) before every commit to block **secrets/credentials** (`gitleaks` + regex fallback), **host paths/usernames/emails**, and **`.workdocs/` or scratch files** (`HANDOFF*`, `NOTES*`, date-stamped drafts, etc.). Never runs `git push` without explicit approval.

### 6. One-Minute Paper Brief (`paper-brief-zh`)
- When reading or summarizing a paper, defaults to a concise 300–400-character four-section Chinese brief (**Background / Limitations of Prior Work / Core Insight & Approach / Experimental Results & Comparisons**) grounded in verified numbers, baselines, and figure/table/page citations.
- Stops cleanly after section 4 and expands specific details only on follow-up questions.

### 7. One Source of Truth Across AGY, Codex, and `dsh`
- Follows the open [Agent Skills (`SKILL.md`)](https://agentskills.io) specification, symlinking each skill from this single repo into `~/.agents/skills/` (Codex / `dsh`) and `~/.gemini/config/skills/` (AGY's global skill directory) with zero duplication.
- [`install.sh`](install.sh) supports `--dry-run` preview and `--uninstall` clean restoration—**never overwriting pre-existing third-party skills or existing `AGENTS.md` / `GEMINI.md` files**.

---

## Quick Start

```bash
# 1. Clone to your home directory
git clone git@github.com:lgfdotko/agent-kit.git ~/agent-kit
cd ~/agent-kit

# 2. Preview first (zero writes)
./install.sh --dry-run --with-global-gitignore

# 3. Install non-destructively (also ignores .workdocs/ globally)
./install.sh --with-global-gitignore
```

**Recommended external tool**: Install [`gitleaks`](https://github.com/gitleaks/gitleaks) for full secret scanning in `safe-git-commit` (when absent, the audit script warns and falls back to built-in high-confidence regex checks).

---

## Design Philosophy

With today's strong foundation models, piling on dozens of rigid skills creates ceremony, dilutes attention, and degrades performance. This kit follows four minimalist principles:

1. **Razor-thin always-on rule, progressive-disclosure skills**: Keep the always-on rule under ~30 lines—just sharp "brake pads" targeting stubborn failure modes of strong models—while keeping step-by-step SOPs, templates, and scripts inside on-demand skills.
2. **Deterministic scripts for hard gates, LLMs for judgment**: Secrets, host-privacy leaks, scratch files, and line budgets are enforced by shell scripts rather than hoping an LLM spots them in a large diff.
3. **Physical separation between working notes and formal docs**: Exploratory notes stay inside `.workdocs/`; only settled, reader-facing outcomes graduate into `README.md` or `docs/`.
4. **Monorepo core + declarative upstream manifest**: Heavily customized lightweight skills live directly in this repo; verbatim third-party skills go into `upstream-skills.txt`, avoiding `git submodule` overhead.

---

## Repository Layout

```text
agent-kit/
├── README.md                                   # Chinese README
├── README.en.md                                # English README
├── LICENSE
├── install.sh                                  # Non-destructive cross-agent installer / updater / uninstaller
├── upstream-skills.txt                         # Optional manifest for verbatim 3rd-party skills
├── rules/
│   └── core-collaboration.md                   # Thin always-on global rule
├── skills/
│   ├── doc-driven-workflow/                    # Working docs under .workdocs/ (never tracked)
│   │   ├── SKILL.md
│   │   └── references/workdoc-template.md
│   ├── paper-brief-zh/                         # One-minute four-section Chinese paper brief
│   │   └── SKILL.md
│   └── safe-git-commit/                        # Atomic commits + deterministic pre-commit audit
│       ├── SKILL.md
│       └── scripts/pre-commit-audit.sh
└── tests/
    └── test-kit.sh                             # Isolated temp-$HOME & git audit self-test suite
```

---

## Cross-Agent Mapping & Non-Destructive Guarantees

| Source in `agent-kit` | AGY (Antigravity) | Codex | dsh (DeepSeek Harness) | Non-Destructive Mechanism |
| :--- | :--- | :--- | :--- | :--- |
| `skills/<name>/` | `~/.gemini/config/skills/<name>` | `~/.agents/skills/<name>` | *(shared `~/.agents/skills/<name>`)* | Per-skill symlink; skips and warns if a foreign target already exists |
| `rules/core-collaboration.md` | `~/.gemini/config/rules/agent-kit-core.md` | `~/.codex/AGENTS.md` | `~/.dsh/AGENTS.md` | Dedicated file symlink for AGY (never touches `GEMINI.md`); idempotent `BEGIN/END` marker block in Codex/`dsh` with `.bak` backup before first non-empty edit |

---

## Everyday Operations & Extension

```bash
# Install only selected targets (comma-separated: skills,agy,codex,dsh)
./install.sh --only skills,agy,codex

# Refresh Codex / dsh managed blocks after editing rules/core-collaboration.md
# (AGY rule and shared skills are symlinks and update immediately)
./install.sh

# Clean uninstall: strips ONLY symlinks and BEGIN/END blocks created by agent-kit
./install.sh --uninstall --with-global-gitignore

# Run isolated self-tests (uses a temporary $HOME under /tmp)
./tests/test-kit.sh
```

- **Add a new custom/adapted skill**: Create `skills/<name>/SKILL.md` and re-run `./install.sh`.
- **Adopt an unmodified community skill**: Pin its source and ref in [`upstream-skills.txt`](upstream-skills.txt).
- **Project-specific rules**: Keep them inside each project's own `AGENTS.md` and `.agents/skills/`; they layer cleanly on top of this global kit.

---

## Attribution & Upstream References

| Component | Source | Notes |
| :--- | :--- | :--- |
| **Tech Leader Communication Style** | Written in-house | "Conclusion & first-principles first + plain-language concept intro" reporting rule designed to prevent information overload from strong models. |
| `rules/core-collaboration.md` (engineering guardrails) | Distilled from [`obra/superpowers`](https://github.com/obra/superpowers) | Extracted only 3 high-leverage guardrails (align-first, source-of-truth/fail-fast probing, verify-before-completion); dropped heavy mandatory ceremonies. |
| `skills/doc-driven-workflow` | Adapted from [`OthmanAdi/planning-with-files`](https://github.com/OthmanAdi/planning-with-files) | Relocated transient docs into `.workdocs/` (never tracked) and added Git rollback checkpoints and open-issue ledgers. |
| `skills/paper-brief-zh` | Written in-house | One-minute four-section Chinese paper brief (background, gaps, core insight/approach, cited experimental comparisons); stops cleanly until follow-up. |
| `skills/safe-git-commit` | Adapted from community `atomic-commits` + [`gitleaks`](https://github.com/gitleaks/gitleaks) | Combined atomic commit sizing (150–300 / 500 cap) with a deterministic `pre-commit-audit.sh` gate (secrets + host privacy + working-doc blocking). |
