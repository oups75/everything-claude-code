# Stop Conditions

When `/agile-cycle` halts and how the decision is reported. Three
layers: **hard stops** (abort immediately), **final decisions** (the
five terminal states), and the **AskUserQuestion fallback**.

## Hard stop conditions

Each triggers immediate abort with `Decision: STOPPED BY HARD CONDITION`
and the specific reason in `### Remaining risks`.

| # | Condition | Trigger / signal |
|---|---|---|
| 1 | max_iterations reached | iteration counter equals `max_iterations` and judge requests another retry |
| 2 | unclear task | multiple valid interpretations or missing acceptance signal |
| 3 | task not bounded | scope spans more than one bounded change |
| 4 | architecture redesign required | implementer would need to change layering or framework choice to satisfy the task |
| 5 | destructive operation required | `rm -rf`, `DROP TABLE`, force-push, etc. needed to proceed |
| 6 | credentials / secrets needed | task requires API keys, tokens, or other secrets not already configured |
| 7 | external paid service required | task implies provisioning a paid service or incurring cost |
| 8 | production deployment requested | deploy / publish / release language present in task |
| 9 | database migration without rollback plan | schema change with no rollback path or no migration framework in use |
| 10 | security-sensitive change without explicit approval | auth, crypto, sandbox, or permission boundary touched without authorization |
| 11 | large refactor not explicitly requested | implementer would need to touch many files unrelated to the task |
| 12 | requested task exceeds bounded scope | task itself is too large for one cycle (split it) |
| 13 | Qt public API change without documentation plan | public class / function / property / signal added or modified without a documentation step in the task |
| 14 | mixed QML/C++ reviewer conflict unresolved | QML reviewer and C++ reviewer disagree on a mixed change and neither re-reading nor scoping can reconcile |

## Final decision values

| Value | When |
|---|---|
| `DONE` | All thresholds met, QA passes, judge's decision is DONE. |
| `NEEDS USER INPUT` | Ambiguity surfaced mid-cycle. Specific questions go in Remaining risks. |
| `MAX ITERATIONS REACHED` | Iteration budget exhausted without all thresholds met. |
| `STOPPED BY HARD CONDITION` | Any of the 14 hard stops triggered. |
| `NEEDS MANUAL REVIEW` | Judge cannot decide between retry and DONE (rare; conflicting signals). |

## Retry budget mechanics

- `max_iterations` (default 2): hard ceiling on total iterations.
- `max_retry_per_failure_category` (default 1): per category. If
  the same category fails twice in a row, escalate instead of
  retrying again.

**Example:** iteration 1 fails on ownership (score 6) and tests
(red). The judge issues one retry focused on ownership and tests.
If iteration 2 fails ownership again, escalate to
`MAX ITERATIONS REACHED` rather than retry a third time.

## Ambiguity heuristics

Treat the task as ambiguous when **any** of:

- Two readings produce different file lists.
- The acceptance signal is undefined (no clear "done" state).
- A required file or symbol doesn't exist and isn't being created
  by the task.
- The task references "X like Y" without specifying Y.

Ambiguity → `NEEDS USER INPUT`. Do **not** guess.

## AskUserQuestion fallback

If the harness is non-interactive (`AskUserQuestion` unavailable):

1. Hard stops still apply. **Never** bypass them.
2. If intent is unambiguous and no hard stop applies, continue.
   Surface every non-trivial decision under `### Assumptions` in
   the final block.
3. If intent is ambiguous, emit a clarification report:
   - `Decision: NEEDS USER INPUT`
   - `### Remaining risks` lists the specific questions a human
     should answer.
4. Do not invent answers to questions you cannot ask.
