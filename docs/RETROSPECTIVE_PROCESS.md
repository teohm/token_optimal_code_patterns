# End-of-Session Retrospective

After each use case implementation (or major step), Claude leads a retrospective before the session ends. The purpose is to distill lessons learned while context is still fresh — preventing knowledge loss when the session is cleared.

**When to run**: After every feature branch is merged to `main`. Do not skip even if the implementation went smoothly — smooth sessions have lessons too.

**Format** (Claude leads, user responds):
1. **What went well** — patterns confirmed, decisions validated, implementation that was smooth
2. **What went wrong** — boundary violations, test failures, incorrect assumptions, anything that required backtracking
3. **What to improve** — process gaps, missing conventions, refactoring opportunities spotted
4. **Lessons to capture** — anything non-obvious that a future team member (or Claude in a new session) would benefit from knowing

**Output — always update before closing the session**:
- `CLAUDE.md` — if a process or convention changed
- `docs/INTERACTOR_PATTERN_SPEC.md` — if a pattern boundary was clarified or violated
- Memory files — decisions, feedback, project state that should persist across Claude sessions
- `TASKS.md` — any refactoring opportunities to absorb into the next branch

**Knowledge routing — memory vs. repo**: Memory files are Claude-only and invisible to the rest of the team. After updating memory, explicitly ask: *does this lesson belong in the repo too?* Route to the right level:

| Lesson type | Natural home |
|---|---|
| Code quirk or non-obvious type | Inline comment at the source |
| Pattern decision with rationale | `docs/INTERACTOR_PATTERN_SPEC.md` |
| Tech debt or open issue | `TASKS.md` |
| Process change | `CLAUDE.md` |

If a lesson is only saved to memory, the team never sees it. The repo is the source of truth.

The retrospective is not optional. It is how this project compounds knowledge over time.
