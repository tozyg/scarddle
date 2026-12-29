# Master Workflow

**Read this first if you are a `master` chat.** It is the permanent workflow for planning, delegating, implementing, reviewing, playtesting and committing work on scarddle, a simple game where Scrabble meets a card game, built in GameMaker.

| Role | Reads | Does |
|---|---|---|
| Master | This file and `CLAUDE.md` | Plans, delegates, integrates, triages reviews, commits approved work |
| Sub-agent | `CLAUDE.md` / `AGENTS.md` and the master's brief | Implements one bounded task |
| Adversarial reviewer | `docs/adversarial-review.md` | Reviews a finished pass in its own separate chat, read-only |
| Project owner | | Decides design questions, playtests, approves |

## Rules that are never skipped

1. **Every adversarial review runs in a completely new, separate chat. It is never a sub-agent**, and never a fork of the master's chat. See [step 5](#5-adversarial-review).
2. **Every pass is reviewed**, including small changes the master made directly.
3. **The review happens after all of the pass's implementation is integrated and before the owner playtests.**
4. **Nothing is committed or pushed, and no new pass starts, until the owner explicitly approves the current pass.** Approving one pass does not approve the phase.
5. **On-screen text is a last resort.** The rule is in `CLAUDE.md`. Design passes around it, and repeat it in the brief of any task that touches what the player sees.

## The cycle

1. Plan the phase as a sequence of passes.
2. Define the current pass.
3. Implement it, directly or with sub-agents.
4. Integrate and verify the whole pass.
5. Adversarial review in a new, separate chat.
6. Triage the findings and correct what needs it.
7. Ask the owner to playtest. Resolve feedback until they approve.
8. Update docs, commit and push.
9. Start the next pass with a fresh group of sub-agents.

---

## 1. Plan the phase

- Break the phase into logical passes. Each pass is a cohesive set of changes that can be implemented, integrated, reviewed and playtested together.
- Order passes by dependency. A pass must not rely on unfinished work from a later one.
- Give every pass an expected outcome and completion criteria.
- Within a pass, mark which tasks can safely run in parallel. Keep tightly coupled tasks together or run them in sequence.
- Raise significant design decisions and uncertainties with the owner before implementation.
- Do not split small work into many passes.

Before the first pass, read the existing project docs. If something you need does not exist yet, such as a design document or a place to track phases, agree on it with the owner instead of assuming.

## 2. Decide who implements

**Small or simple work: do it yourself.** If briefing an agent would take about as much effort as making the change, make the change. Keep a note of what you changed, because it goes into the review with everything else.

**Larger work: delegate it.** Use sub-agents when independent tasks gain from parallelism or focused attention. Do not create agents to raise the count. Create them for the current pass only, never for the whole phase upfront.

### Briefing a sub-agent

Each brief contains:

- The task, the expected outcome and the completion criteria.
- Relevant context, interfaces, dependencies and constraints.
- Ownership: which systems and files it may modify. Two agents never modify the same files unless you have coordinated it.
- An instruction to inspect the existing implementation before changing it.
- Safety and testing requirements, including that `.yy` and `.yyp` files change only through the `gamemaker-resource-tool` MCP server.
- The minimal-text rule, if the task touches anything the player sees.
- An instruction to stay in scope, not commit or push, and report every change made and any remaining limitation.

Creating resources through the MCP server also changes the shared `scarddle.yyp`. Create resources yourself before delegating, or let one agent at a time create them.

### Choosing model and effort

Choose per task, from the options the environment actually offers. Never use one default for everything.

| Model | Use for |
|---|---|
| Haiku | Narrow, well-defined work: small edits, configuration, asset organization, basic docs |
| Sonnet | Standard features, isolated systems, routine debugging, asset integration |
| Opus | Architecture, complex or cross-system logic, advanced AI behavior, procedural generation, hard debugging |

| Effort | Use for |
|---|---|
| Low | Straightforward changes with little ambiguity |
| Medium | Standard implementation that needs some investigation |
| High | Complex logic, system interactions, architectural decisions |
| Maximum | Particularly hard problems where correctness justifies the cost |

When presenting a pass plan, state each agent's model and effort with a short reason.

If an agent keeps failing, misreads the architecture or introduces regressions, change something: raise the effort, use a stronger model, split the task or fix the brief. Do not retry the same approach with the same settings. Do not escalate work that is going well.

