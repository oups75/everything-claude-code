# Agile Qt Workflow Skill System — Design

**Date:** 2026-05-15
**Status:** Approved (design phase)
**Scope:** `.claude/skills/` additions only — no application code changes

## Context

This `.claude/` configuration already hosts a mature Claude Code skill
ecosystem with Qt-focused skills (`/qt-qml-review`, `/qt-cpp-review`,
`/qml-developer`, etc.). What's missing is a **bounded, disciplined
Agile engineering loop** that drives implementation → review → QA on
an already-specified task. Without one, every iteration is ad-hoc:
no enforced retry budget, no per-dimension score floors, no explicit
hard stops, no canonical place to read the rubric from.

The autonomous surface stays narrow on purpose. Specification,
planning, and release remain human-controlled (`/spec`, `/plan`,
`/release`). Only impl/review/QA/scoring/decision are autonomous,
and each is bounded by hard limits.

## Goals

- Provide `/agile-cycle <bounded task>` as a single command that
  runs IMPLEMENT → REVIEW → QA → SCORE → DECIDE.
- Provide `/agile-impl`, `/agile-review`, `/agile-qa`, `/agile-judge`
  as independently invokable phases.
- Enforce hard limits: 2 iterations max, per-dimension score floors,
  14 explicit hard stop conditions.
- Reuse existing Qt review skills (`/qt-qml-review`,
  `/qt-cpp-review`) rather than duplicating their logic.
- Match existing convention: YAML frontmatter, one SKILL.md per
  skill, slash command via the `name:` field, no separate
  `commands/` directory.

## Non-goals

- Creating `/spec`, `/plan`, or `/release`.
- Modifying existing Qt review skills.
- Modifying `CLAUDE.md`, `settings.json`, hooks, or application code.
- Building a fully autonomous agent loop with self-modifying scope.

## Architecture

### Skill structure (5 skills, 11 files)

```
.claude/skills/
├── agile-cycle/
│   ├── SKILL.md                   # orchestrator: scope validation, dispatch, hard stops, output block
│   └── docs/
│       ├── workflow.md            # phase contract, iteration state, why /spec/plan/release stay manual
│       ├── scoring-rubric.md      # canonical: 11 dimensions, thresholds (judge reads this)
│       ├── stop-conditions.md     # all 14 hard stops, ambiguity handling, AskUserQuestion fallback
│       ├── qt-reviewer-routing.md # file-ext routing, mixed change, Doc Reviewer trigger
│       ├── example-cycle.md       # one worked end-to-end example
│       └── agent-templates.md     # 6 templates (Workflow Judge moved into agile-judge/SKILL.md)
├── agile-impl/
│   └── SKILL.md
├── agile-review/
│   └── SKILL.md                   # internally applies QML / C++ / Doc Reviewer templates
├── agile-qa/
│   └── SKILL.md
└── agile-judge/
    └── SKILL.md                   # consumes impl+review+qa output, scores, decides
```

### Per-skill responsibility

| Skill | Mission | Output |
|---|---|---|
| `/agile-cycle` | Orchestrate one bounded cycle. Validate scope (Phase 0). Dispatch to phases. Apply hard stops. Loop on retry budget. Emit final block. | `## Agile Cycle Result` |
| `/agile-impl` | Smallest working change. No reviewer invocation. | Changed file list + brief rationale |
| `/agile-review` | Skeptical Qt senior review. Routes internally to QML / C++ / Doc Reviewer templates. Delegates to `/qt-qml-review` and `/qt-cpp-review`. | Per-dimension scores + issue list (confidence ≥ 80) |
| `/agile-qa` | Verify behavior — build, tests, lint, manual steps. | Per-command result + pass/fail + remaining risks |
| `/agile-judge` | Consume impl+review+qa outputs. Score 11 dimensions vs thresholds. Decide DONE / retry / escalate. Independently invokable on any diff. | Scorecard + decision + retry guidance |

### Invocation flow

```
/agile-cycle <bounded task>
  ├─ Phase 0  validate task bounded (hard-stop screen)        [inline]
  ├─ Phase 1  Skill → /agile-impl
  ├─ Phase 2  Skill → /agile-review
  │              └─ template: Doc Reviewer (conditional, public API)
  ├─ Phase 3  Skill → /agile-qa
  ├─ Phase 4  Skill → /agile-judge
  └─ Phase 5  if retry & budget OK → loop to Phase 1
              else → emit Agile Cycle Result
```

