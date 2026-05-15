# Scoring Rubric

The canonical scoring reference for `/agile-judge`. Eleven dimensions,
each scored 0–10. Below-threshold scores block `DONE` — no average
masks a failing dimension.

## Dimensions

### General (7)

| # | Dimension | What 8–10 looks like | What ≤ 6 looks like |
|---|---|---|---|
| 1 | correctness | Behavior matches spec on all paths; no broken invariants. | Wrong output on at least one realistic input; regression risk. |
| 2 | maintainability | Reader can change this without ripple. Clear names, tight scope. | Tangled, surprising, or requires reading unrelated files. |
| 3 | simplicity | Smallest change that works. No layers added. | Speculative abstraction, dead options, premature flexibility. |
| 4 | testability | Boundaries make it possible to test; tests exist for the change. | Untestable without restructuring; tests missing or trivial. |
| 5 | security | No new attack surface; secrets and inputs handled correctly. | Adds attack surface or relies on unsafe assumptions. |
| 6 | performance | No regressions on the hot path; allocations justified. | Adds visible latency or memory in a hot loop. |
| 7 | bounded scope discipline | Diff matches the task. Nothing extra. | Touches files unrelated to the task. |

### Qt-specific (4)

| # | Dimension | What 8–10 looks like | What ≤ 6 looks like |
|---|---|---|---|
| 8 | Qt idiom quality | Uses signals/slots, parent/child, Qt containers, QML bindings idiomatically. | Reinvents Qt-provided machinery or fights the framework. |
| 9 | QObject ownership safety | Every `QObject` has a clear owner; no leaks, no double-deletes; thread affinity correct. | Manual `delete`, unclear ownership, cross-thread access without `Qt::QueuedConnection`. |
| 10 | QML declarative quality | Declarative bindings, minimal imperative JS, model/view separation. | Large `Connections` / `onClicked` blocks doing business logic. |
| 11 | documentation quality | qdoc/JS-doc for changed public APIs; ownership/threading/invariants noted. | Public API changed without doc updates. |

### Optional (1)

| # | Dimension | What 8–10 looks like | What ≤ 6 looks like |
|---|---|---|---|
| 12 | codex_external_review_confidence | Codex CLI critical review ran, returned `PASS` (or `NEEDS FIX` with high-confidence findings), and is ≥ 8 confident in its verdict. | Codex returned low confidence, conflicting signals, or `NEEDS HUMAN REVIEW`. |

Dimension 12 is contributed by `/agile-cycle` Phase 5 — the
mandatory once-per-cycle Codex critical review (see "Codex
critical review (mandatory once)" in `agile-cycle/SKILL.md`).
Codex runs at most once per cycle, on the first iteration that
passes review and QA. On retry iterations, Dimension 12 keeps its
value from the Codex run; if Codex never ran (e.g., `UNAVAILABLE`,
or no iteration reached the trigger condition), mark `n/a` and do
**not** penalize the total score.

## Thresholds

Configured in `agile-cycle/SKILL.md`. Defaults:

| Dimension | Threshold |
|---|---|
| All eleven | ≥ 7 (default `minimum_passing_score`) |
| simplicity | ≥ 7 (default `minimum_simplicity_score`) |
| QObject ownership safety | ≥ 8 (default `minimum_qt_ownership_score`) |
| QML declarative quality | ≥ 7 (default `minimum_qml_declarative_score`) |
| documentation quality | ≥ 7 (default `minimum_qt_documentation_score`, only enforced when public APIs changed) |

## Aggregation

- Any dimension below its threshold → retry `/agile-impl`.
- Mean of all applicable dimensions < 7 → one improvement iteration
  (counts against `max_iterations` like any other retry).
- All thresholds met **and** QA passes → `DONE`.

## Decision summary

Reproduced from `SKILL.md` for the judge's convenience:

| Signal | Action |
|---|---|
| Tests fail | retry `/agile-impl` |
| Critical review issue | retry `/agile-impl` |
| Simplicity < 7 | retry with simplification focus |
| QObject ownership < 8 | retry `/agile-impl` |
| QML declarative quality < 7 | retry `/agile-impl` |
| Documentation < 7 for changed public APIs | retry `/agile-impl` |
| Overall mean < 7 | one improvement iteration |
| `max_iterations` reached | stop and summarize |
| Reviewer conflict | stop and surface both positions |
