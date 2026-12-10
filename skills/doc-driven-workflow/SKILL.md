---
name: doc-driven-workflow
description: >-
  Manage multi-turn complex tasks and 3+ coupled engineering issues using
  persistent working documents under `.workdocs/` for easy rollback,
  reproduction, and handoff without polluting Git repositories. Use when a task
  spans multiple phases, exposes multiple coupled issues requiring sequential
  discussion, or needs reproducible checkpoints and clean session handoff.
---

# Doc-Driven Workflow（工作文档驱动工作流）

> Upstream inspiration: [`OthmanAdi/planning-with-files`](https://github.com/OthmanAdi/planning-with-files).
> Key adaptations:
> 1. Isolates working documents under `.workdocs/` (never repository root, never tracked in Git).
> 2. Adds explicit Git rollback checkpoints (`branch` + last-known-good `commit`) and a numbered open-issues decision ledger.
> 3. Strictly separates transient working docs from formal repository docs (`README.md`, `docs/`).

## When to Use

Activate this skill when:
- A task spans multiple phases or sessions and needs reproducible checkpoints or handoff context;
- Exploration surfaces **3 or more coupled issues** that should be recorded and discussed one by one before editing code;
- You need a clear rollback anchor before risky refactors or cross-module work.

Skip this skill for simple single-turn fixes or quick Q&A.

## Step 1: Ensure `.workdocs/` Is Locally Ignored (Zero Repo Pollution)

Before creating any file in `.workdocs/` inside a Git repository, verify it is ignored **without editing the repository's tracked `.gitignore`**:

```bash
if git rev-parse --git-dir >/dev/null 2>&1; then
  if ! git check-ignore -q .workdocs 2>/dev/null; then
    mkdir -p "$(git rev-parse --git-dir)/info"
    printf '\n.workdocs/\n' >> "$(git rev-parse --git-dir)/info/exclude"
  fi
fi
```

- Never add `.workdocs/` to a repository's tracked `.gitignore` unless the user explicitly asks to.
- Never `git add` files inside `.workdocs/`.

## Step 2: Create or Update `.workdocs/<topic>.md`

Use the 4-section template in [`references/workdoc-template.md`](./references/workdoc-template.md):

1. **Checkpoint（回退锚点）**: Active branch, last-known-good commit hash, and exact rollback command.
2. **Aligned Decisions（共识账本）**: Settled principles, boundaries, and brief "why not option B" notes so future sessions do not re-litigate settled choices.
3. **Open Issues（待议清单）**: Numbered list with root cause, code pointers, candidate options, and decision points for one-by-one review.
4. **Repro & Verify（复现与验收）**: Exact commands and expected pass criteria.

## Step 3: Disciplined Update Cadence

Update `.workdocs/<topic>.md` **only at meaningful state transitions** (never turn it into a noisy per-edit diary):
1. Right after aligning decisions or scope with the user;
2. Right after a milestone verification passes (update the Checkpoint commit hash);
3. When pausing to discuss newly uncovered issues or handing off to a new session.

## Step 4: Promote Only Stable Output to Formal Docs

- Keep working hypotheses, failed probes, and raw issue ledgers inside `.workdocs/`.
- Only when designs or runbooks are stable and meant for other readers/collaborators, distill the clean final result into formal repository documentation (`README.md` or `docs/`).
