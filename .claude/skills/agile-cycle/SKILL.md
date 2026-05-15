---
name: agile-cycle
description: >-
  Run a bounded Agile engineering loop (implement → review → QA →
  judge → decide) on an already-specified task. Use after /spec and
  /plan, before /release. Never redesigns architecture, expands
  scope, or runs forever. Enforces a 2-iteration ceiling,
  per-dimension score floors, and 14 explicit hard stop conditions.
  Routes review via /qt-qml-review and /qt-cpp-review based on the
  files changed.
license: LicenseRef-Qt-Commercial OR BSD-3-Clause
compatibility: Designed for Claude Code, GitHub Copilot, and similar agents.
disable-model-invocation: false
metadata:
  author: agile-workflow
  version: "1.0"
  category: workflow
argument-hint: "<bounded task>"
---

# Agile Cycle

A bounded, deterministic engineering loop for Qt projects. The cycle
executes a single change through implementation, review, and QA;
the judge scores the result and decides DONE / retry / escalate.

The cycle is **autonomous within its bounds**. It is not a planner,
a designer, or a release tool. Specification and architecture
belong to `/spec` and `/plan`. Shipping belongs to `/release`.

## When to use

- A task has already been specified by `/spec` and/or `/plan`.
- The change is small, bounded, and has a clear acceptance signal.
- A Qt or QML change needs review against project conventions.

## When NOT to use

- Spec writing, requirements elicitation, brainstorming.
- Architecture design or framework choice.
- Releases, deployments, or version bumps.
- Cross-cutting refactors with no concrete success signal.
- Production database migrations, secrets handling, or security
  changes that have not been explicitly authorized.

## Workflow

1. **Phase 0 — validate task is bounded.** If not, emit
   `STOPPED BY HARD CONDITION`.
2. **Phase 1 — `/agile-impl`.** Smallest working change.
3. **Phase 2 — `/agile-review`.** Routes to Qt and/or QML reviewers.
4. **Phase 3 — `/agile-qa`.** Verify actual behavior.
5. **Phase 4 — `/agile-judge` (score).** Score every applicable
   dimension. Produce an interim verdict.
6. **Phase 5 — `/codex-critical-review` (mandatory once).** Runs
   only if **all** of: (a) the cycle has not yet run Codex this
   cycle, (b) Phase 2 review found no critical issue,
   (c) Phase 3 QA passed. Otherwise skipped. See "Codex critical
   review (mandatory once)" below.
7. **Phase 6 — `/agile-judge` (decide).** Combine the scorecard
   with the Codex verdict (if any) to emit a final decision.
8. **Phase 7 — loop or emit.** If retry and budget allow, loop to
   Phase 1 with focused feedback. Otherwise emit the final
   `## Agile Cycle Result`.

Full mechanics: `docs/workflow.md`.

## Default configuration

| Key | Value |
|---|---|
| `max_iterations` | 2 |
| `max_retry_per_failure_category` | 1 |
| `minimum_passing_score` | 7 |
| `minimum_simplicity_score` | 7 |
| `minimum_qt_ownership_score` | 8 |
| `minimum_qml_declarative_score` | 7 |
| `minimum_qt_documentation_score` | 7 |

These are floors. A score below any threshold blocks `DONE`. An
overall mean below 7 triggers one improvement iteration.

## Global rules

- KISS first. Smallest useful change. Minimal diff.
- No feature expansion. No architecture redesign. No unrelated
  refactors. No new frameworks unless explicitly required.
- Use project conventions first. Use Qt facilities instead of
  reinventing them (signals/slots, parent/child ownership, QML
  bindings, Qt containers, qdoc).

## Hard stop conditions

Full list and triggers in `docs/stop-conditions.md`. Any trigger
aborts the cycle and emits `STOPPED BY HARD CONDITION`:

1. max_iterations reached
2. unclear task
3. task not bounded
4. architecture redesign required
5. destructive operation required
6. credentials / secrets needed
7. external paid service required
8. production deployment requested
9. database migration without rollback plan
10. security-sensitive change without explicit approval
11. large refactor not explicitly requested
12. requested task exceeds bounded scope
13. Qt public API change without documentation plan
14. mixed QML/C++ reviewer conflict unresolved

## Decision rules

