# Qt Reviewer Routing

Maps file extensions and change kinds to the right reviewer template
inside `/agile-review`. Reviewer templates live in
`agent-templates.md`. Underlying review skills (when used) live in
`~/.claude/skills/`.

## Routing table

| Changed files / paths | Reviewer template | Underlying skill (if any) |
|---|---|---|
| `*.qml`, `qmldir`, files under `qml/` | QML Reviewer | `/qt-qml-review` |
| `*.cpp`, `*.h`, `*.hpp`, `*.ui`, Qt CMake targets | Qt C++ Reviewer | `/qt-cpp-review` |
| Mixed QML + C++ in same diff | both, in parallel | both |
| Public API surface changed (qdoc/JS-doc relevant) | + Documentation Reviewer | inline (no underlying skill) |

`/agile-review` invokes the underlying skills via the Skill tool when
they exist. The Documentation Reviewer template runs inline because no
dedicated documentation review skill exists.

## Mixed change handling

When the diff touches both QML and C++:

1. Invoke `/qt-qml-review` on the QML files.
2. Invoke `/qt-cpp-review` on the C++ files (in parallel).
3. Merge findings. Drop duplicates (same issue, two reviewers).
4. If reviewers disagree on the **same line** of a shared interface
   (e.g., a Q_INVOKABLE signature and its QML caller) and re-reading
   the code does not reconcile them → emit hard stop #14
   (mixed QML/C++ reviewer conflict unresolved). Surface both
   positions in `### Remaining risks`.

## Public API trigger

The Documentation Reviewer runs when the diff includes any of:

- A new or modified `public:` C++ method, member, or class.
- A new or modified `Q_PROPERTY`, `Q_INVOKABLE`, or signal.
- A new or modified QML component, exported property, or signal.
- A new or modified qmldir export.

It checks:

- qdoc / JS-doc present for changed public symbols.
- Ownership and threading expectations noted where relevant.
- Model roles documented when models change.
- Signal contracts (when emitted, what they convey) explicit.

## Reviewer scopes (concise)

### QML Reviewer
- Binding loops, excessive JS in QML, delegate performance.
- Model/view correctness, property aliases, signal handling.
- States/transitions, anchors/layout, Qt Quick Controls usage.
- Module imports, UI vs business logic separation.

### Qt C++ Reviewer
- QObject ownership, parent/child lifetime, signal/slot
  correctness, connection types, thread affinity.
- Event loop misuse, model/view contracts, QVariant/QMetaObject usage.
- const-correctness, RAII, smart pointer usage, public API stability.
- qdoc, error handling, CMake target correctness, Qt conventions.

### Documentation Reviewer
- qdoc for changed public C++ APIs.
- QML component usage docs.
- Ownership / lifetime / threading expectations.
- Model roles and invariants.

## References

- `~/.claude/skills/qt-qml-review/SKILL.md`
- `~/.claude/skills/qt-qml-review/references/qt-qml-review-checklist.md`
- `~/.claude/skills/qt-cpp-review/SKILL.md`
- `~/.claude/skills/qt-cpp-review/references/qt-review-checklist.md`
- `~/.claude/QML-CODE-REVIEW.md` (global authoritative QML rules)
