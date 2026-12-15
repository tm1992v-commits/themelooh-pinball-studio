# Hardware compatibility

| Platform | Role | Status | Notes |
|---|---|---|---|
| Linux x86_64 PC | development, editor | used daily | Godot 4.7.2 |
| Windows PC | users | not verified | no Windows export preset yet (EXP-002); to try with Wine/PortProton |
| Raspberry Pi 4 (1 GB) | minimum reference | **hardware not available** | rules applied now: textures ≤ 2048 px, baked graphics, Godot Compatibility (OpenGL ES 3) renderer, few dynamic lights; Linux ARM64 export preset exists; to measure when available (PERF-004) |
| Reference Android phone (mid-range) | performance test bench | used for game tests | exact model, CPU, GPU, RAM, resolution and Android version are read from the device at test time and written in `BENCHMARKS.md`; test builds without ads |
| High-end Android phone | 60 FPS reference for previous games | available | |

Don't assume desktop GPU features exist on the Pi 4 or on phones.
