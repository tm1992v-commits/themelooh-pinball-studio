# Benchmarks

Only real measurements. How to run: `tools/benchmark.sh [SECONDS_PER_PHASE] [OUT_DIR]` (window needed; automatic
play; phase 1 = one ball, phase 2 = multiball with 3 balls; vsync off so FPS show the real margin).
"Safety" = interventions of the stuck-ball safety rules during the run (goal 0).


## 2026-12-03 night – G6 work (commit 67783e9), reference phone (mid-range Android, 4 GB) and development PC, pilot table, VPX engine in C++
Phone: debug APK exported like ESPORTA (no ads), `--gioca` + `--misura=120`, log from `adb logcat`, one run (data):
**59.7 FPS**, mean 16.75 ms, 1% worst **21.8 ms** (02/12: 22.0 ms), max 31.3 ms, 0 frames over 33 ms, Godot memory 90 MB,
up to 5 balls. PC (i7-7700HQ, GTX 1060), `--gioca --misura=40`, capped, nothing else running: 59.9 FPS, 1% worst 18.0 ms.
Reading: no regression from G6. The drops to ~50 FPS seen by the owner were in test-tool windows (photos saved to disk,
other Godot tests running at the same time), not in the game.

## 2026-12-02 mattina – reference phone (mid-range Android, 4 GB), APK with tonight's fixes, pilot table, VPX engine in C++
Debug APK exported like ESPORTA (no ads), `--gioca` + `--misura=120` (full multiball every 60 s), log from `adb logcat`. One run (data).
| Item | Before tonight (02/12 night) | After PERF-007a / MEM-002 / LANE-001 |
|---|---|---|
| FPS (120 s) | 59.7 | **59.7** (vsync-limited: no margin visible on the phone) |
| 1% worst frame / max | 22.2 / 31.7 ms | **22.0 / 29.9 ms** |
| Frames over 20 ms | 451 of 7165 (6.3%) | **273 of 7168 (3.8%)** |
| Frames over 33 ms | 0 | 0 |
| Light direction per frame | 2.8–3.5 ms | **1.4–2.7 ms** (higher in multiball; 0.5 updates per frame) |
| Godot memory | 98 MB | **88–89 MB** (at start 85 MB; start-up of the table 76 MB read) |
| Whole app memory (PSS) | ≈ 516–555 MB | not measured this time |
Reading: the target "1% worst below 20 ms" is not reached yet (22 ms); the light direction is still the visible cost during multiball
(2.4–2.7 ms). Lane (LANE-001) was not specifically checked on the phone: no ball was reported stuck, but the log does not prove it.

