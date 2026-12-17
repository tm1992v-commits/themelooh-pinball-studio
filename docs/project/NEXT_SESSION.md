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

## Where we are (2026-12-18, night)
Done and verified on the PC (unit tests + the VPX bench: **all six study tables at 0.0 mm** against VUPIICS):
- Real table scripts (Wine VBScript, libwinevbs) start and play with 0 script errors on the six tables.
- **Lights (L1)** driven by the script with the VPX light engine (blink pattern, interval, state).
- **Sounds (A1)** from `PlaySound`/`PlaySoundAt`/`StopSound` with the VUPIICS formulas (gain, pan, pitch, loops).
- **Script parts (F1a)** drawn from the live script state with the VUPIICS `ScriptPartFrame` rules; **`TypeName`**
  of parts returns the VPX class (minimal `ITypeInfo` in the bridge), so `FlashForMs` works.
- **Live flashers (F1b)**: quad projected with the bake camera (z included), opacity and blend formula of
  VUPIICS `DrawFlashers`; score digits (`Digits(n).ImageA`) change with the score. Screen rendering not yet checked.
- **C1 copies:** VPX `progmesh` (collision mesh reduction), the 75 VPX common scripts (`scripts/`, `core.vbs`
  included) and the script constants table are now the VPX originals.

## Next actions (in order)
1. **D1 FlexDMD**: port the VUPIICS plugin unchanged (plugin host = ScriptablePlugin + DynamicScript, SDL3 and
   SDL3_image), draw the DMD in the top strip like VUPIICS `RenderBuiltInDisplay`; check on the five tables using it.
2. The other plugins with the same host: B2S (backglass), PinUP, WMP; then PinMAME (no ROMs are ever downloaded).
3. Remove the studio's own magnet/turntable physics where the real script drives them.
4. Timers -1/-2; remaining bake data (hidden parts, veiled parts, plastic layers, weights).
5. Screen checks of lights, flashers and script parts against VUPIICS photos.
Known test failure not from this work: the editor manual file is missing (`guida` test).
