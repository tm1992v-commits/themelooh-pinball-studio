# Next session – handover

*Overwritten at the end of every session (max ~60 lines). Only the current position and the next action.
State: `PROJECT_STATE.md` · decisions: `PROJECT_DECISIONS.md` · tasks: `TASK_BOARD.md` · how agents work:
`AGENT_WORKFLOW.md`. Past sessions are in `history/` (not read unless the maintainer asks).*

## Owner's priority (2026-12-05)
**VPX table → export → Raspberry Pi 4 class board**, with the pilot table. Editor completeness comes later (simple,
quick editor improvements only). The ARM64 build of the game is prepared but exported only when the board exists.

## Where we are (2026-12-06 night, 0.37-dev, branch `g6-deepseek`)
Done and verified (details in `history/SESSION_LOG.md`):
- Score display layout rule (no overlaps, digits never under the round buttons).
- Slingshots: rubber reacts with the VPX engine; script poses counted in **drawn frames** (≥ 3 + 1) – verified ON THE
  PHONE with photos taken by the game itself (`--prova_fionde=N`, photos in `user://prova_fionde/`).
- Binary table V2 in exported games (raw bytes; 9.4 MB, read in 23 ms). VPX engine library built for Linux ARM64.
- Guided game (`tools/partita_guidata`, in-game `--partita_guidata`): rules-driven autoplay; found and fixed
  repeatable missions never rotating (lock chain unreachable), kicker height not imported, return kick taken from
  the wrong script body. Disc kicker opens only after both targets (as in the original script).
- Phone checks (reference mid-range Android phone): fresh start 59.9 FPS, resume after background 59.8 FPS, real screen recording
  58.9 FPS. The stutter the owner saw was the phone busy (store updates, low memory), not the game.
- Script converter P2 (2026-12-06): rule sounds hooked (153 voices on the pilot, each with a condition the game can
  check; the rest listed silent with the reason), per-Sub coverage report (`tools/copertura_script`), skill shot and
  super jackpot fixed. Verified on the phone: guided game 300 s, lock 3/3, multiball, 0 missing files, 59.6 FPS.

## NEXT (in this order)
1. Script converter: bind more script variables to game states (e.g. "jackpot active" → ramp jackpot voices and the
   target super jackpot voice), battle win voice; then P3 translator + table interface, `Class` blocks.
2. Metal ramp of the centre mechanism: show it raised/lowered in 2D (bake two or more poses).
3. Mystery/random award, follow-the-lights, target raises, 14 lights, DMD content (through the converter).
4. Phone: every APK is measured on the reference phone before the owner is asked (FPS, resume, photos/video).
Postponed by the owner: pre-rendered score display glyphs (only if the Raspberry measurement needs it);
`config/gioco.cfg` stays out of the package (CFG-001, owner's decision); resume slowdown (not reproducible).

## How to verify
`GODOT=… PE2D_PACK_STUDIO=<study pack> nice -n 10 bash tools/prova_tutto.sh --tavolo_file=<copy of the pilot>` (never
the real project file, imported with `--motore=vpx`, otherwise the ramp test times out): 21 checks. Re-import a copy with `tools/importa_copia.tscn -- --pack=… --cottura=<study bake>
--motore=vpx --out=…`. Phone: arguments in `files/argomenti.txt` (one per line, via `run-as`), read `logcat`.

## Rules that must not be broken
- Only VPX files with `// license:GPLv3+` are used; every file naming VPX is declared in
  `docs/licensing/SOURCE_PROVENANCE.md`. No third-party tables or assets in the repository; converted scripts only
  with a free written licence. Physics is never tuned by guess.
- Push to GitHub, releases and game exports only with the owner's OK. One coding agent at a time; never `pkill`.
