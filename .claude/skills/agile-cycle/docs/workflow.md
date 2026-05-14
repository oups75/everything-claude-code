# Workflow

Step-by-step execution of `/agile-cycle`. Each phase is a contract:
defined inputs, defined outputs, no hidden state.

## Inputs

- A bounded task string (from `argument-hint`).
- The current working tree.
- The default configuration in `SKILL.md`.

## Phase 0 — validate task is bounded

Before any phase, check the task against:

- **Concrete acceptance signal.** "Add tooltip to ButtonX" passes;
  "improve performance" does not.
- **Known surface.** A specific file, component, or module — not
  "the codebase."
- **Single iteration in principle.** Multi-step tasks must be split.
- **No forbidden categories.** See `stop-conditions.md`.

Ambiguous task (multiple valid interpretations) → emit
`NEEDS USER INPUT` with the specific question. If `AskUserQuestion`
is unavailable, produce a clarification report instead of guessing.

## Phase 1 — Implement (`/agile-impl`)

**Input:** bounded task, current working tree.
**Action:** dispatch via the Skill tool to `/agile-impl`.
**Output:** list of files changed, one-paragraph rationale, deliberate
omissions.

The implementer does not invoke any reviewer.

## Phase 2 — Review (`/agile-review`)

**Input:** the diff from Phase 1.
**Action:** dispatch via the Skill tool to `/agile-review`. It routes
internally (see `qt-reviewer-routing.md`) and may delegate via the
Skill tool to `/qt-qml-review` and/or `/qt-cpp-review`.
**Output:** per-dimension scores plus issue list, confidence ≥ 80.

## Phase 3 — QA (`/agile-qa`)

**Input:** the diff from Phase 1.
**Action:** dispatch via the Skill tool to `/agile-qa`. Walks the
verification ladder (build → tests → lint → manual).
**Output:** `(command, status, salient output)` rows plus pass/fail
and remaining risks.

## Phase 4 — Judge (`/agile-judge`)

**Input:** outputs from Phases 1–3.
**Action:** dispatch via the Skill tool to `/agile-judge`. Scores
the eleven dimensions in `scoring-rubric.md` and applies the
decision table.
**Output:** scorecard, threshold violations, and one decision:
`DONE` / retry `/agile-impl` / escalate.

## Phase 5 — Loop or emit

- If judge says retry **and** retry budget allows
  (`retries_per_category ≤ max_retry_per_failure_category` and
  `iteration < max_iterations`) → loop to Phase 1 with focused
  feedback.
- Else → emit `## Agile Cycle Result`.

## Iteration state

Tracked between iterations:

- `iteration` (1..`max_iterations`).
- `last_failure_category` (e.g., `tests`, `ownership`, `simplicity`).
- `retries_per_category` (capped by `max_retry_per_failure_category`).

If a retry would exceed either cap, the cycle stops.

## AskUserQuestion fallback

When the harness is non-interactive:

- Continue only when no hard stop has triggered **and** intent is
  unambiguous.
- Surface all assumptions under `### Assumptions` in the final
  block.
- Never bypass a hard stop.
- If intent is ambiguous, emit `NEEDS USER INPUT` with the question.

## Non-goals

- The cycle does not invoke `/spec`, `/plan`, or `/release`.
- The cycle does not rewrite the task. If the task is wrong, return
  to the human.
- The cycle does not redesign architecture mid-loop.
