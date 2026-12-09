---
name: commit
description: Use this skill when the user asks to commit staged changes or create a git commit. Validates the staging area, drafts a convention-aligned message, and commits after explicit approval.
---

# Commit Workflow

## Gotchas

- **Script Resolution**: Resolve `scripts/<script_name>.sh` relative to this `SKILL.md`'s directory (e.g., `<skill_directory>/scripts/<script_name>.sh`), NOT the target repository root.
- **Scripts as Black Boxes**: Run `--help` for usage, output format, or exit codes (especially on non-zero exits). Do NOT read script source unless debugging a failure its output cannot explain; act strictly on reported output and exit status, not assumptions about internals.
- **Skipped Checks**: If a script reports that a check was skipped (rather than a hard error), inform the user, continue the workflow, and compensate with manual review.
- **No Auto-Stage**: NEVER run `git add`. Only work with already staged files.
- **No Hook Bypass**: NEVER bypass git hooks (e.g., `--no-verify`) unless explicitly instructed by the user.
- **Isolated Subagent Review**: When invoking `commit-message-reviewer`, pass ONLY the draft file path—NEVER include conversational context, rationale, or explanations. Always launch a new instance per iteration rather than messaging a previous one, preserving an unpolluted future-reader perspective.

## Workflow

Progress:

- [ ] **Step 1: Run Automated Checks**
  - Run `scripts/check-staging.sh`. If it fails with an error (not a skipped check), STOP and inform the user of the error output.
  - If a check was skipped, continue using the staged file list output and perform a more thorough manual secret inspection in Step 3.
- [ ] **Step 2: Review Staged Files & Prevent Future Leaks**
  - Run `git diff --cached --stat` alongside the status-prefixed file list from Step 1 to inspect paths, sizes, and binary markers.
  - For non-deletion entries (ignore staged deletions `D`), flag files that generally should not be tracked in Git—focusing on preventing sensitive data leaks and keeping the repository lean—evaluated in the context of this repository's language and toolchain:
    - **Secrets & sensitive data**: credentials, private keys, local environment configs, auth caches, or local state/database dumps that may contain sensitive data.
    - **Large or binary blobs**: compiled binaries, archives, media, datasets, or other bulky artifacts that degrade Git performance.
    - **Reproducible or transient artifacts**: installed dependencies, build outputs, caches, logs, and temporary files.
    - **Machine- or user-specific files**: OS metadata and personal IDE/tool configs not meant to be shared with the team.
  - If suspicious files are found, report each with the reason and ask the user to verify. If they choose to unstage:
    - Run `git restore --staged <file>`.
    - When an unstaged file represents a recurring class of artifacts (not a one-off mistake) and is not already covered by existing ignore rules, propose a generalized ignore pattern for `.gitignore` (or `.git/info/exclude` for personal/OS-only files) so Git blocks it deterministically in the future. Apply the ignore update only after explicit user confirmation, leave it unstaged (`No Auto-Stage`), and note if an already-tracked file (`M`/`R`) must be untracked separately (e.g., `git rm --cached`) for ignore rules to take effect.
    - Restart from Step 1.
- [ ] **Step 3: Review Content Security**
  - Review the full staged diff, excluding repository-relevant lock files and generated artifacts via pathspecs (e.g., `git diff --cached -- . ':!<pattern>'`).
  - Look for hardcoded secrets (API keys, passwords, tokens). If secrets are found, STOP immediately and report only the file path and line number, redacting the secret value.
- [ ] **Step 4: Draft Commit Message**
  - Check `AGENTS.md` (if available), any repository commitlint config, and `git log --oneline -n 10` for conventions (e.g., type/scope); assume Conventional Commits as the baseline even without a commitlint config.
  - Write an imperative subject describing what changed, and a body explaining why (motivation and context) without restating the diff.
  - Write the draft to a file in the agent runtime's conversation temporary directory—NEVER inside the target repository.
  - Validate and refine the draft iteratively (up to 3 subagent review rounds):
    1. **Format & Convention Check**: Run `scripts/check-message.sh <path-to-commit-file>` and validate the draft manually against Conventional Commits and repository conventions. If the script reports a skipped check, rely on manual validation. If an explicit repository convention conflicts with a default linter rule (when no repository commit lint config exists), follow the repository convention for that specific rule while satisfying all other checks. Revise the draft and re-validate until the checks pass.
    2. **Semantic Review**: Launch a new `commit-message-reviewer` subagent, passing only `<path-to-commit-file>`, and act on `Verdict` `Result`:
       - `PASS` (`Blocking: 0`): Exit the review loop.
       - `FAIL` / `NEEDS_INPUT`: For `NEEDS_INPUT`, check conversation history for the requested rationale; if it cannot be inferred from the codebase, diff, or conversation history, ask the user for the missing rationale before continuing. Update the draft file to incorporate any gathered rationale and resolve all `Blocking` findings, then repeat from **Format & Convention Check**.
       - If still not `PASS` after 3 rounds, stop iterating and include the unresolved findings when presenting the draft below.
  - Present the latest draft to the user and await EXPLICIT approval. If the user requests changes, update the draft file, re-run **Format & Convention Check**, and seek approval again.
- [ ] **Step 5: Execute Commit**
  - Run `scripts/create-commit.sh <path-to-commit-file>`.
  - Report the created commit hash on success; on failure (including failed git hooks), report the error output and stop.
- [ ] **Step 6: Run Retrospective**
  - After a successful commit, invoke the `retrospective` skill.
