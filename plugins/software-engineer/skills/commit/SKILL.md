---
name: commit
description: Use this skill when the user asks to commit staged changes or create a git commit. Validates the staging area, drafts a convention-aligned message, and commits after explicit approval.
---

# Commit Workflow

## Gotchas

- **Script Resolution**: Resolve `scripts/<script>.sh` relative to this `SKILL.md`'s directory, NOT the target repository root.
- **Scripts as Black Boxes**: NEVER read script contents under any circumstances. Rely solely on `--help` for usage, input/output format, and exit codes, and act strictly on reported output and exit status.
- **Skipped Checks**: When a script reports a skipped check, inform the user, continue, and compensate with manual review.
- **No Auto-Stage**: NEVER stage files (e.g., `git add`, `git commit -a`/`--all`). Only work with already staged files.
- **No Hook Bypass**: NEVER bypass git hooks (e.g., `--no-verify`).
- **Isolated Subagent Review**: Pass ONLY the draft file path and the staged diff file path to `commit-message-reviewer`—NEVER conversation context or rationale. Launch a fresh instance each round (never reuse a prior one) to preserve an unbiased future-reader perspective.

## Workflow

Progress:

- [ ] **Step 1: Run Automated Checks**
  - Run `scripts/check-staging.sh`. On error, STOP and report the output; on a skipped check, retain the staged file list and perform a thorough manual secret review in Step 3.
- [ ] **Step 2: Review Staged Files & Prevent Future Leaks**
  - Run `git diff --cached --stat` alongside Step 1's file list to inspect paths, sizes, and binaries.
  - Flag non-deleted files unsuitable for Git in this repo (secrets, large/binary files, generated/transient artifacts, or local/OS configs), report each with its reason, and ask the user to verify.
  - If the user chooses to unstage any files:
    - Unstage them; for recurring unignored artifacts, propose a generalized `.gitignore` (or `.git/info/exclude` for personal/OS files) rule, apply only after confirmation, and leave it unstaged (note if tracked files need untracking).
    - Restart from Step 1.
- [ ] **Step 3: Review Content Security**
  - Review the full staged diff, excluding lock/generated files via pathspecs (e.g., `git diff --cached -- . ':!<pattern>'`).
  - Check for hardcoded secrets (API keys, passwords, tokens); if found, STOP and report only the file path and line number (redact values).
  - Once the content security check passes, save a staged diff snapshot as `staged-diff.txt` in the runtime's conversation temp directory (overwriting any prior snapshot)—NEVER inside the target repository. Include both the full staged file summary (e.g., `git diff --cached --name-status` or `--stat`, covering all staged files including lock, generated, and binary files) and the filtered staged diff from this step.
- [ ] **Step 4: Draft Commit Message**
  - Check `AGENTS.md` (if present), any repo commitlint config, and `git log --oneline -n 10` for conventions (e.g., type/scope); default to Conventional Commits.
  - Write an imperative subject describing what changed, and a body explaining why (motivation and context) without restating the diff.
  - Save the draft as `commit-message-draft.txt` in the runtime's conversation temp directory (overwriting any prior draft)—NEVER inside the target repository.
  - Validate and refine the draft iteratively (up to 3 subagent review rounds):
    1. **Format & Convention Check**: Run `scripts/check-message.sh <commit-message-file>` and manually validate against Conventional Commits and repo conventions. When no repo commitlint config exists and an explicit repo convention conflicts with a default linter rule, follow the repo convention for that rule while satisfying all other checks. Revise and re-validate until checks pass.
    2. **Semantic Review**: Launch a fresh `commit-message-reviewer` with only `<commit-message-file>` and `<staged-diff-file>` and act on `Verdict` `Result`:
       - `PASS` (`Blocking: 0`): Exit loop.
       - `FAIL` / `NEEDS_INPUT`: For `NEEDS_INPUT`, gather the missing rationale from the codebase, diff, or conversation history—or ask the user if unavailable. Update the draft to include any rationale and resolve all `Blocking` findings, then repeat from **Format & Convention Check**.
       - After 3 rounds without `PASS`, stop and include unresolved findings when presenting the draft.
  - Present the draft and await EXPLICIT approval. If the user requests edits, update the draft, re-run **Format & Convention Check**, and re-request approval.
- [ ] **Step 5: Execute Commit**
  - Run `git commit -F <commit-message-file>` directly with no additional flags.
  - On success, report the commit hash.
  - On git or hook failures (including `index.lock` conflicts—never delete `index.lock`), report the error output and STOP (excluding runtime/sandbox permission retries).
- [ ] **Step 6: Run Retrospective**
  - After a successful commit, invoke the `retrospective` skill.
