---
name: agile-review
description: >-
  Review a diff like a skeptical senior Qt engineer. Used as
  Phase 2 of /agile-cycle, but also invokable standalone on any
  diff. Routes by file type to QML Reviewer or Qt C++ Reviewer
  templates, delegates the actual review to /qt-qml-review and
  /qt-cpp-review via the Skill tool, and applies the Documentation
  Reviewer template inline when public APIs change. Read-only.
license: LicenseRef-Qt-Commercial OR BSD-3-Clause
compatibility: Designed for Claude Code, GitHub Copilot, and similar agents.
disable-model-invocation: false
metadata:
  author: agile-workflow
  version: "1.0"
  category: workflow
---

# Agile Review

The reviewer phase of `/agile-cycle`, also usable standalone.

## Mission

Review the diff like a skeptical senior Qt engineer. Output
structured findings with per-dimension scores. Read-only — propose
fixes; never apply them.

## Routing

Decided by the file types in the diff. Full table in
`../agile-cycle/docs/qt-reviewer-routing.md`.

| Files in diff | Reviewer template | Action |
|---|---|---|
| `*.qml`, `qmldir` | QML Reviewer | invoke `/qt-qml-review` on the diff |
| `*.cpp`, `*.h`, `*.hpp`, `*.ui`, Qt CMake | Qt C++ Reviewer | invoke `/qt-cpp-review` on the diff |
| Mixed | both | both, in parallel |
| Public API changed | + Documentation Reviewer | apply inline template |

The template prompts live in
`../agile-cycle/docs/agent-templates.md` (sections 4, 5, 6).

## Procedure

1. Detect file types in the diff.
2. Dispatch underlying review skills via the Skill tool:
   - QML present → `/qt-qml-review`
   - C++ / Qt present → `/qt-cpp-review`
   - Both → both, in parallel.
3. If public API surface changed (new/modified `public:` C++
   method, `Q_PROPERTY`, `Q_INVOKABLE`, signal, QML component
   export, qmldir entry) → also apply the Documentation Reviewer
   template inline.
4. Merge findings. Deduplicate. Score every applicable dimension
   from `../agile-cycle/docs/scoring-rubric.md`.
5. If QML and C++ reviewers disagree on a shared line and
   re-reading doesn't reconcile → flag for hard stop #14
   (reviewer conflict) and return both positions.

**Note:** Adversarial second-opinion review via Codex CLI is a
**cycle-level** concern, orchestrated by `/agile-cycle` (mandatory
once per cycle, on the first iteration that passes review and QA).
`/agile-review` does **not** invoke Codex — see
`../agile-cycle/SKILL.md` "Codex critical review (mandatory once)"
for the policy and `/codex-critical-review` for the standalone
skill.

## Standalone invocation

When called directly via `/agile-review`, run the same procedure on
the current diff (default: `git diff` unstaged + `git diff --cached`
staged). Return scores and findings; do not gate on thresholds —
that's the judge's job.

## Output schema

```
### Reviewers invoked
<QML Reviewer | Qt C++ Reviewer | Documentation Reviewer>

### Scores
<per-dimension 0–10 for every applicable dimension>

### Issues (confidence ≥ 80)
<one entry per issue: file:line, severity, description, suggested
minimal fix>

### Reviewer conflicts
<if any; empty otherwise>
```

## Forbidden

- Rewriting code yourself.
- Proposing new architecture.
- Trend-driven suggestions ("use Hooks", "switch to Module X").
- Unnecessary abstractions.