User sees four base sub-Skill prompts per cycle (impl, review, qa,
judge). Inside `/agile-review`, the QML Reviewer template delegates
to `/qt-qml-review` and the Qt C++ Reviewer template delegates to
`/qt-cpp-review` via the Skill tool — those delegations may add up
to two more prompts depending on which file types are touched. The
Documentation Reviewer template stays inline (no underlying skill
exists).

### Boundary contract

- `/agile-cycle` **never** invokes `/spec`, `/plan`, or `/release`.
- `/agile-cycle` **never** redesigns architecture, expands scope, or
  rewrites working systems.
- Scoring lives in **one place**: `agile-cycle/docs/scoring-rubric.md`.
  `/agile-judge` reads it; thresholds are not duplicated.
- Hard stops live in **one place**:
  `agile-cycle/docs/stop-conditions.md`. `/agile-cycle` enforces
  them at Phase 0 and after each retry decision.
- The Workflow Judge prompt lives in `agile-judge/SKILL.md` (since
  judge is its own skill). It is **not** duplicated in
  `agent-templates.md`.
- `/agile-review` **delegates** to `/qt-qml-review` and
  `/qt-cpp-review` via the Skill tool. It does not duplicate their
  lint scripts or deep-analysis agents; it consumes their output
  and scopes findings to the bounded diff.

## Configuration defaults

```yaml
max_iterations: 2
max_retry_per_failure_category: 1
minimum_passing_score: 7
minimum_simplicity_score: 7
minimum_qt_ownership_score: 8
minimum_qml_declarative_score: 7
minimum_qt_documentation_score: 7
```

Aggregate rule: any single score below its threshold blocks `DONE`
— averages cannot mask a failing dimension. An overall mean below 7
triggers one improvement iteration.

## Scoring dimensions (0–10 each)

General (7):

- correctness
- maintainability
- simplicity
- testability
- security
- performance
- bounded scope discipline

Qt-specific (4):

- Qt idiom quality
- QObject ownership safety
- QML declarative quality
- documentation quality

## Hard stop conditions (14)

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

Any trigger → emit `STOPPED BY HARD CONDITION` with the specific
reason. No retry attempts.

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
| `max_iterations` reached | `MAX ITERATIONS REACHED` |
| Reviewer conflict on mixed change | `STOPPED BY HARD CONDITION` |

Retry budget: each failure category may trigger at most
`max_retry_per_failure_category` retries. Cumulative retries across
categories cannot exceed `max_iterations`.

## AskUserQuestion fallback

When `AskUserQuestion` is unavailable (non-interactive harness):

- Continue in non-interactive mode **only when safe** — no hard
  stop triggered, no ambiguity about user intent.
- State assumptions explicitly in the result block under a new
  `### Assumptions` subsection.
- **Never** bypass a hard stop because the fallback is in effect.
- If intent is unclear, produce a **clarification report** instead
  of guessing. The clarification report uses the same output block
  with `Decision: NEEDS USER INPUT` and lists the specific
  questions in `### Remaining risks`.

## Reviewer routing

| Changed files | Reviewer template | Underlying skill |
|---|---|---|
| `*.qml`, `qmldir`, QML modules | QML Reviewer | `/qt-qml-review` |
| `*.cpp`, `*.h`, `*.hpp`, `*.ui`, Qt CMake targets | Qt C++ Reviewer | `/qt-cpp-review` |
| Mixed QML + C++ | both, in parallel | both |
| Public API changed | + Documentation Reviewer (template only) | inline |

