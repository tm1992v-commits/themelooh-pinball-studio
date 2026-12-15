# Physics tests

Every test is repeatable (fixed start, fixed time step) and logs position, speed, collisions and errors.
Suite: `tests/test_fisica.tscn` (since 2026-11-26, 27 checks; trace CSV in `user://prove_fisica.csv` or `--rapporto=FILE`).

## A. Ball behaviour (brief §5.6)
| # | Case | Pass criterion | Existing test | Status |
|---|---|---|---|---|
| A1 | ball falls straight down | speed = g·t along the slope, ratio 0.85-1.02, no side drift | `test_fisica` A1 (measured 0.968) | TESTED |
| A2 | ball hits a wall | bounces back, no energy gain; at 45° same restitution and tangential speed kept | `test_fisica` A2 (metal: restitution 0.35, tangential 0.92) + falloff in `test_motore` | TESTED |
| A3 | ball runs through a corridor | 40 mm corridor at 2200 mm/s: comes out, never outside | `test_fisica` A3 | TESTED |
| A4 | ball hits a bumper | event once, kick out faster than in | `test_fisica` A4 (600 → 1242 mm/s) | TESTED |
| A5 | ball hits a flipper | same shot = same exit; launch > 1500 mm/s; spread over press instants measured | `test_fisica` A5 (same instant identical; spread 26 % over instants = D3, open) | TESTED (D3 open) |
| A6 | ball goes through a ramp | takes it, completes it, back on the playfield at the exit | `test_fisica` A6 | TESTED |
| A7 | ball passes over another surface | ramp over a bumper: no contact | `test_fisica` A7 + `test_motore` (under a raised playfield) | TESTED |
| A8 | ball goes through a crossing | X of two ramps: completes its own, never moved to the other | `test_fisica` A8 + editor crossing tests | TESTED |
| A9 | several collisions in one step | corner shot: no energy gain, no sticking, stays inside | `test_fisica` A9 | TESTED |
| A10 | high speed on thin guides | 24 shots 3200-6000 mm/s at 8 angles: 0 tunnels | `test_fisica` A10 + `test_motore` | TESTED |
| A11 | same game at different FPS | identical trajectory for the same start; physics only in the fixed step | `test_fisica` A11 | TESTED |

## B. Mandatory multilevel tables (brief §7.5)
| # | Table | Pass criterion | Status |
|---|---|---|---|
| B1 | ramp over a wire ramp | both paths complete | RMP-001 |
| B2 | two crossing ramps | both complete, no transfer | RMP-001 |
| B3 | wire ramp under a raised playfield | completes | RMP-001 |
| B4 | passage through a wall gap | passes only where open | RMP-001 |
| B5 | path with two height changes | completes | RMP-001 |
| B6 | ramp ending on another level | lands on the right level | RMP-001 |
| B7 | ball through several crossings in a row | completes | RMP-001 |
