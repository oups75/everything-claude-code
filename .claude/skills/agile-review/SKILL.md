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
4. **Optional Codex critical review** — run only when enabled
   (see next section). Merge its findings into the issue list.
5. Merge findings. Deduplicate. Score every applicable dimension
   from `../agile-cycle/docs/scoring-rubric.md`.
6. If QML and C++ reviewers disagree on a shared line and
   re-reading doesn't reconcile → flag for hard stop #14
   (reviewer conflict) and return both positions.

## Optional: Codex critical review

An independent maximum-critical reviewer using OpenAI's Codex CLI.
**Disabled by default.** Treat the local Claude review as primary;
Codex is a paranoid second opinion focused on hidden bugs,
regressions, and architectural drift.

### Enablement (any of)

- Config flag `enable_codex_cli_review: true` (in the cycle
  invocation or persisted per-project).
- User explicitly says "run Codex critical review" (or similar) in
  the task or follow-up.

### Command

Use Codex's built-in review mode, not a custom `codex exec` prompt
— it is more deterministic and uses the right sandbox by default
(`--sandbox read-only`):

```bash
# Default: review uncommitted + staged changes
codex review --uncommitted-changes

# Or: review a branch's diff against main
codex review --base-branch main

# Or: review a specific commit
codex review --commit <sha>
```

Apply the Codex Critical Reviewer template (Section 7 in
`../agile-cycle/docs/agent-templates.md`) to bias output toward the
critical mindset the cycle requires.

### Hard restrictions (enforced by `codex review` defaults)

- Read-only sandbox. Codex does **not** modify repo files.
- No commits, no destructive commands.
- Codex must not touch `.claude/skills/` (it's reviewing the diff,
  not the harness).
- No credential prompts. If Codex requests credentials, treat as
  unavailable and skip.

### Verdict integration

Codex emits one of three verdicts. Map to cycle action:

| Codex verdict | Cycle action |
|---|---|
| `PASS` | continue normal scoring |
| `NEEDS FIX` | merge Codex findings into the issue list at confidence ≥ 80; judge applies normal retry rules |
| `NEEDS HUMAN REVIEW` | stop cycle, emit `STOPPED BY HARD CONDITION` with both reviewers' positions in `### Remaining risks` |
| Unavailable (not on PATH, timeout, network/auth error) | mark `codex_external_review_confidence: n/a`, continue; do **not** penalize total score |

### Optional scoring dimension

When Codex runs, it contributes:

- `codex_external_review_confidence` (0–10) — Codex's own
  confidence in its verdict. Documented as Dimension 12 (optional)
  in `../agile-cycle/docs/scoring-rubric.md`. Marked `n/a` when
  Codex is skipped or unavailable.

### Mandatory simplicity question

The Codex template requires this question in every run:

> "Is this genuinely the simplest maintainable solution for the
> requested bounded task?"

If Codex answers no: it must explain why, suggest a simpler
alternative, and estimate complexity reduction. The judge treats
a "no" answer as a simplicity-category signal (retry threshold
matches the existing simplicity rule).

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