| Signal | Action |
|---|---|
| Tests fail | retry `/agile-impl` |
| Critical review issue | retry `/agile-impl` |
| Simplicity < 7 | retry `/agile-impl` with simplification focus |
| QObject ownership < 8 | retry `/agile-impl` |
| QML declarative quality < 7 | retry `/agile-impl` |
| Documentation < 7 for changed public APIs | retry `/agile-impl` |
| Overall mean < 7 | one improvement iteration |
| Codex verdict `NEEDS FIX` | retry `/agile-impl` with Codex findings (no Codex re-run on the retry) |
| Codex verdict `NEEDS HUMAN REVIEW` | emit `NEEDS MANUAL REVIEW`; summarize Agile + QA + Codex findings |
| Codex `UNAVAILABLE` | continue normally; do **not** penalize total score |
| `max_iterations` reached | `MAX ITERATIONS REACHED` |
| Reviewer conflict on mixed change | `STOPPED BY HARD CONDITION` |

## Codex critical review (mandatory once)

Codex CLI runs as an independent adversarial reviewer **once per
cycle**, on the first iteration that passes `/agile-review` and
`/agile-qa`. It does **not** re-run on retry iterations (KISS:
one high-quality adversarial review beats recursive review loops,
which cause token waste, duplicated findings, review fatigue, and
diminishing returns).

| Trigger condition | Action |
|---|---|
| First iteration where review + QA pass, Codex not yet run this cycle | invoke `/codex-critical-review` on the current diff |
| Review or QA failed (interim verdict = retry) | skip Codex; retry impl |
| Codex already ran this cycle (prior iteration) | skip Codex; use existing verdict if cached, else proceed without |
| User explicitly says "re-run Codex" on a later iteration | run again (escape hatch) |

Codex is **read-only** (`codex review` defaults to
`--sandbox read-only`). It does not modify files, commit, or
expand scope. If `codex` is not on `PATH`, auth fails, or the run
times out, treat as `UNAVAILABLE` and continue — do not block the
cycle on a tooling problem.

Codex's role is **external adversarial validation**, not
implementation orchestration, not workflow control, not recursive
autonomous review.

Retry budget: each failure category may trigger at most
`max_retry_per_failure_category` retries. Cumulative retries cannot
exceed `max_iterations`.

## AskUserQuestion fallback

When `AskUserQuestion` is unavailable (non-interactive harness):

- Continue in non-interactive mode **only when safe** — no hard
  stop triggered, no ambiguity about user intent.
- State assumptions explicitly under `### Assumptions` in the
  result block.
- **Never** bypass a hard stop because the fallback is in effect.
- If intent is unclear, produce a clarification report:
  `Decision: NEEDS USER INPUT` with the specific questions in
  `### Remaining risks`.

Details: `docs/stop-conditions.md`.

## Reviewer routing

Decided by the files changed. Full table in
`docs/qt-reviewer-routing.md`.

| Changed files | Reviewer template | Underlying skill |
|---|---|---|
| `*.qml`, `qmldir`, QML modules | QML Reviewer | `/qt-qml-review` |
| `*.cpp`, `*.h`, `*.hpp`, `*.ui`, Qt CMake targets | Qt C++ Reviewer | `/qt-cpp-review` |
| Mixed QML + C++ | both, in parallel | both |
| Public API changed | + Documentation Reviewer (template only) | inline |

## Output format

Always emit this block at the end of the cycle:

```
## Agile Cycle Result

### Task
<one-line summary of the bounded task>

### Iterations executed
<count, 1..max_iterations>

### Files changed
<list of paths>

### Reviewers used
<QML Reviewer | Qt C++ Reviewer | Documentation Reviewer | QA Agent | Workflow Judge>

### Scores
<eleven dimensions with 0–10 values; flag any below threshold>

### Tests
<command → result, one per line>

### Remaining risks
<real unresolved risks only; "none" if clean>

### Assumptions
<populated only when AskUserQuestion fallback is in effect>

### Decision
DONE | NEEDS USER INPUT | MAX ITERATIONS REACHED | STOPPED BY HARD CONDITION | NEEDS MANUAL REVIEW
```

## Companion documents

- `docs/workflow.md` — phase-by-phase execution and contracts.
- `docs/scoring-rubric.md` — eleven dimensions, anchored 0–10 scale, thresholds.
- `docs/stop-conditions.md` — every hard stop, ambiguity handling, fallback.
- `docs/qt-reviewer-routing.md` — routing table and reviewer scopes.
- `docs/agent-templates.md` — six prompt templates (Doc Reviewer + the five workflow agents excluding Judge).
- `docs/example-cycle.md` — one worked end-to-end example.
