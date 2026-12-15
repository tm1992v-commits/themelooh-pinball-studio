# Performance tests

## Metrics (performance monitor `motore/misura_velocita.gd`, extended 2026-11-26)
Average FPS, minimum FPS, 1 % low, frame time average / p95 / p99, stutter count (frames > 2× the median), physics
time per step, collisions per second, render time, CPU time, RAM, video memory when available, active lights,
number of pieces, physics errors (safety interventions). Output: a text report and a JSON report per run.
Start: `godot --path . res://addons/themelooh_pinball_studio/scenes/main.tscn -- --tavolo_file=F --finestra --velocita=SECONDS --rapporto=FILE.txt`
(the editor's speed test button does the same). Not available: CPU time per core, GPU memory on some drivers.

Rules: measure during **real play** (automatic player), not a still screen; never fake numbers; the same run
must not change the physics (fixed step).

## Benchmark tables (`tavoli/benchmark/`, built by `tools/crea_benchmark.sh`, run by `tools/benchmark.sh`)
| # | Table | Content |
|---|---|---|
| T1 | Simple | flippers, a few bumpers, one ball |
| T2 | Medium | more pieces, lights, targets, lanes |
| T3 | Complex | two crossing ramps, a wire ramp, a conveyor, 12 lights (raised playfield: to add) |
| T4 | Graphics | 32 lights of every size and colour; glass, reflections and textures are added when they exist (GFX-001/002) |
| T5 | Stress | many active pieces, chains of collisions, simultaneous animations, multiball |

## Targets
60 FPS stable in real play on the reference phone. If not reached: find the cause; at least 30 FPS stable with the
Performance profile. Physics accuracy is never lowered to gain FPS.
