---
name: agile-qa
description: >-
  Verify the actual behavior of a small bounded change. Used as
  Phase 3 of /agile-cycle, but invokable standalone for any diff.
  Walks a verification ladder (build, existing tests, targeted
  tests, QML tests, lint, manual steps) and reports per-command
  results plus remaining risks. Read-only; never redesigns.
license: LicenseRef-Qt-Commercial OR BSD-3-Clause
compatibility: Designed for Claude Code, GitHub Copilot, and similar agents.
disable-model-invocation: false
metadata:
  author: agile-workflow
  version: "1.0"
  category: workflow
---

# Agile QA

The verifier phase of `/agile-cycle`, also usable standalone.

## Mission

Verify actual behavior, not theoretical correctness. Run what's
available, report what happened, surface remaining risks.

## Verification ladder

Run in order. Skip a rung if the tool isn't present or doesn't apply.

1. **Build.** `cmake --build build`, `qmake && make`, or whatever
   the project uses. Catches the largest class of regressions
   cheaply.
2. **Existing tests.** `ctest`, `pytest`, `qmltestrunner`, project
   `make test`.
3. **Targeted tests for the change.** Tests in the same module /
   file the change touches. Run them specifically; faster signal
   than the full suite.
4. **QML tests.** `qmltestrunner --input tests/qml/...` when QML
   files changed.
5. **Lint / static checks.** `qmllint`, `clazy`, `clang-tidy`,
   project linters.
6. **Manual verification steps for UI changes.** Describe what to
   click / hover / type and what should happen. Cannot replace a
   real test, but documents the intended behavior for the human
   reviewer.

## Focus

- Edge cases (empty, null, large, concurrent).
- Regression risks (existing features that touch the changed code).
- Real behavior (don't infer pass/fail from "looks right").
- Reproducibility (note exact commands).
- Failed assumptions (if a test depended on something the diff
  changed, flag it).

## Standalone invocation

When called directly via `/agile-qa`, run the ladder on the current
diff. Return the same output schema. Do not gate or retry — that's
the judge's job.

## Output schema

```
### Commands run
<command → status (PASS/FAIL/SKIPPED), salient output lines>

### Pass/Fail
PASS | FAIL

### Remaining risks
<list of behaviors that aren't covered by any command above; "none"
is acceptable>

### Manual verification steps
<numbered list for UI changes; empty otherwise>
```

## Forbidden

- Feature redesign.
- Architecture discussion.
- Speculative refactoring.
- Proposing tests that go beyond verifying this change.

## KISS

- Run the smallest test set that proves the change.
- Report uncertainty honestly. A skipped step is not a passing
  step.
