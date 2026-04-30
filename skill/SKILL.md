---
name: phantom
description: Multi-family code review skill that routes every meaningful change through three different model lineages before merge. Use this skill whenever the user invokes /phantom, asks for a parallel review, requests cross-model verification, or describes work that needs to go through a consensus gate before merging. Also trigger when the user mentions silent failures, blind spots, echo chambers between same-family models, or wants to run a plan, implementation, or bugfix past Codex, Gemini, and OpenCode reviewers in parallel. Always use this skill when the user references Phantom or describes a workflow with multiple model families reviewing the same code with a consensus requirement.
---

# Phantom

Phantom routes every meaningful change through three different model families before it merges. Claude Code is the orchestrator. The reviewers come from distinct lineages so they do not share blind spots.

## When to use this skill

Activate Phantom whenever the user invokes `/phantom` directly, or whenever the work matches one of the four task shapes Phantom is built for:

1. Planning a new piece of work
2. Implementing an agreed plan
3. Resolving a serious bug
4. Cleaning up a smaller issue

If the user describes the work but does not explicitly say which shape it is, infer the shape from the description and confirm before dispatching. If the user is asking a quick question or doing exploratory work that does not produce a merge-ready artifact, do not invoke Phantom. The skill is built for changes that are heading toward a commit.

## The core loop

Phantom runs the following loop for every invocation:

1. Identify the task shape and confirm with the user if uncertain
2. Build a context pack tailored to the shape
3. Dispatch the context pack in parallel to the three reviewers
4. Wait for all three verdicts
5. Check for consensus
6. If reviewers disagree, revise and dispatch again (up to `max_revision_rounds` times)
7. Once reviewers converge, run the four-point pre-merge checklist
8. Hand the result back to the user with merge / fix / override options

## Reviewer pool

The reviewers are loaded from `config.json` at the root of this skill. The default configuration is:

| Family | CLI | Default model | Subscription |
|--------|-----|---------------|--------------|
| OpenAI | `codex` | GPT-5.4 (or whatever Codex CLI exposes) | ChatGPT Plus |
| Google | `gemini` | Gemini 3.1 Pro | Google AI Pro |
| Open-weight | `opencode` | Kimi K2.6 (DeepSeek V4 Pro alternate) | OpenCode Go |

The lineage assignment is what matters. Do not run three reviewers from the same family even if the model names look different. Three Codex sessions reviewing the same code is an echo chamber, not a phantom.

## Building the context pack

The context pack is what each reviewer reads. It must be self-contained — the reviewers do not share Claude Code's working memory. The pack contains:

1. The task shape (plan / implement / major bug / minor bug)
2. The user's original request, verbatim
3. The relevant files and the specific changes Claude Code is proposing
4. A short summary of why these changes are being proposed
5. The project's coding conventions, if a CONVENTIONS.md or similar exists
6. The exact verdict format the reviewer must return

The verdict format is fixed. Every reviewer returns a JSON object with these fields:

```json
{
  "verdict": "approve" | "revise" | "reject",
  "blocking_issues": ["array of issues that must be fixed"],
  "non_blocking_notes": ["array of suggestions that are not gating"],
  "confidence": "low" | "medium" | "high"
}
```

Use `prompts/reviewer.md` as the framing prompt sent to each reviewer alongside the context pack. Use `prompts/orchestrator.md` for the framing Claude Code should follow when assembling the pack and interpreting the verdicts.

## Dispatching reviewers

Reviewers run in parallel, not sequentially. Use the wrapper script at `scripts/dispatch.sh` which handles parallel execution, timeouts, and JSON parsing. The script takes the context pack as stdin and writes each reviewer's verdict to a separate file under `run-history/<run-id>/`.

If a reviewer times out or returns malformed JSON, mark its verdict as `unavailable` and proceed only if the remaining reviewers represent at least two distinct families. If two reviewers from the same family are the only ones that responded, do not call consensus. Wait or retry.

## Consensus rules

Consensus is reached when all three reviewers return `approve` and none of them list `blocking_issues`. The default `consensus_required` is 3. Setting it to 2 makes the loop faster but weakens the catch rate. Never set it below 2.

If consensus is not reached:

1. Aggregate every blocking issue across all reviewers into a single deduplicated list
2. Present the list to the user briefly
3. Revise the work to address the issues
4. Rebuild the context pack and dispatch again
5. Stop after `max_revision_rounds` (default 3) and hand the disagreement back to the user

Do not dilute the consensus rule by treating `revise` as `approve with notes`. A reviewer that returns `revise` is gating the merge.

## Pre-merge checklist

Once consensus is reached, run the four-point checklist before declaring the work mergeable:

1. **Coding principles**: Does the change respect existing patterns in the project? Open `CONVENTIONS.md` or scan a few neighboring files to verify.
2. **Architecture drift**: Does the change stay inside the current architecture, or does it quietly introduce a new pattern that does not belong here?
3. **Tests**: Do the tests genuinely verify the new behavior, or do they just pass?
4. **Reviewer convergence**: Did all three reviewers actually agree, or did one give a weak `approve` while flagging concerns in the notes?

The checklist is not a rubber stamp. Fail any of the four and the work goes back to the user as `needs-revision` even if the three reviewers approved.

## Handing back to the user

After the checklist runs, present three options:

- `merge` — proceed with the change
- `fix first` — revise and run another consensus round
- `override` — proceed despite a failed checklist or weak consensus, with a written reason logged to `run-history/<run-id>/override.md`

Always log the override reason. The point of Phantom is not to make merge decisions for the user. It is to make sure the user is making the merge decision with full information.

## Run history

Every Phantom invocation writes a complete record to `run-history/<run-id>/` containing:

- The original user request
- The context pack
- Each reviewer's raw response
- The consensus determination
- The checklist results
- The user's final decision and any override reason

Run history is gitignored by default. It is a local audit trail, not a shared artifact. Users who want to share runs can do so manually.

## Anti-patterns to avoid

Do not summarize reviewer verdicts before the consensus check. Read the raw JSON. Summarization smooths over disagreement that the consensus rule is supposed to catch.

Do not run the same reviewer twice in a single round to break a tie. That is the same family voting twice. If two reviewers disagree and the third is unavailable, stop and tell the user.

Do not let the orchestrator argue with a reviewer's verdict. If a reviewer flags an issue Claude Code disagrees with, the disagreement goes back to the user as part of the override flow. The orchestrator does not get to override the reviewers silently.

Do not load this skill for casual questions or exploratory work. Phantom has overhead. Use it for changes that are heading toward a merge.

## Configuration reference

See `config.json` at the root of this skill for the full set of tunable parameters. The most important ones:

- `reviewers` — array of reviewer definitions (family, command, model)
- `consensus_required` — minimum reviewers that must approve (default 3)
- `max_revision_rounds` — cap on revise-and-retry loops (default 3)
- `reviewer_timeout_seconds` — per-reviewer timeout (default 120)
- `log_run_history` — whether to write to `run-history/` (default true)

## Related files

- `prompts/orchestrator.md` — Claude Code's framing for orchestrating the loop
- `prompts/reviewer.md` — Framing sent to each reviewer alongside the context pack
- `prompts/checklist.md` — The four-point pre-merge checklist as a prompt template
- `scripts/dispatch.sh` — Parallel reviewer dispatch with timeout and JSON validation
- `scripts/verify.sh` — Smoke test for installation
- `scripts/launch-tmux.sh` — Optional tmux launcher for live monitoring
- `config.json` — Reviewer pool and loop parameters
