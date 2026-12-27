# Next session – handover

*Overwritten at the end of every work block (max ~60 lines). Only the current position and the next actions.
State: `PROJECT_STATE.md` · decisions: `PROJECT_DECISIONS.md` · tasks: `TASK_BOARD.md` · how agents work:
`AGENT_WORKFLOW.md`. Past sessions are in `history/` (not read unless the maintainer asks).*

## Owner's rules for this phase (2026-12-16)
- **Same physics and same table scripts as VUPIICS** (the VPX fork that bakes tables for TheMelooh Pinball Studio).
- **No patches, nothing guessed:** every value VPX knows must come from the VUPIICS bake (`editor2d.json`,
  `play2d.json`, the bake files). If a value is missing, VUPIICS must export it; the studio never invents it.
- Linux desktop first. Android and Windows are postponed.
- Checks run on the developer's PC (unit tests + the VPX bench); every change is a commit, so any step can be undone.

## Owner's rule (2026-12-18)
- **Everything that exists in VPX / VUPIICS is used here exactly as it is** (code, common scripts, plugins, fonts,
  assets): the closer the studio is to the original, the more exports and imports behave like the original. Where the
  studio still has its own substitute, it is replaced by the VUPIICS file, copied unchanged and credited.

## Owner's rules (2026-12-19)
- The studio is a **Godot plugin** (`addons/themelooh_pinball_studio`); the `editor/` project only hosts it for tests.
- Reference screen: 7" monitor 1024x600 used in portrait (600x1024). The table is never stretched: the cabinet
  background stays visible at the sides (owner's style choice).
- Top band of the screen: **backglass on the left, score display on the right** (decided by the VUPIICS bake).
- Fixes are always general (editor or bake), never for one table.

## Where we are (2026-12-19)
Done and verified on the PC with photos saved by the game, FPS and unit tests:
- Bakes for the 7" portrait screen made by VUPIICS (screen profile tool, framing under the top band).
- Tables drawn with the translated VUPIICS 2D player over the whole window; final alpha 1.
- Score display (FlexDMD) in its bake area, colour DMD fixed (the shader read an unbound texture).
- Backglass of the B2S plugin drawn by the plugin host (ancillary renderer, `Renderer::DrawImage` in C++), in its
  bake area; table path fix so B2S finds the `.directb2s`; mip filter overflow fixed.
- 2D drawing moved to C++ (lights, flashers, sorted parts): about 89-95 FPS on the study tables (was 46).
- Round menu/camera buttons placed under the top band when the bake has one.
- Plugins working with the host: FlexDMD, PUP, B2S (PinMAME was removed on 2026-12-27: no ROM tables).

## CI update (2026-12-27)
GitHub Actions runs the test suites on pushes to every branch, as well as pull request events. The window-based
acceptance suite is capped at 60 FPS to keep frame-counted animation checks deterministic; rerun CI to confirm.

## Next actions (in order)
1. Photo comparison of the studio against the VUPIICS 2D player on the same tables (`PLAY2D_FOTO_TAVOLO`).
2. Lighter HUD (about 6 ms per frame today).
3. Remaining physics differences on two study tables (ROM state at the start of the shots, one rubber shot).
4. Remove the drawing substitutes T1-T11 of the bake import once the 2D player covers them.
Known test failure not from this work: the editor manual file is missing (`guida` test).