## 2026-12-02 (PC, after PERF-007a / MEM-002 / LANE-001) – development PC, pilot table, VPX engine in C++
Device: Intel Core i7-7700HQ, GTX 1060, Linux. `--tavolo_file=… --gioca --misura=20 --senza_limite` (uncapped, automatic game), 2 runs each.
These are PC numbers (data); the phone was NOT measured (no APK: owner's OK needed). A phone is ≈ 3× slower than this PC on the
light code (estimate from the earlier 3 ms per frame on the phone).
| Item | Before | After |
|---|---|---|
| Light direction, per update (30 per second) | 2.25 ms (0.18 ms per frame at 0.08 updates per frame) | **1.3 ms** (0.10–0.11 per frame) |
| of which light rules | 0.75 ms | 0.35 ms |
| Light result | – | identical: `--verifica_luci` 2394 updates, 0 differences; full recompute of every floor light equals the incremental one |
| Godot memory with the engine ready | 101 MB | **90 MB** (walls of Godot not built: −11 MB) |
| Peak memory since start (static) | 390 MB (VPX data decoded all at once) | **224 MB** |
| Peak of reading the table text file | 207 MB (unchanged: 16 MB text file, open point MEM-003) | 207 MB |
| Balls born within 2.5 ball radii of another ball (plunger lane) | 34 of 176 (19 %) in 4 automatic runs × 8 multiballs | **0 of 144** |
| Balls left still in the lane | 0–1 per run (transient column of balls) | 0 |
Method of the lane test: `tools/caccia_corsia.tscn` (`--lancio_casuale` = a fake hand holds the plunger 0.05–1.6 s, otherwise automatic launch;
5-ball multiballs of 60 s, seeds 11/22/33/44).

## 2026-12-02 (after MEM-001 / PERF-006) – same phone, same table, same engine
**Correction (same night):** on the phone the arguments file needs ONE argument PER LINE; written on one line, only
`--misura` was read, so the "After" run below was in attract mode (no game, general illumination off) and
`--senza_limite` was ignored. `--misura` alone does not start a game: use `--gioca` too.
**Real game, after the fixes** (`--gioca` + `--misura=120`, full multiball every 60 s): **59.7 FPS**, frame 16.75 ms,
1% worst 22.2 ms, max 31.7 ms, 0 frames over 33 ms, 451 over 20 ms of 7165. Same game moment photographed at full
resolution and at the 720 sheet: identical lights, 45 vs 60 FPS on the in-game counter.
| Item | Before | After (attract mode, see correction) |
|---|---|---|
| FPS (120 s, vsync) | 46.1 (attract 48.3) | 58.3 |
| Frame average / 1% worst | 21.7 / 44.3 ms | 17.2 / 26.4 ms |
| Frames over 20 ms | 3116 | 1004 |
| Godot static memory | 288 MB | **98 MB** |
| Whole app memory (PSS, peak sample) | ≈ 717 MB | **≈ 516–555 MB** |
| Light direction per frame | 5.3 ms | 2.8–3.5 ms |
Changes: GDScript copies of the VPX hit shapes freed, images kept as binary PNG, image cache before disk checks, VPX
engine called at 60 Hz, 720-wide drawing sheet on ARM, lights sent to the renderer only when changed.
`--senza_limite` on this phone still gave 59 FPS: Android keeps the display sync, so the headroom above 60 cannot be
measured there (it can on the PC: 278 → 484 FPS uncapped).
Still open: light direction (≈ 3 ms), Godot physics bodies built for nothing with the VPX engine (≈ 13 MB), the
start-up peak while unpacking the VPX data (+170 MB for a moment), the plunger lane (LANE-001).

## 2026-12-02 – reference phone (mid-range Android, 4 GB), 0.37-dev, pilot table «Ombra», VPX engine in C++
Debug APK exported like ESPORTA (no ads), `--misura=120` (automatic game, full multiball every 60 s), log saved on the
PC; memory from `dumpsys meminfo` every 7 s. Real data, one run (PHN-001).
| Item | Value |
|---|---|
| FPS (whole run) | **46.1** average · frame 21.7 ms · 1% worst 44.3 ms · max 89.5 ms |
| Frames over 16.7 / 20 / 33 ms | 4364 / 3116 / 258 of 5532 |
| Physics (VPX C++, per frame) | 2.1–4.0 ms (higher with 3–4 balls) |
| Process time (scripts and drawing set-up, per frame) | 16.5–25.5 ms → **the main cost** |
| Draw calls | 84–187 |
| Godot memory (static) / video memory | 288 MB / 117–119 MB |
| Whole app memory (PSS) | **≈ 717 MB** (above the Raspberry Pi 4 1 GB budget, D-010) |
| End | planned quit after MISURA_FINE (Android kills the process on quit: not a crash) |
Reading: the phone is CPU-bound in our per-frame script work, not in the VPX physics; memory is the first blocker for
the Raspberry Pi 4 (1 GB). An earlier play session on the same phone was killed (signal 9) at ≈ 690–770 MB while the
system was under strong memory pressure: cause not proven.

## 2026-11-26 – development PC, version 0.34 (dev), 10 s per phase
Device: Linux x86_64, Intel Core i7-7700HQ (8 threads), NVIDIA GeForce GTX 1060, window 546 × 972, 240 physics steps/s.

| Table | Phase | Avg FPS | 1 % low | p99 frame | Physics | Safety |
|---|---|---|---|---|---|---|
| T1 simple | 1 ball | 454 | 226 | 3.1 ms | 0.70 ms | 0 |
| T1 simple | multiball | 407 | 115 | 4.2 ms | 1.37 ms | 0 |
| T2 medium | 1 ball | 244 | 68 | 9.4 ms | 0.74 ms | 0 |
| T2 medium | multiball | 171 | 122 | 6.9 ms | 1.07 ms | 0 |
| T3 complex | 1 ball | 452 | 142 | 6.9 ms | 1.08 ms | 0 |
| T3 complex | multiball | 361 | 137 | 6.9 ms | 1.00 ms | 0 |
| T4 graphics | 1 ball | 149 | 139 | 6.9 ms | 1.08 ms | 0 |
| T4 graphics | multiball | 144 | 143 | 6.9 ms | 1.12 ms | 0 |
| T5 stress | 1 ball | 218 | 63 | 12.8 ms | 1.04 ms | 0 |
| T5 stress | multiball | 188 | **51** | **17.1 ms** | 1.17 ms | 0 |

Readings (data): physics stays ~1 ms per frame in every table. The cost is in drawing: T2 and T5 (targets and
spinners) are the slowest and T5 multiball has its worst 1 % of frames **below 60 FPS even on this PC** – targets and
flippers are redrawn every frame (known, `TECHNICAL_DEBT.md` TD-9). Numbers vary between runs by up to ~30 % (an
earlier run of the same day: T2 246/172, T4 426/222); use several runs before comparing.
Stuck-ball hunt (300 random balls each, `tools/caccia_incastri`): 0 stopped, 0 out, 0 safety interventions on all five.

## Older
| Date | Version | Device | Table | Avg FPS | Notes |
|---|---|---|---|---|---|
| 2026-11-24 | 0.5 | development PC | ready-made table | 149 (after bake; 40 before) | before the monitor existed |

No Raspberry Pi measurement yet (PERF-004). Phone: see 2026-12-02.
