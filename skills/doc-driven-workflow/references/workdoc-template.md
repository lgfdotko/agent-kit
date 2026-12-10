# Workdoc: <Topic Name>

Updated: <YYYY-MM-DD>

## 1. Checkpoint（回退锚点）
- **Branch**: `<branch-name>`
- **Last-known-good commit**: `<short-sha>` (`<commit-subject>`)
- **Rollback**: `git checkout <short-sha>` / `git revert <range>`
- **Active scope**: <1-2 sentences stating current phase goal and out-of-scope boundaries>

## 2. Aligned Decisions（共识账本）
| # | Decision | Rationale / Why Not Alternative | Status |
| :-: | :--- | :--- | :--- |
| D1 | <settled rule or choice> | <why this over B> | Locked |

## 3. Open Issues（待议清单）

### Issue 1: [<Layer/Area>] <Concise Title>
- **Symptom / Root cause**: <concise diagnosis with relative `path:line` pointers>
- **Options**:
  - Option A: <pros/cons>
  - Option B: <pros/cons>
- **Decision needed**: <exact question(s) to align with user>

## 4. Repro & Verify（复现与验收）
- **Build / Check**:
  ```bash
  <exact reproducible command>
  ```
- **Pass criteria**: <exit code 0 + concrete expected output / marker>
- **Last verified**: `<YYYY-MM-DD>` on `<short-sha>` — `<PASS/FAIL summary>`
