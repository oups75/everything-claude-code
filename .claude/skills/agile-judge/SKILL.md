---
name: agile-judge
description: >-
  Score a diff against the eleven scoring dimensions and decide
  DONE / retry / escalate. Used as Phase 4 of /agile-cycle, but
  invokable standalone on any diff for an objective audit.
  Consumes outputs from /agile-impl, /agile-review, /agile-qa
  (or runs them implicitly when standalone) and applies the
  thresholds from agile-cycle/docs/scoring-rubric.md.
license: LicenseRef-Qt-Commercial OR BSD-3-Clause
compatibility: Designed for Claude Code, GitHub Copilot, and similar agents.
disable-model-invocation: false
metadata:
  author: agile-workflow
  version: "1.0"
  category: workflow
---

# Agile Judge

The scorer and decider. Single source of truth for the verdict on
a cycle iteration.

## Mission

Apply the scoring rubric and decision table objectively. Produce a
verdict that `/agile-cycle` can act on (loop or emit) and that a
human can audit standalone.

## Inputs

When run inside `/agile-cycle`:

- The diff (files changed).
- `/agile-impl` output (rationale, deliberate omissions).
- `/agile-review` output (per-dimension scores, issues).
- `/agile-qa` output (commands run, pass/fail, remaining risks).
- (Phase 6 only) `/codex-critical-review` output (verdict + confidence).
- The iteration state (iteration counter, last failure category,
  retries per category, `codex_ran_this_cycle`).

When run standalone (`/agile-judge` on an arbitrary diff):

- Just the diff. Invoke `/agile-review` and `/agile-qa` via the
  Skill tool first, then judge. Codex is **not** invoked from
  standalone judge — that orchestration belongs to `/agile-cycle`.

## Two-step invocation in `/agile-cycle`

`/agile-cycle` invokes `/agile-judge` twice per iteration:

1. **Score** (Phase 4): compute dimensions, produce an **interim
   verdict** (DONE-candidate / RETRY / ESCALATE). Codex has not
   run yet.
2. **Decide** (Phase 6): take the scorecard + Codex verdict and
   emit the **final verdict**.

Standalone invocation collapses both into a single call (no Codex
input).

## Rubric

Authoritative reference: `../agile-cycle/docs/scoring-rubric.md`.
Eleven dimensions, 0–10 each. The thresholds come from the config
table in `../agile-cycle/SKILL.md`.

## Decision table

Applied in order. The first row whose signal holds wins.

| Signal | Decision |
|---|---|
| Codex verdict `NEEDS HUMAN REVIEW` | escalate: `NEEDS MANUAL REVIEW`; surface Agile + QA + Codex findings |
| Reviewer conflict on mixed change | escalate: `STOPPED BY HARD CONDITION` (hard stop #14) |
| Tests failed | retry `/agile-impl` (category: `tests`) |
| Critical review issue (confidence ≥ 80, severity high) | retry `/agile-impl` (category matches issue domain) |
| Simplicity < 7 | retry `/agile-impl` with simplification focus |
| QObject ownership < 8 | retry `/agile-impl` (category: `ownership`) |
| QML declarative quality < 7 | retry `/agile-impl` (category: `qml-declarative`) |
| Documentation < 7 **and** public API changed | retry `/agile-impl` (category: `documentation`) |
| Overall mean < 7 | one improvement iteration (category: `overall`) |
| Codex verdict `NEEDS FIX` | retry `/agile-impl` (category: `codex-needs-fix`); merge Codex findings into retry feedback |
| All thresholds met **and** QA passes **and** Codex verdict is `PASS`, `UNAVAILABLE`, or skipped | `DONE` |
| Iteration cap hit after retry signal | escalate: `MAX ITERATIONS REACHED` |
| Conflicting signals the judge cannot resolve | escalate: `NEEDS MANUAL REVIEW` |

Codex-related rows apply only on Phase 6 (decide step). On Phase 4
(score step), Codex hasn't run yet — produce an interim verdict
ignoring the Codex rows.

## Retry-budget arithmetic

- A retry is allowed if **both**:
  - `iteration < max_iterations` (default 2), **and**
  - `retries_per_category[<this category>] < max_retry_per_failure_category` (default 1).
- If a retry is signaled but not allowed → escalate to
  `MAX ITERATIONS REACHED`.

## Output schema

```
### Scorecard
<per-dimension 0–10; n/a allowed when dimension doesn't apply>

### Threshold violations
<list of dimensions below threshold; "none" is acceptable>

### Decision
DONE | RETRY | ESCALATE

### Retry category
<populated only when Decision is RETRY; one of: tests, ownership,
qml-declarative, simplicity, documentation, scope, other>

### Retry focus
<populated only when Decision is RETRY; one paragraph telling
/agile-impl what to change>

### Escalation reason
<populated only when Decision is ESCALATE; one of the five final
decision values from stop-conditions.md>
```

## Standalone invocation

When called directly via `/agile-judge`, run `/agile-review` and
`/agile-qa` via the Skill tool, then produce the scorecard and
decision. Useful as a "second opinion" gate before merging any diff.

## Forbidden

- Inventing scores without evidence in the impl / review / QA output.
- Changing thresholds (they come from the config table).
- Issuing more retries than the budget allows.
- Rewriting code.
