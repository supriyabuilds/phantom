# Installing Phantom

This guide walks through getting Phantom running on a fresh machine. It assumes you already have Claude Code installed and a working terminal.

## Prerequisites

You need the following accounts and tools before you start:

- Claude Code (Pro or Max subscription recommended for the volume this skill produces)
- A ChatGPT Plus account with Codex CLI access
- A Google AI Pro plan with the Gemini CLI configured
- An OpenCode Go account with API credentials for Kimi K2.6 and DeepSeek V4 Pro
- tmux installed locally if you want to watch all reviewer sessions at once
- Node.js 18 or higher

You can swap any of the three reviewer models for an alternative in the same role, as long as the lineage stays distinct. The point is three different families, not these specific three.

## Step 1: Clone the repo

```bash
git clone https://github.com/YOUR_USERNAME/phantom.git
cd phantom
```

## Step 2: Install the skill into Claude Code

Copy the `skill/` directory into your Claude Code skills folder:

```bash
cp -r skill ~/.claude/skills/phantom
```

If your Claude Code uses a different skills path, adjust accordingly. You can find the right path by running `claude --help` and looking for the skills directory flag.

## Step 3: Authenticate the reviewer CLIs

Each reviewer needs to be authenticated against its respective subscription before Phantom can dispatch to it.

For Codex:

```bash
codex login
```

If you plan to run multiple Codex sessions in parallel against separate ChatGPT Plus accounts, configure each one in its own shell profile so the rate limit windows do not collide.

For Gemini:

```bash
gemini auth
```

Sign in with the Google account that holds the AI Pro plan.

For OpenCode:

```bash
opencode init
```

Paste your OpenCode Go API key when prompted. The CLI will let you select which model to route to. For Phantom the default is Kimi K2.6, with DeepSeek V4 Pro as the alternate.

## Step 4: Configure the reviewer pool

Open `skill/config.json` and confirm the reviewer assignments match what you authenticated in the previous step:

```json
{
  "reviewers": [
    { "family": "codex", "command": "codex", "model": "gpt-5.5-medium" },
    { "family": "gemini", "command": "gemini", "model": "gemini-3.1-pro" },
    { "family": "opencode", "command": "opencode", "model": "kimi-k2.6" }
  ],
  "consensus_required": 3,
  "max_revision_rounds": 3
}
```

The `consensus_required` field controls how many reviewers must agree before the gate opens. The default is all three. Setting it to two makes the loop faster but weakens the catch rate. Do not set it to one.

The `max_revision_rounds` field caps how many times the orchestrator will rewrite and resubmit when the reviewers disagree. After this limit, the work is handed back to you with the disagreement summarized.

## Step 5: Verify the install

Run the smoke test from the repo root:

```bash
./skill/scripts/verify.sh
```

This sends a trivial test prompt through each reviewer, confirms all three are reachable, and prints any authentication or rate limit errors. If anything fails, the script will tell you which reviewer to fix.

## Step 6: Try a real run

Open Claude Code in a project directory and invoke:

```
/phantom plan a small refactor of one file in this project
```

You should see the orchestrator identify the shape, build the context pack, and dispatch to all three reviewers. The full round trip usually takes thirty to ninety seconds depending on which models are under load.

## Optional: Run everything in tmux

If you want to watch all reviewer sessions live, the repo includes a tmux launcher:

```bash
./skill/scripts/launch-tmux.sh
```

This opens a six-pane layout with one pane per reviewer plus the orchestrator and a status panel. Useful for debugging the first few runs. Not necessary for daily use once you trust the loop.

## Troubleshooting

If a reviewer keeps timing out, check that its CLI is authenticated and that you have not hit the weekly quota on that subscription.

If the reviewers consistently disagree on simple tasks, the prompts are likely too vague. Open `skill/prompts/reviewer.md` and tighten the framing for what counts as a passable verdict.

If Claude Code is not picking up the skill after you copy it in, restart the Claude Code session. Skills are loaded at startup.
