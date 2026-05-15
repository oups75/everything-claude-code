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

## Phase 4 — Judge: score (`/agile-judge`)

**Input:** outputs from Phases 1–3.
**Action:** dispatch via the Skill tool to `/agile-judge` for the
**score** step. Compute every applicable dimension from
`scoring-rubric.md`. Produce an interim verdict (DONE-candidate /
RETRY / ESCALATE based on dimensional thresholds + QA pass/fail).
**Output:** scorecard, threshold violations, interim verdict.

## Phase 5 — Codex critical review (mandatory once)

**Triggers (all must hold):**

- The cycle has not yet run Codex this cycle
  (`codex_ran_this_cycle == false`).
- Phase 4 interim verdict is **DONE-candidate** (review passed,
  QA passed, no threshold violations).

**Skip when any holds:**

- Phase 4 interim verdict is RETRY or ESCALATE (the change isn't
  stable enough for adversarial review — fix it first).
- Codex already ran this cycle (`codex_ran_this_cycle == true`),
  unless the user explicitly asks "re-run Codex".

**Action:** dispatch via the Skill tool to `/codex-critical-review`
on the current diff. Codex defaults to `--sandbox read-only`;
never override. Set `codex_ran_this_cycle = true`.

**Output:** Codex verdict (`PASS` / `NEEDS FIX` /
`NEEDS HUMAN REVIEW` / `UNAVAILABLE`) plus a
`codex_external_review_confidence` score (0–10, or n/a).

**Rationale for once-per-cycle:** running Codex on every retry
iteration causes token waste, duplicated findings, review fatigue,
context pollution, and diminishing returns. The first stable
iteration provides maximum review signal; one high-quality
adversarial review is preferred over recursive review loops.

## Phase 6 — Judge: decide (`/agile-judge`)

**Input:** scorecard from Phase 4, Codex verdict from Phase 5 (if
any).
**Action:** dispatch via the Skill tool to `/agile-judge` for the
**decide** step. Combine scorecard + Codex verdict per the
decision table:

- Codex `PASS` → keep interim verdict.
- Codex `NEEDS FIX` → override DONE-candidate with RETRY; merge
  Codex findings into retry feedback.
- Codex `NEEDS HUMAN REVIEW` → ESCALATE with reason
  `NEEDS MANUAL REVIEW`; summarize Agile + QA + Codex findings.
- Codex `UNAVAILABLE` or skipped → keep interim verdict; do not
  penalize the total score.

**Output:** final decision: `DONE` / retry `/agile-impl` / escalate.

## Phase 7 — Loop or emit

- If judge says retry **and** retry budget allows
  (`retries_per_category ≤ max_retry_per_failure_category` and
  `iteration < max_iterations`) → loop to Phase 1 with focused
  feedback. Codex does **not** re-run.
- Else → emit `## Agile Cycle Result`.

## Iteration state

Tracked between iterations:

- `iteration` (1..`max_iterations`).
- `last_failure_category` (e.g., `tests`, `ownership`, `simplicity`,
  `codex-needs-fix`).
- `retries_per_category` (capped by `max_retry_per_failure_category`).
- `codex_ran_this_cycle` (bool — Codex runs at most once per cycle).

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
