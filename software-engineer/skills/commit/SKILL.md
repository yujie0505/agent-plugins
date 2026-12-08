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
- [ ] **Step 2: Review File Paths**
  - Inspect the status-prefixed staged file list from Step 1 and flag suspicious files for non-deletion entries (ignore staged deletions `D`):
    - Environment and credential files: `.env`, `.env.*`, `*.pem`, `*.key`, `id_rsa*`
    - Logs and OS artifacts: `*.log`, `.DS_Store`
    - Dependencies and build outputs: `node_modules/`, `dist/`
    - IDE settings: `.idea/`, `.vscode/`
    - Temporary files and large binaries
  - If found, ask the user to verify. If they choose to unstage, run `git restore --staged <file>` and restart from Step 1.
- [ ] **Step 3: Review Content Security**
  - Run `git diff --cached --stat` to check scope, then review the full diff excluding lock files and generated artifacts via pathspecs (e.g., `git diff --cached -- . ':!*.lock' ':!package-lock.json' ':!pnpm-lock.yaml' ':!go.sum'`).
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
