# Phantom

A Claude Code skill that runs every meaningful change past three foreign reviewers before it merges. The reviewers come from different model families. The reviewers do not share Claude Code's working memory. The reviewers exist to catch what your primary model would otherwise ship without noticing.

## The problem this solves

A single model working alone will hand you code that compiles, runs the tests, and looks correct, while quietly carrying a flaw that surfaces two weeks later. Adding more sessions of the same model does not fix this. Models inside the same family share the same training assumptions and miss the same things.

The fix is structural. Put the same code in front of three different model lineages, require all three to agree before the gate opens, and run a final checklist before anything actually merges.

## Why "Phantom"

The reviewers run silently. They watch every change, write nothing themselves, and only surface when they see something wrong. The name is for what they are: unseen reviewers catching the failures that ship silently when one model works alone.

## How it works

When you invoke the skill, it identifies the shape of work you are doing and builds a context pack tailored to it. The skill recognizes four shapes:

1. Planning a new piece of work
2. Implementing an agreed plan
3. Resolving a serious bug
4. Cleaning up a smaller issue

The context pack is dispatched in parallel to three reviewers. The reviewers are drawn from three distinct model families so the perspectives are genuinely independent. The default configuration uses Codex routed through ChatGPT, Gemini routed through Google AI, and OpenCode routed to Kimi K2.6 or DeepSeek V4 Pro. You can swap any of these for a model in the same lineage role.

Each reviewer reads the same code with no shared context and writes its own verdict. The work only moves forward when all three verdicts converge. If a reviewer flags something the others missed, the skill rewrites the work and dispatches the new version for another round.

Before anything merges, a four-point checklist runs against the result:

1. Does the change respect the project's existing patterns and principles
2. Does it stay inside the current architecture or quietly drift away from it
3. Do the tests genuinely verify the behavior, or do they just pass
4. Did the reviewers actually converge, or did one give a soft pass

You then choose to merge, send it back for another revision, or override the result with a written reason logged to the run history.

## Why three families instead of three sessions

Stacking three sessions of the same model is faster and easier to set up. It also produces an echo chamber. The three sessions agree because they are working from the same priors. The bugs they all miss are the bugs none of them will catch in review either.

A model from a foreign family reads the same code with different assumptions, different training cutoffs, and different blind spots. It catches a meaningful percentage of the issues your primary model would have shipped. The cost is one extra round trip. The payoff is the silent failures that never reach production.

## What this is not

This is not a replacement for human review on anything that touches money, security, or user data. It is a way to raise the floor on the work that goes into review, not a way to remove humans from the loop.

It is also not a magic cost reducer on its own. The savings come from running the heavy review traffic on subscription plans you already pay for instead of on metered API billing. If you do not already have those subscriptions, the math changes.

## Cost

Zero on top of the subscriptions you already have. The full configuration assumes:

- A Claude Code subscription (Pro or Max)
- A ChatGPT Plus account for Codex CLI
- A Google AI Pro plan for Gemini
- An OpenCode Go account for routing to Kimi and DeepSeek

If you are running this volume through APIs instead, you are looking at $2,500 to $3,000 a month for a single developer working full time. The subscription stack covers the same workload for a few hundred.

## Installation

See [INSTALL.md](./INSTALL.md) for the full setup, including how to install the skill into Claude Code, how to configure the reviewer pool, and how to verify everything is wired up correctly.

## Usage

Once installed, invoke the skill from inside Claude Code with a description of what you want to do. The skill will identify the task shape, build the context pack, and run the review loop. Examples:

- `/phantom plan a refactor of the auth middleware`
- `/phantom implement the cache invalidation we discussed`
- `/phantom debug why the worker queue is dropping messages`
- `/phantom clean up the unused imports in the API layer`

You can also let the skill infer the shape from your description if you do not want to specify it explicitly.

## Caveats worth knowing before you copy this wholesale

Subscription plans carry rate limits and weekly caps. The cost math holds until you hit them. Heavy use during the same week can push you against ceilings on one or more of the plans.

Running multiple CLI sessions tied to separate accounts sits in a gray zone of most provider terms of service. Read the terms for each plan and decide for yourself whether the setup fits within them.

The orchestration overhead is real. None of this runs itself. You will spend time tuning the prompts, debugging stalled reviewer sessions, and deciding when a flagged issue is genuine versus a model being pedantic.

## License

MIT. See [LICENSE](./LICENSE).
