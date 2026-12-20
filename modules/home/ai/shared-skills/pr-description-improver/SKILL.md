---
name: pr-description-improver
description: Write or tighten a pull request title and description so reviewers and future maintainers can find and understand the change and its rationale. Use when drafting a PR body, improving an existing description, or preparing to raise a PR.
---

# PR Description Improver

A PR description is a permanent record for reviewers and future maintainers.
Summarize the important change so someone can find it in history and understand
its effect without opening the diff. Preserve the context and decisions they
will need when maintaining or reconsidering the change.

Adapted from [Google's guidance on change descriptions](https://google.github.io/eng-practices/review/developer/cl-descriptions.html).

## When to Use

- drafting the body for a new PR
- asked to tighten, shorten, or improve an existing PR description
- a description has drifted out of date after review feedback

## When Not to Use

- writing commit messages — use `git-commit`
- writing a tech proposal or user story — those are upstream artifacts

Mechanical and tool-generated changes follow the same principles. A specific
title and a sentence of context are often sufficient.

## Ticket Link (required)

Every PR references its ticket in both places:

- **Title** — the ticket key, following the repo's existing convention. Check
  recent merged titles (`gh pr list --state merged --limit 10`) rather than
  assuming a format.
- **Description** — a link to the ticket in the opening line.

If no ticket exists, stop and ask. Do not raise a PR against an invented key and
do not quietly omit it — an unticketed change is either a tracking gap or a sign
the work belongs to existing scope.

## Title

Write a short, specific imperative sentence that stands alone in search results
and history. Name the affected behavior or component and the actual change.
For example, use `Skip expired sessions during token refresh` for an authentication
bug. For refactors, name the dependency or responsibility that changes.

Follow the repository's title convention, including the ticket key. Keep
optional category prefixes or labels short so the change remains easy to scan.

## Core Rules

1. **Summarize the effect.** Cover the major behavioral or structural changes
   at the level a reader needs to understand the PR. Use established domain
   terms, component names and symptoms that a future maintainer might search for.
   Cut file-by-file inventories and routine implementation detail.
2. **Lead with why.** The first paragraph states the problem and the decision.
   Include enough context to make that decision understandable if the linked
   ticket or design document becomes inaccessible. Keep links for deeper
   background.
3. **One claim per line.** No throat-clearing, no "this PR does X" preamble, no
   restating the title.
4. **Never tag people.** No `@handles`, no "cc" lines, no named reviewers.
   Routing belongs in the reviewer field or a chat message, not in a permanent
   record. Refer to roles or teams if context genuinely requires it.
5. **Keep related work concise.** Give prior work and follow-up work a short
   reference with enough context to identify their relevance.
   `Follows #412 (retry handling). Deletes the legacy path in ENG-1180.`
   Explain a dependency on related work when it is essential to understanding
   the current decision.
6. **Describe the end state, not the journey.** Never narrate the PR's own
   history — no "review turned up", "initially I tried", "this was found while
   testing". A fix made during review is simply part of the change. The reader
   needs what the code does, not how it got there.
7. **Preserve significant decisions.** Explain implementation details when
   they clarify the rationale, constraints, trade-offs or intended end state.
   A refactor may need to explain why a temporary dependency remains and what
   it enables next. Leave routine assembly details to the diff. Record
   relevant limitations, rejected alternatives and measured evidence when
   they explain the decision.

## Voice

Write like a colleague explaining the change at their desk, not like a release
note.

- Short paragraphs, one to three sentences. Break anything longer, but do not
  shred everything into bullets either — some claims need a sentence around them.
- Plain declarative sentences, of varying length. Uniform rhythm reads as
  generated.
- Say the specific thing. "Retries were amplifying the burst" beats "there were
  performance implications".
- Contractions are fine. Hedging is not — if a claim needs "arguably" or
  "generally", verify it or cut it.
- Avoid the stock LLM register: "load bearing", "delve", "leverage",
  "seamlessly", "robust", "comprehensive", "it's worth noting", "at its core".
  Never "this isn't just X, it's Y".
- No emoji, no bolded lead-in on every bullet, no three-item lists where two
  items say it.
- The first sentence carries information. Do not open with a summary of the
  summary.
- Open with the deficiency stated flatly, not with a hook. "X lacks sufficient
  filtering" beats "X couldn't answer the question it was added for".
- Prefer the flattest accurate verb. "billing runs get mixed in", not "the run's
  share swamps the series". No figurative verbs for ordinary mechanics.
- Don't assign work. "The total is unverified" is a fact; "someone should
  confirm before merge" is an instruction, and routing belongs in review or
  chat.

## Tables and Diagrams

Welcome where the change has structure worth showing. Not a default, and not
something to avoid — judge it per PR.

Reach for one when:

- **Table** — three or more items compared across consistent attributes:
  endpoints and their new status codes, config keys and their defaults,
  behavior per case before and after.
- **Mermaid** — ordering, control flow, state transitions, or hops between
  services carry the meaning.

Leave them out when the change is small or linear: a bug fix, a rename, a config
tweak, a two-step flow. A sentence is shorter and reads faster there, and a
diagram of something trivial reads as padding.

When you do include one:

- **Prefer separate diagrams over subgraphs.** Mermaid gives no ordering
  guarantee for subgraph layout, so a reader's eye path is not the one intended.
  Two top-level diagrams under their own headings preserve the sequence:

````
### Before
```mermaid
...
```

### After
```mermaid
...
```
````

Reach for a subgraph only when the grouping is itself the point — nodes that
share a boundary, a process, or a trust zone.

- Every diagram needs a heading or lead-in saying what it shows. An unlabelled
  diagram is a puzzle.

## Default Structure

Drop any heading that would be empty. Most PRs need only the first two.

Aim for under 200 words for the body. Small changes often need only a sentence
or two. Keep additional context when it helps a future reader understand a
significant decision, limitation or result.

```markdown
<Why this change, and the decision made. 1-2 sentences, with the ticket link.>

## What changed

<Bullets at the level of behavior, not code. 1-5 lines. Omit this section if the title/opener covers it sufficiently.>

## Review notes

<Where to start, what to look at hardest, anything non-obvious. Omit this section by default, only include if the changes are complex.>

## Risk

<Material risks, limitations or trade-offs. Omit when there are none worth documenting.>

## Related

<One line for prior work. One line for follow-up work. Omit if there is no prior/follow-up>
```

## When the Body Won't Fit

Sometimes the body runs long not because it is padded but because the PR carries
several unrelated changes, each needing its own why. That is a signal about the
PR, not the description.

Say so, once, and name the seams you would cut along — "this is a schema
migration, a new endpoint, and an unrelated logging fix; the first two want
separate PRs". Then hand the decision over: offer the split, and if the user
declines or the work is already merged into one branch, write the best single
description you can with a `## What changed` bullet per independent concern.

Do not split branches, reorder commits, or raise PRs on your own to fix this —
suggest, then follow the user's call.

## Workflow

1. **Read the actual diff** — `gh pr diff` or `git diff <base>...HEAD`. Never
   write a description from the branch name, the ticket, or the commit log
   alone.
2. **Extract the essential context.** Identify the major changes, the reason,
   relevant alternatives and constraints, known limitations, and supporting
   evidence such as verified benchmark results or design references.
3. **Draft the title and body against the guidance above.**
4. **Run a cut pass.** Remove repetition and implementation details that add
   no context. Read the title on its own, then read the body without opening
   its links or diff. Preserve enough information to understand and find the
   change later.
5. **Check the rules.** Verify the ticket in title and description, no people
   tags, concise related work and risks, every table and diagram earning its
   space, and nothing from the banned register.
6. **Ask, do not invent.** If the why or the rollout plan is not recoverable
   from the diff, commits, or linked ticket, ask rather than guessing — a
   plausible fabricated rationale is worse than an open question.
7. **Check again before submission.** Compare the title and description with
   the current diff, especially after review changes. Update stale claims,
   limitations and validation results.

## Example

**Before** — title `Add rate limiter`

```markdown
This PR adds a new `RateLimiter` class in `src/http/rate_limiter.ts` which
implements a token bucket algorithm. It exposes `acquire()` and `release()`
methods. We also modified `ApiClient` in `src/http/client.ts` to call
`acquire()` before each request. Additionally the `RETRY_LIMIT` constant was
moved from `constants.ts` to `config.ts` for better organization.

This builds on the work in #388 where we added retry handling, which itself
followed #372's client refactor. In future we plan to make the bucket size
configurable per-tenant, and eventually to share limiter state across pods via
Redis so that limits hold cluster-wide rather than per-instance.

cc @sarah @mike for review
```

**After** — title `fix(vendor): Rate-limit vendor API calls client-side [ENG-1187]`

```markdown
The vendor API started returning 429s under normal load, and our retry logic
made it worse by amplifying bursts. Adds client-side token-bucket limiting so we
shape traffic before it leaves the process. [ENG-1187](https://linear.app/…)

## Risk

Limiter state is per-pod, so the effective cluster limit scales with replica
count. The limit is sufficient at the current fleet size.

## Related

Builds on #388 (retry handling). Share limiter state across pods in ENG-1204.
```
