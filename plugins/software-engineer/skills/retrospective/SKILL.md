---
name: retrospective
description: Use this skill when the user asks to conduct a retrospective or review the conversation for corrections, repeated clarifications, or unspoken preferences to capture reusable conventions for future sessions and maintain or initialize AGENTS.md. Do not use for standalone or user-specified edits to AGENTS.md, codebase or git-history audits, team sprint retrospectives, or incident post-mortems.
---

# Retrospective

## Workflow

Progress:

- [ ] **Step 1: Gather Conversation Context**
  - Read `AGENTS.md` at project root if it exists (do not offer to initialize it yet).
  - Review the conversation for alignment gaps, repeated clarifications, user corrections, plan shifts, and unspoken expectations. Focus on the discussion.
- [ ] **Step 2: Analyze & Draft Rules**
  - Extract only recurring friction, alignment gaps, or unspoken rules/preferences that would otherwise need re-explaining in future sessions—never one-off mistakes or generic knowledge the agent already knows.
  - Compare candidates against existing `AGENTS.md` entries to add, merge, update, or remove duplicate, conflicting, or stale rules.
  - Draft rules as direct, concise, imperative directives without filler or meta-commentary.
  - Flag candidates that appear to be personal or cross-project habits (not clearly repo-specific).
- [ ] **Step 3: Review Proposals**
  - If no updates are needed, report a concise clean-run summary and finish.
  - Otherwise, present proposals using the Proposal Template below (offering to initialize `AGENTS.md` if missing) and request per-item feedback (`[Adopt]`, `[Refine]`, or `[Ignore]`).
- [ ] **Step 4: Update AGENTS.md**
  - Apply directly on explicit `[Adopt]` when the previewed diff is unchanged (creating `AGENTS.md` if initializing).
  - On `[Refine]`, or if combined edits differ from the preview, show the updated diff and wait for explicit confirmation.
  - NEVER create or update `AGENTS.md` without an explicitly confirmed preview.

## Proposal Template

````markdown
### <N>. [<Alignment Gap | Unspoken Rule | Workflow Friction | Rule Maintenance>] <Short Title>

- **Action**: `Add` | `Update` | `Merge` | `Remove`
- **Scope**: `Project` | `Personal / Cross-project`
- **Observation**: <Brief evidence from the conversation>
- **Diff**:

  ```diff
  <exact AGENTS.md diff, or proposed initial content if missing>
  ```
````
