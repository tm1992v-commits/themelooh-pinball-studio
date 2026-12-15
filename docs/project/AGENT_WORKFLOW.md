# Agent workflow – how AI models and sub-agents work on this project

Decision D-036. Valid for any AI tool or model; the model names below are the current mapping (2026-12) and can
change without changing the rules.

## Roles
| Role | Who | Does |
|---|---|---|
| Owner | Themelooh | vision, creative decisions, practical tests, approvals (D-019, D-020) |
| Lead | strongest available model (today Claude Opus) | architecture, plans, important decisions, complex code, reviews, licence checks, final integration |
| Implementer | mid model (today Claude Sonnet) | writes and fixes code inside a task defined by the lead |
| Reader | fast model (today Claude Haiku) | reads and classifies documents, searches, first analyses, simple repetitive checks; returns results quickly |

Results of a Reader are always checked by the Lead before anything is decided on them.

## Specialities (used only when they bring a real advantage)
Architecture and code analysis · C++ and VPX · Godot and GDScript · tests and quality · documentation and memory ·
review of changes. A small task (one document, one fix) is done directly by the Lead, without sub-agents.

## Coordination rules
1. **At most 3 sub-agents at the same time.**
2. The Lead keeps the overall view, assigns tasks and decides architecture.
3. Every task given to an agent states: precise goal, needed context, files it may change, verifiable "done when".
4. Before assigning, the Lead checks the **Assigned / files** column of `TASK_BOARD.md`: two agents never change the
   same file at the same time. Tasks that share files run one after the other.
5. Agents that write in parallel work on separate branches or worktrees. Nobody changes or merges another agent's
   work without the Lead's authorisation.
6. Nothing is integrated without the Lead's review and green tests (`docs/testing/TEST_MATRIX.md`).
7. Every agent reports: files changed, work done, tests run, problems met, work left. If it runs out of context or is
   replaced, it leaves a summary good enough to resume.
8. If a task cannot be split safely, it goes to a single agent.

## Session routine (any model)
1. Read `docs/START_HERE.md`, then `NEXT_SESSION.md` and `PROJECT_STATE.md`; other documents only when the task needs
   them. Never read `history/` unless the owner asks («Leggi lo storico» / "Read the history").
2. Check git (branch, working tree, last commit) against `PROJECT_STATE.md`.
3. State the session goal and its "done when" (D-035); split it into tasks only if that helps.
4. Work, test, commit after each finished task.
5. Close: update `PROJECT_STATE.md`, `TASK_BOARD.md` (finished rows → `history/`), `PROJECT_DECISIONS.md` (new valid
   decisions only), and rewrite `NEXT_SESSION.md` for the next session.

## Usage limits
Sub-agents consume the same plan limits as the main session; the Lead checks the remaining quota before starting
parallel work and prefers one well-defined agent to several overlapping ones.