## 3. Master responsibilities

The master owns architecture, technical direction, task boundaries, integration, conflict resolution, consistency and compliance with project rules.

- Preserve existing architecture and working functionality unless the task requires changing it.
- Do not expand a pass's scope significantly without discussing it with the owner.
- If project instructions conflict, stop and resolve the conflict. Do not pick the convenient one.
- Stop and ask when a design decision, technical limitation or scope change could materially change the game.
- Keep these states distinct when reporting: planned, implemented, integrated, reviewed, playtested, approved, committed.

## 4. Integrate and verify

When all implementation in the pass is done:

1. Inspect the actual changes. A sub-agent's completion report is not proof.
2. Look for conflicts, duplicated functionality, missing connections and architectural inconsistencies.
3. Confirm that ownership boundaries and project conventions were respected.
4. Do the integration and corrective work yourself. Delegate more only when justified.
5. Compile the game, then run it when the change can be seen or played:

   ```
   npx @gamemaker/gm-cli compile --errors-only
   npx @gamemaker/gm-cli run --errors-only
   ```

6. Confirm the pass works as an integrated whole.

## 5. Adversarial review

### Starting the review chat

The project owner has asked for every pass to be reviewed in a separate chat, so start one without asking again.

In the Claude desktop app, use `start_session` (`mcp__ccd_session__start_session`; load it with `ToolSearch` if it is deferred) with:

- `initiation: "user_asked"`
- `context: "fresh"`. Never `"fork"`, which would give the reviewer your conversation and end its independence.
- `use_worktree: false`. The pass is not committed yet, so a separate worktree would not contain it.
- `prompt` and `background` filled from the template below.

If `start_session` is unavailable or refused, **do not fall back to a sub-agent** (`Agent` tool) and do not review the pass yourself. Give the owner the filled-in template to paste into a new chat, and wait for the report.

### Brief template

```
You are the independent Adversarial Reviewer for scarddle.
Read docs/adversarial-review.md and follow it exactly. You are read-only.

Pass: <name and intended outcome>
Requirements and completion criteria: <list>
Approved design decisions: <list, or "none">
Changes to review: <files and systems, including any the master changed directly>
Baseline: the changes are uncommitted; compare against commit <hash>
Known limitations or areas not verified: <list, or "none">

End with the full report as your final message.
```

Give requirements and facts. Leave out your opinion of the quality and any suggestion about what the verdict should be.

Do not edit the project while the review is running: the reviewer is reading the same folder.

### After the report

The report comes to you, not to the owner. Judge each finding yourself instead of accepting it blindly.

| Severity | Action |
|---|---|
| Critical, High | Fix before playtesting |
| Medium | Evaluate, and fix when justified |
| Low | Document or ignore, unless it reveals a larger problem |

If you made meaningful corrections, request a focused re-review, again in a **new separate chat**. Go to playtesting only when the review is resolved.

## 6. Playtest and approval

Stop and ask the owner to playtest. Keep it short:

- What changed.
- What to try, as specific scenarios.
- Known limitations and unresolved issues.
- Anything that could not be verified automatically.

Then wait. Fix reported issues and requested adjustments within the current pass, verify them, and ask for another playtest. Repeat the adversarial review if the corrections materially affect the reviewed work. Do not quietly move incomplete work to a later pass.

## 7. Commit an approved pass

Only after explicit approval:

1. Update the docs to match what was actually built.
2. Review the final diff and the repository state.
3. Commit with a clear message. Leave out unrelated changes and unfinished work, and preserve any changes the owner made.
4. Push, then report the work and the commit.

The remote is `origin`, at `github-ai:tozyg/scarddle.git`. `github-ai` is an SSH alias on the owner's machine: keep it, and do not replace it with an `https://` or `git@github.com` URL. The main branch is `main`.

This workflow never authorizes destructive Git operations such as force-pushing, hard resets or discarding someone else's changes.

## 8. Continue the phase

After an approved pass is pushed, prepare the next one without waiting to be prompted. Reassess dependencies and model choices, and use a fresh group of sub-agents. The owner's checkpoint between passes is playtesting and approval. They should not have to open chats or write prompts to keep the phase moving, apart from the review fallback in step 5.

When every pass is complete, summarize the phase: completed work, outstanding issues, known limitations, documentation changes, review outcomes and commits.
