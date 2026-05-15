---
name: codex-critical-review
description: >-
  Run OpenAI Codex CLI as an independent paranoid adversarial
  reviewer on the current git diff. Read-only by default
  (`codex review` uses `--sandbox read-only`). Returns critical
  findings grouped by category with a final PASS / NEEDS FIX /
  NEEDS HUMAN REVIEW / UNAVAILABLE verdict. Used as Phase 5 of
  /agile-cycle (mandatory once per cycle on the first iteration
  that passes review and QA), and also invokable standalone for
  on-demand audits.
license: LicenseRef-Qt-Commercial OR BSD-3-Clause
compatibility: Designed for Claude Code, GitHub Copilot, and similar agents.
disable-model-invocation: false
metadata:
  author: agile-workflow
  version: "1.0"
  category: review
argument-hint: "[--base-branch <name> | --commit <sha>]"
---

# Codex Critical Review

Independent maximum-critical reviewer using OpenAI Codex CLI.
Treats the implementation as flawed until proven otherwise.
External adversarial validation — **not** implementation
orchestration, **not** workflow control, **not** recursive
autonomous review.

This skill **delegates** the actual review to `codex review`. It
does not reimplement Codex's reviewer; it scopes the run, applies
the cycle's critical-mindset template, and normalizes the output.

## When to use

- **Inside `/agile-cycle`:** as Phase 5, mandatory once per cycle
  on the first iteration that passes review and QA. The cycle
  invokes this skill automatically; do not invoke it manually
  from inside a cycle.
- **Standalone:** before merging a bounded change you want
  stress-tested; or when local `/agile-review` returned green but
  you want a second pair of (paranoid) eyes.

## When NOT to use

- Specification, planning, or design work.
- Implementing fixes — this skill is read-only.
- When `codex` isn't on `PATH` or you don't have Codex access.

## Prerequisites

- `codex` on `PATH` (test: `codex --version`).
- Authentication configured for OpenAI Codex CLI.
- The diff to review must exist (uncommitted changes, a branch
  diff, or a specific commit).

## Procedure

1. Determine scope from arguments. Default to uncommitted changes.

   | Argument | Command |
   |---|---|
   | (none) | `codex review --uncommitted-changes` |
   | `--base-branch <name>` | `codex review --base-branch <name>` |
   | `--commit <sha>` | `codex review --commit <sha>` |

2. Apply the **Codex Critical Reviewer template** — Section 7 of
   `~/.claude/skills/agile-cycle/docs/agent-templates.md`. The
   template biases Codex toward the paranoid mindset and the
   11-section output schema. Do not duplicate the template here;
   read it from that file.

3. Run the chosen `codex review` command. `codex review` defaults
   to `--sandbox read-only`; **do not override** the sandbox.

4. Parse Codex's output into the structured schema below.

5. If Codex is unavailable (not on `PATH`, network or auth error,
   timeout, sandbox-bypass attempt): emit verdict `UNAVAILABLE`
   with the reason. The cycle treats `UNAVAILABLE` as a graceful
   skip — total score is not penalized.

## Hard restrictions

- **Read-only sandbox.** Codex must not modify repo files. The
  `codex review` default enforces this; never pass
  `--sandbox workspace-write` or `--sandbox danger-full-access`.
- Codex must not touch `.claude/skills/` — it reviews the diff,
  not the harness.
- No commits, no destructive commands.
- No credential prompts. If Codex prompts for credentials, treat
  as `UNAVAILABLE` and exit gracefully.
- No scope expansion. Codex reviews the bounded diff, period.

## Output schema

```
### Codex Critical Review

### Target
<command run; e.g. "codex review --uncommitted-changes">

### Critical issues
<file:line — issue — suggested minimal fix; or "none">

### Likely bugs
<...>

### Regression risks
<...>

### Hidden maintenance problems
<...>

### Qt/QML correctness risks
<...>

### Ownership / threading risks
<...>

### Missing tests
<...>

### Simplification opportunities
<must include answer to: "Is this genuinely the simplest
maintainable solution for the requested bounded task?">

### Minimal corrective actions
<...>

### Verdict
PASS | NEEDS FIX | NEEDS HUMAN REVIEW | UNAVAILABLE

### codex_external_review_confidence
<0–10; n/a if UNAVAILABLE>

### Skip reason
<populated only when Verdict = UNAVAILABLE>
```

## Forbidden

- Modifying files (Codex CLI sandbox enforces; we also assert).
- "Looks good overall" or fluff — every PASS must be justified
  with concrete evidence per category.
- Approving without evidence.
- Recommending massive rewrites unless clearly required.

## Integration with /agile-cycle

`/agile-cycle` invokes this skill **automatically** as Phase 5,
mandatory once per cycle. Triggers:

- First iteration where `/agile-review` finds no critical issue
  **and** `/agile-qa` passes.
- `codex_ran_this_cycle == false`.

Codex does **not** re-run on retry iterations triggered by its own
`NEEDS FIX` verdict, unless the user explicitly asks "re-run
Codex". Rationale: one high-quality adversarial review beats
recursive review loops (token waste, duplicated findings, review
fatigue, diminishing returns).

Verdict mapping (applied by `/agile-judge` in Phase 6):

| Verdict | Cycle action |
|---|---|
| `PASS` | continue normal flow → likely `DONE` |
| `NEEDS FIX` | retry `/agile-impl` with Codex findings; no Codex re-run |
| `NEEDS HUMAN REVIEW` | escalate `NEEDS MANUAL REVIEW`; summarize all reviewers |
| `UNAVAILABLE` | continue normal flow; do not penalize total score |

## References

- `~/.claude/skills/agile-cycle/docs/agent-templates.md` — Section 7
  Codex Critical Reviewer template (authoritative).
- `~/.claude/skills/agile-cycle/SKILL.md` — "Codex critical review
  (mandatory once)" cycle integration.
- `~/.claude/skills/agile-judge/SKILL.md` — verdict mapping into
  the final decision table.
- Codex CLI docs: <https://github.com/openai/codex> (`codex review`,
  `--sandbox read-only`).
