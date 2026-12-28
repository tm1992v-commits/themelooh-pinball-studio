# TheMelooh Pinball Studio (TPS)

> **Work in progress (started 2026-12-15).** TheMelooh Pinball Studio is the next step of
> [Pinball Editor 2D](https://github.com/tm1992v-commits/pinball-editor-2d): the same 2D table editor for Godot 4, with
> the **whole physics and table-script engine of VUPIICS** (a GPL fork of Visual Pinball X,
> [tm1992v-commits/VUPIICS](https://github.com/tm1992v-commits/VUPIICS)) built in as a native GDExtension.
> Goal: tables designed directly in 2D feel exactly like VUPIICS (ball, slope, materials, friction, ramps, magnets),
> and table scripts run as in VUPIICS. TPS works on its own: users do not need to install VUPIICS.
> Mission blocks and the easy light director stay, for people who do not write code.
> Free and open source (GPL-3.0-or-later). Status and plan: see the issues and the commit history.

## A message to the community

**This work is in progress and not finished yet:** what is done, what is left and what we discarded is in the [rewrite log](docs/project/REWRITE_LOG.md). Our licence audits are public: [VPX](docs/licensing/LICENSE_AUDIT.md), [TPS](docs/licensing/TPS_LICENSE_AUDIT.md), [table editor](docs/licensing/EDITOR_LICENSE_AUDIT.md).

> TPS was born from the code of Visual Pinball X (VPX), the pinball simulator created and grown by its community, which I thank with all my heart. Its physics comes from there, distributed under the free GPL licence. Along with that code, however, came some parts without a clear licence or under licences that are not free.
>
> Behind every line of code there is someone's time and passion. Respecting that work, and the community that made it possible, is a sincere commitment for me, one I carry forward with deep devotion.
>
> **The work is not finished yet: it is in progress.** I have checked the licences file by file and made the results public. Now I am removing what is not needed and rewriting from scratch, one piece at a time, the necessary parts that do not have a free licence. Until then, some of those parts are still present in the project.
>
> The new parts come from observing how a table behaves, not from copying the old code. For each piece I document what was done, how it was done and what is left to do, so that anyone can verify that the code is genuinely new.
>
> I know I may make mistakes or miss something. If that happens, I apologise in advance: let me know and I will fix it. Anyone who wants to help find and rewrite what is left is welcome.
>
> I am truly doing everything I can to reach a goal I deeply believe in: to offer the community a completely free project that anyone can use, improve and help grow.

<details><summary>Italiano</summary>

**Il lavoro è in corso, non ancora finito:** che cosa è fatto, che cosa manca e che cosa abbiamo scartato è nel [diario della riscrittura](docs/project/REWRITE_LOG.it.md). I nostri audit delle licenze sono pubblici: [VPX](docs/licensing/LICENSE_AUDIT.md) (in inglese), [TPS](docs/licensing/TPS_LICENSE_AUDIT.it.md), [editor dei tavoli](docs/licensing/EDITOR_LICENSE_AUDIT.it.md).

> TPS nasce dal codice di Visual Pinball X (VPX), il simulatore di flipper creato e fatto crescere dalla sua community, che ringrazio di cuore. Da lì viene la fisica, distribuita con licenza libera GPL. Insieme a quel codice, però, c'erano anche parti senza una licenza chiara o soggette a licenze non libere.
>
> Dietro ogni riga di codice c'è il tempo e la passione di qualcuno. Rispettare quel lavoro, e la community che lo ha reso possibile, per me è un impegno sincero, che porto avanti con profonda devozione.
>
> **Il lavoro non è ancora finito: è in corso.** Ho controllato le licenze file per file e reso pubblici i risultati. Ora sto togliendo ciò che non serve e riscrivendo da zero, un pezzo alla volta, le parti necessarie che non hanno una licenza libera. Fino ad allora, alcune di quelle parti sono ancora presenti nel progetto.
>
> Le parti nuove nascono osservando come si comporta un tavolo, non copiando il vecchio codice. Per ogni pezzo documento che cosa è stato fatto, come è stato fatto e che cosa resta da fare, così che chiunque possa verificare che il codice sia realmente nuovo.
>
> So che potrei sbagliare o non accorgermi di qualcosa. Se succede, chiedo scusa fin da ora: segnalatemelo e lo correggerò. Chi vuole aiutare a trovare e riscrivere ciò che resta è il benvenuto.
>
> Sto facendo davvero tutto il possibile per raggiungere un obiettivo in cui credo profondamente: offrire alla community un progetto completamente libero, che chiunque possa usare, migliorare e far crescere.

</details>

The text below is the documentation inherited from Pinball Editor 2D; it is being updated.

---

# Pinball Editor 2D – Godot plugin for 2D pinball tables with Visual Pinball X physics

> **Build, test and play 2D pinball tables inside the Godot editor.** Free and open source (GPL-3.0-or-later),
> made by Themelooh and open to every contributor.

Pinball Editor 2D is a **Godot 4 editor plugin** (addon) for making **2D pinball games**: draw the playfield with the
mouse, place flippers, bumpers, slingshots, ramps, wire ramps, kickers, spinners, gates and drop targets, write
missions with ready-made blocks, choose lights and sounds, test with a real physics engine, and export the game for
PC, Raspberry Pi and Android. It also contains the **physics of Visual Pinball X (VPX) rewritten for Godot**, in
GDScript with an optional native C++ part (GDExtension), so tables made in VPX can be played in 2D with the same
ball behaviour.

Keywords: Godot plugin, Godot addon, pinball, pinball editor, 2D pinball, pinball engine, pinball physics, Visual
Pinball X, VPX, GDExtension, GDScript, table editor, flipper game, Raspberry Pi, Android.

<p align="center">
  <img src="docs/media/neon_lab.png" alt="Neon Lab, the example table: neon edges, ribbon ramps, bumpers, drop targets, lights" width="300">
  <img src="docs/media/promo.gif" alt="A table made with Pinball Editor 2D, played automatically" width="273">
</p>

**Example table "Neon Lab"** (above, left): neon edges, two ribbon ramps with heights, three bumpers, two drop-target
banks, spinner, scoop, 25 lights with their own rules (shot guide, dropped targets, mission progress), 17 light
effects on game events, 4 light shows, ready missions and original music composed by code. Open it from
**New → Neon Lab** in the Pinball tab.

![The table editor with the "Classic" example table](docs/media/editor.png)

---

## Contents
- [What you get](#what-you-get)
- [Install the plugin](#install-the-plugin)
- [First steps](#first-steps)
- [Why there are several versions](#why-there-are-several-versions)
- [What changed in 0.36 and how](#what-changed-in-036-and-how)
- [What is still missing](#what-is-still-missing)
- [Where the project is going: ultra-realistic 2D pinball](#where-the-project-is-going-ultra-realistic-2d-pinball)
- [How to contribute](#how-to-contribute)
- [Repository layout](#repository-layout)
- [Licence and credits](#licence-and-credits)

## What you get
- **Table editor inside Godot**: a "Pinball" tab next to 2D, 3D and Script. Walls and curves by points, ramps and wire
  ramps with height, raised playfields, crossings over/under, captive ball, scoops, diverters, doors, magnets.
- **Two physics engines** you can choose per table:
  - the editor engine (Godot physics with pinball rules), for tables made from scratch;
  - the **VPX engine**: the GPL physics of Visual Pinball X rewritten line by line (1 ms step, 3D ball, flippers,
    plunger, spinners, gates, kickers, hit and drop targets, wire ramps), checked against shots recorded in VPX.
- **Missions without programming**: event → condition → action blocks, templates, modes, hurry-ups, multiball.
- **Lights, sounds, light shows**, your own images on every piece, fonts and themes.
- **Checks**: dangerous gaps, a 300-ball stuck-ball hunt, shot tracer, heat map, speed measurement.
- **Export**: Windows, Linux, Raspberry Pi 4 (ARM64), Android; full Godot project; promo video.
- **VPX import**: tables in VPX's open "pack" format and our 2D bake of a VPX table (flat top view, moving parts as
  sprites). Only use tables you have the right to use.

## Install the plugin
Requirements: **Godot 4.5 or newer** (developed and tested on **Godot 4.7.2**), Compatibility renderer.

1. Download this repository (green **Code** button → *Download ZIP*, or `git clone`).
2. Copy the folder `addons/themelooh_pinball_studio/` into your Godot project, so you have
   `res://addons/themelooh_pinball_studio/plugin.cfg`.
3. Open the project in Godot: **Project → Project Settings → Plugins** → enable **Pinball Editor 2D**.
4. A **Pinball** tab appears at the top of the editor. Tables are saved in `res://pinball_tavoli/` (change it with
   the project setting `pinball_editor_2d/cartella_tavoli`).

When enabled, the plugin adds three autoloads used by the game (`Parametri`, `Audio`, `Comandi`); when disabled it
removes them. Keep the plugin enabled when you export a game made with it.

**Try it without installing anything else**: this repository is itself a Godot project (the demo project). Open the
folder with Godot 4.7, the plugin is already enabled.

### Stand-alone mode
The old stand-alone program still works: `./avvia_editor.sh` (Linux) or
`godot --path . res://addons/themelooh_pinball_studio/editor/editor.tscn`.

## First steps
1. Open the **Pinball** tab: a new table from the *Base* template is ready (flippers, slingshots, drain).
2. Pick a piece on the left and click on the table; drag the handles to move, rotate and resize.
3. **PLAY** opens the game in its own window (Enter = start, Z/M or arrows = flippers, Space = plunger, Esc = menu).
4. **CHECK** looks for gaps where the ball gets stuck and shoots 300 balls to find them.
5. **Export** builds the game for your platforms.
The full guide is in [`docs/USER_GUIDE.md`](docs/USER_GUIDE.md) (English) and [`docs/MANUALE.md`](docs/MANUALE.md)
(Italian, complete).

## Why there are several versions
| Version | What it is | When it is used |
|---|---|---|
| **Godot plugin** (`addons/themelooh_pinball_studio/`) | the editor inside Godot | normal use: you make your game in your own Godot project |
| **Stand-alone editor** | the same editor as its own window | if you prefer a separate program, or for automatic tests |
| **VPX engine, native part (C++ GDExtension)** | the hit tests of the static shapes in C++ (`motore_cpp/`) | automatically, when the library for your platform is present: Linux x86_64, Windows x86_64, Android arm64 |
| **VPX engine, GDScript** | the whole VPX physics in GDScript (`motore_vpx/`) | automatically, where the native library is missing (e.g. Raspberry Pi until it is built there, web) – same physics, slower |
| **Editor engine** | Godot physics with pinball rules | tables made in the editor, unless you switch the table to "VPX physics" |

The C++ part and the GDScript part give the same results: on our bench of 50 shots recorded in VPX they match on 48
and differ by 0.1-0.3 mm on 2 (same-time hits resolved in a different test order). The C++ part is up to 8-9 times
faster on the hardest shots. Set the environment variable `MOTORE_VPX_SOLO_GDSCRIPT=1` to force the GDScript version.

## What changed in 0.36 and how
- **Kickers like VPX** (`motore_vpx/buca_vpx.gd`, from `kicker.cpp`): capture, bevel slide, fall-through, kick, ball
  created in a kicker. Bench: 8 kicker shots, 0.3 mm average from VPX.
- **Hit and drop targets like VPX** (`motore_vpx/bersagli_vpx.gd`, from `hittarget.cpp`): drop, raise delay, a
  dropped target is not tested any more, only the front face fires events. The 3 drop targets that fall in VPX fall
  here too, 2-10 ms apart (VPX animates per frame, we step every millisecond).
- **The game runs on the VPX engine** (`motore/tavolo_vpx.gd`): balls moved by the VPX physics, VPX flippers and
  plunger, engine events turned into game events (rules, lights, scores unchanged), kickers kick with the numbers
  written in the table script. Switch: "VPX physics" in the table panel.
- **Native C++ part** (`motore_cpp/`): game on a PC went from 87 to 175 FPS average and the worst 1% from 8 to 41-46
  FPS on the study table, with the same physics.
- **Godot plugin**: real editor integration (main-screen tab, Tools menu, autoloads managed by the plugin, `@tool`
  scripts, editor/runtime separation), tested by `tools/prova_plugin.sh` in a brand-new empty project.
- Full list in [`CHANGELOG.md`](CHANGELOG.md); exactly how the VPX engine was rewritten, file by file, with the real
  bench numbers: [`docs/licensing/VPX_ENGINE_PORT.md`](docs/licensing/VPX_ENGINE_PORT.md).

## What is still missing
Honest list (details and status in [`docs/project/PROJECT_STATE.md`](docs/project/PROJECT_STATE.md)):
- the light engine rebuilt in Godot (today VPX lights are baked images);
- magnets, turntables and other devices that VPX tables build in their script (the VPX script library is not GPL:
  they must be written from scratch and measured, never copied);
- speed of the VPX engine on a real phone and on a Raspberry Pi 4: not measured yet;
- native library for Raspberry Pi (ARM64 Linux) and macOS: not built yet (the GDScript version is used);
- one-click import from VPX into the plugin.

### Known issues
- With the native library, Godot 4.7.2 sometimes crashes **when quitting the very first import** of a brand-new
  project (about 1 time in 4 in our headless tests, after the import has finished). Nothing is lost: open the project
  again and it works normally. Without the native library it does not happen. Since 0.37-dev the library is built
  with godot-cpp 10.0.0 (Godot 4.5 API): 4 runs out of 4 of the install test without the problem; to be confirmed.
- `tools/caccia_incastri.tscn` and `tools/sonda_difetti.tscn` need `--tavolo_file=` (their default table is not public).

## Where the project is going: ultra-realistic 2D pinball
The goal is a 2D pinball that looks real while staying light enough for phones and a Raspberry Pi:
1. **Pre-rendered pieces**: start from realistic 3D renders of ramps, wire ramps, bumpers, targets, spinners,
   flippers, posts and plastics, lit and shaded properly.
2. **The editor generates the 2D piece**: you draw a ramp or a wire ramp by points, and the editor builds its 2D image
   from the realistic renders (straight parts, curves, joints, shadows), already matching the collision shape.
3. **The same for every element**: bumpers with real caps and lights, targets, spinners that turn, gates, flippers
   with their rubber, so a whole table can be assembled from realistic parts without drawing anything.
4. **Lights and glass**: inserts that light up like real ones, flashers, reflections on the ball, glass layer.
5. Result: an **ultra-realistic 2D pinball**, built with the mouse, playable at 60 FPS on modest hardware.

Every step is open: if you know 3D rendering, shaders, image processing or pinball design, you are welcome.

## How to contribute
Everyone can help: code, physics, 3D renders, images, sounds, translations, tests, documentation, tables.
Larger open tasks, explained for new contributors: [`docs/project/OPEN_TASKS_FOR_CONTRIBUTORS.md`](docs/project/OPEN_TASKS_FOR_CONTRIBUTORS.md).
1. Read [`CONTRIBUTING.md`](CONTRIBUTING.md) (how to work, Developer Certificate of Origin sign-off, style).
2. Look at [`docs/project/TASK_BOARD.md`](docs/project/TASK_BOARD.md) and the issues labelled *good first issue*.
3. Run the tests before a pull request (see [`docs/testing/TEST_MATRIX.md`](docs/testing/TEST_MATRIX.md)):
   `godot --headless --path . res://tests/test_motore.tscn` and the others, and `tools/prova_plugin.sh`.
4. Open a pull request: describe what you changed, how you tested it, and the licence of anything you add.
Rules that keep the project healthy: only content you made or that has a licence allowing it (write the source and
licence in [`docs/licensing/SOURCE_PROVENANCE.md`](docs/licensing/SOURCE_PROVENANCE.md)); no third-party tables,
images or music without a written licence; physics changes must be measured, not guessed.
AI assistants: start from [`AI_INSTRUCTIONS.md`](AI_INSTRUCTIONS.md) and [`llms.txt`](llms.txt).

**Ideas, questions, bug reports**: open an issue. **Contact**: themeloohgames@gmail.com.

## Repository layout
```
addons/themelooh_pinball_studio/   the plugin (copy this folder into your project)
  plugin.cfg, plugin.gd     plugin registration: Pinball tab, Tools menu, autoloads
  editor/                   table editor (editor only)
  motore/                   game engine: table, ball, rules, missions, audio, controls (runtime)
  motore_vpx/               VPX physics rewritten in GDScript + native library loader (runtime)
    bin/                    native libraries (Linux x86_64; the others were removed on 2026-12-28)
  grafica/ audio/ interfaccia/ config/ dati/ scenes/ tavoli/   runtime resources and ready-made tables
motore_cpp/                 C++ source of the native part (GDExtension) and its build script
tests/                      automatic test suites (Godot scenes)
tools/                      benches, measurement tools, plugin install test
docs/                       user guide, developer docs, project memory, licensing
LICENSES/                   licence texts
project.godot               demo project (this repository opens directly in Godot)
```

## Licence and credits
- Code: **GPL-3.0-or-later** ([`LICENSE`](LICENSE)). Games you make can be sold; whoever receives a game made with the
  GPL engine can ask for its source code (see [`docs/LICENSING.md`](docs/LICENSING.md)).
- The VPX engine is a translation of the Visual Pinball X files marked `// license:GPLv3+`, Copyright (C) The Visual
  Pinball X developers (https://github.com/vpinball/vpinball). Files of VPX without that line are never used.
- godot-cpp (MIT, Godot Engine contributors) is used to build the native part.
- Full credits: [`CREDITS.md`](CREDITS.md).

If you use this project in research or a publication, please cite it (see [`CITATION.cff`](CITATION.cff)).
