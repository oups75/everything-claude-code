# Example Cycle

One worked end-to-end run of `/agile-cycle` on a trivial QML change.

## Command

```
/agile-cycle "add a tooltip text property to ButtonX.qml and use it on the underlying Button"
```

## Internal trace

### Phase 0 — validate bounded
- One file, one property, concrete acceptance signal. PASS.

### Phase 1 — /agile-impl
- Adds `property string tooltipText: ""` to `ButtonX.qml`.
- Wires `ToolTip.text: root.tooltipText` and
  `ToolTip.visible: hovered && tooltipText.length > 0`.
- One file changed. No imports needed (Qt Quick Controls already
  imported).

### Phase 2 — /agile-review
- Routes to QML Reviewer (`*.qml` only).
- Invokes `/qt-qml-review` on the diff.
- Scores: QML declarative quality 9, simplicity 10, correctness 9,
  maintainability 9, performance 10, security 10, testability 8,
  bounded scope 10, Qt idiom 9, ownership n/a, documentation 8.
- No critical issues. Public API note: new public property
  documented inline.

### Phase 3 — /agile-qa
- Build: `cmake --build build` → PASS.
- QML tests: `qmltestrunner --input tests/qml/tst_buttonx.qml` →
  PASS.
- Manual verification step suggested: hover the button, confirm
  tooltip appears after the default delay.

### Phase 4 — /agile-judge
- All applicable dimensions ≥ 7. Ownership not applicable (no
  QObject change).
- Mean ≈ 9.2. QA green. No retry-eligible signal.
- Decision: `DONE`.

### Phase 5 — emit result

```
## Agile Cycle Result

### Task
Add tooltipText property to ButtonX.qml and wire it to the underlying Button's ToolTip.

### Iterations executed
1

### Files changed
src/ui/ButtonX.qml

### Reviewers used
QML Reviewer, Workflow Judge

### Scores
correctness 9, maintainability 9, simplicity 10, testability 8,
security 10, performance 10, bounded scope 10, Qt idiom 9,
QObject ownership n/a, QML declarative 9, documentation 8.

### Tests
cmake --build build → PASS
qmltestrunner --input tests/qml/tst_buttonx.qml → PASS

### Remaining risks
none

### Decision
DONE
```

## What a retry cycle looks like

If the first impl had used a `Connections { onHoveredChanged: ... }`
block with imperative JS to toggle the tooltip, the QML Reviewer
would have scored declarative quality at 5. The judge would have
issued one retry focused on simplification. The second iteration
would rewrite to declarative bindings, score 9, and emit `DONE`
with `Iterations executed: 2`.
