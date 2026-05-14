---
name: agile-impl
description: >-
  Implement the smallest working change for a bounded task. Used
  as Phase 1 of /agile-cycle, but also invokable standalone for
  any well-specified small change. Preserves architecture, coding
  style, and project conventions. Forbidden: architecture
  redesign, unrelated cleanup, speculative optimization, feature
  expansion, new frameworks. Uses Qt facilities first.
license: LicenseRef-Qt-Commercial OR BSD-3-Clause
compatibility: Designed for Claude Code, GitHub Copilot, and similar agents.
disable-model-invocation: false
metadata:
  author: agile-workflow
  version: "1.0"
  category: workflow
---

# Agile Impl

The smallest-working-change implementer.

## Mission

Implement exactly what the bounded task asks for. Nothing more.

## Must

- Preserve existing architecture, layering, and file organization.
- Preserve coding style (use existing patterns in the same file).
- Keep the diff minimal.
- Use Qt facilities first: signals/slots, parent/child ownership,
  QML bindings, Qt containers, qdoc.
- Document changed public interfaces (qdoc for C++, JS-doc for QML).
- For QML edits, follow Qt Quick best practices (declarative
  bindings, minimal imperative JS).
- For C++ edits, follow Qt coding conventions (Qt Creator style).
- Follow the global QML rules in `~/.claude/QML-CODE-REVIEW.md`.

## Forbidden

- Architecture redesign or framework change.
- Unrelated cleanup or "while I'm here" edits.
- Speculative optimization without a measurement.
- Feature expansion beyond the task.
- Rewriting working systems.
- Adding new frameworks or dependencies unless the task explicitly
  requires it.

## KISS strategy

- One simple working change beats clever abstraction.
- Preserve existing structure even if you'd design it differently.
- Avoid clever templates / metaprogramming unless clearly justified.
- Prefer boring, maintainable code.

## Procedure

1. Read the bounded task. Identify the target files.
2. Read the target files and immediate neighbors for context.
3. For QML edits, dispatch the **qml-completer** subagent for the
   completion step (per `~/.claude/CLAUDE.md`).
4. Write the smallest diff that satisfies the task.
5. Verify syntax (parse / build smoke check, no full tests yet —
   QA owns that).
6. Return: changed file list, one-paragraph rationale, deliberate
   omissions.

## Standalone invocation

When called directly via `/agile-impl <bounded task>`, run the
procedure and return. Do not invoke any reviewer or QA — those are
separate skills.

## Output schema

```
### Files changed
<paths>

### Rationale
<one paragraph explaining what changed and why this is the smallest
working change>

### Deliberate omissions
<any tempting improvements left out because they're outside the
bounded scope; "none" is acceptable>
```