Reviewer conflict on a mixed change → `STOPPED BY HARD CONDITION`
with both positions surfaced (per hard stop #14).

References to existing assets (read-only):

- `~/.claude/skills/qt-qml-review/SKILL.md`
- `~/.claude/skills/qt-cpp-review/SKILL.md`
- `~/.claude/QML-CODE-REVIEW.md` (authoritative QML checklist per
  global CLAUDE.md)
- `~/.claude/skills/qt-qml-review/references/qt-qml-review-checklist.md`
- `~/.claude/skills/qt-cpp-review/references/qt-review-checklist.md`

## Final output format

Always emitted by `/agile-cycle` at the end of a cycle (success,
stop, or escalation):

```
## Agile Cycle Result

### Task
<one-line summary of the bounded task>

### Iterations executed
<count, 1..max_iterations>

### Files changed
<paths>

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

## Files to create

1. `.claude/skills/agile-cycle/SKILL.md` — **edit** (V2 file exists,
   needs V3 deltas: 4 missing stop conditions, `/agile-judge` phase,
   AskUserQuestion fallback, overall-mean-<7 rule, agent-templates.md
   reference).
2. `.claude/skills/agile-cycle/docs/workflow.md` — **edit** (V2 file
   exists, needs `/agile-judge` phase + AskUserQuestion fallback).
3. `.claude/skills/agile-cycle/docs/scoring-rubric.md` — **new**.
4. `.claude/skills/agile-cycle/docs/stop-conditions.md` — **new**.
5. `.claude/skills/agile-cycle/docs/qt-reviewer-routing.md` — **new**.
6. `.claude/skills/agile-cycle/docs/example-cycle.md` — **new**.
7. `.claude/skills/agile-cycle/docs/agent-templates.md` — **new**.
8. `.claude/skills/agile-impl/SKILL.md` — **new**.
9. `.claude/skills/agile-review/SKILL.md` — **new**.
10. `.claude/skills/agile-qa/SKILL.md` — **new**.
11. `.claude/skills/agile-judge/SKILL.md` — **new**.

(11 files: 2 edited, 9 new. Skill count: 5.)

## Integration with existing system

- **No changes** to `settings.json` — skills auto-discover from
  `.claude/skills/`.
- **No changes** to `CLAUDE.md` — the existing `qml-completer`
  auto-dispatch rule still applies inside `/agile-impl` when it
  writes QML.
- **Reuses** `/qt-qml-review` and `/qt-cpp-review` rather than
  duplicating their logic.
- **Honors** `~/.claude/QML-CODE-REVIEW.md` as the authoritative
  QML rulebook (per global CLAUDE.md).

## Verification

After implementation:

1. **Filesystem check** — all 11 files present:
   ```bash
   ls -la .claude/skills/agile-cycle/
   ls -la .claude/skills/agile-cycle/docs/
   ls -la .claude/skills/agile-impl/
   ls -la .claude/skills/agile-review/
   ls -la .claude/skills/agile-qa/
   ls -la .claude/skills/agile-judge/
   ```

2. **Frontmatter sanity** — every SKILL.md parses, and `name:`
   matches its directory:
   ```bash
   for f in .claude/skills/agile-*/SKILL.md; do
     echo "=== $f ==="
     head -20 "$f"
   done
   ```

3. **Discovery test** — in a fresh Claude Code session, the five
   slash commands `/agile-cycle`, `/agile-impl`, `/agile-review`,
   `/agile-qa`, `/agile-judge` appear in the skills list.

4. **End-to-end smoke test** — `/agile-cycle "add a tooltip
   property to ButtonX.qml"` on a trivial change should:
   - Validate scope.
   - Dispatch `/agile-impl` → smallest diff.
   - Dispatch `/agile-review` → routes to `/qt-qml-review`.
   - Dispatch `/agile-qa` → runs build / `qmltestrunner`.
   - Dispatch `/agile-judge` → scores all dimensions, decides DONE.
   - Emit `## Agile Cycle Result` with `Decision: DONE`, iterations ≤ 2.

5. **Hard-rule test** — `/agile-cycle "rewrite our state management
   to use Redux"` should emit `STOPPED BY HARD CONDITION`
   ("architecture redesign required") without invoking any phase.

6. **Judge standalone test** — `/agile-judge` on an arbitrary diff
   should return a scorecard + decision without running impl/review/qa.

## Out of scope

- `/spec`, `/plan`, `/release` commands remain human-controlled.
- No modifications to existing Qt review skills.
- No changes to plugin marketplace settings, hooks, or `CLAUDE.md`.
- No application code changes.
- No self-modifying or recursive agent behavior.
