# Study: 3D pinball assets and licences

*Prepared 2026-11-30. Study only. Technical reading of licences, **not legal advice**. Labels as in the scripts
study: PRESENT, VERIFIED, TO VERIFY, PROPOSAL.*

## 1. This project (PRESENT, from the repository)
- Code GPL-3.0-or-later; pinball content CC BY-SA 4.0; third-party material keeps its own licence
  (`docs/LICENSING.md`).
- `editor/licenze_progetto.gd` accepts for release: GPL-3.0-or-later, CC-BY-SA-4.0, CC-BY-4.0, CC0-1.0, OFL-1.1,
  MIT, Apache-2.0. It blocks CC-BY-NC, CC-BY-ND, proprietary and unknown; any other identifier is treated as unknown.
- Open legal points already listed in `docs/LICENSING.md`: nature of table files, AI-generated content, GPLv3
  installation information for sold machines, trademarks.

## 2. vbousquet/pinball-parts (VERIFIED)
https://github.com/vbousquet/pinball-parts – read at `2500f3b` (2025-03-10). Blender models of common pinball parts.

- Licence: **CC BY-SA 4.0** (`LICENSE.md`): commercial use allowed, credit and share-alike required.
- **Exception:** the node group "Thin Film Interference" is **CC BY-NC-SA 4.0** (no commercial use) and is present
  in most `.blend` files. Remove or replace it before using those materials. The readme treats renders as not
  licensed material: re-read that sentence before relying on it.
- Its Blender add-on is GPL v3 (only the thumbnails need it here).
- Files saved with Blender 3.4 to 4.3: use **4.3 or newer**.
- 433 asset objects; 571,855 triangles in the base meshes (before modifiers), counted with our own parser.

| File | Assets | Base triangles |
|---|---|---|
| Bulbs | 10 | 18,380 |
| Flashers | 9 | 34,227 |
| Bumpers | 29 | 157,044 (largest mesh `Body1.004`: 68,614) |
| Flippers | 25 | 52,357 |
| Inserts | 40 | 62,676 |
| Kickers | 11 | 10,330 |
| Lane Guides | 48 | 27,590 |
| Miscellaneous | 8 | 4,630 |
| Metal Posts | 34 | 13,797 |
| Plastic Posts | 105 | 80,826 |
| Screws | 73 | 70,456 |
| Switches | 41 | 38,568 |
| Materials | 0 | 974 |

- Quality tags are rare: 13 "Quality Measure", 11 "Quality Imprecise".
- Dimensions of flippers: `Flipper/References/Flipper Dimensions.xlsx`.
- Credits named by the project: Niwak, Visual Pinball X, Pinball Maker, Pruster & JettG_G, Flupper, Bord, BorgDog,
  Sixtoe, Tomate, Freezy, Eskar, ClakKent, Gedankekojote97.
- Some parts come from the VPX default table or Pinball Maker: **origin of each used part TO VERIFY**.
- Brands and patents are not covered by the licence; reference photos may belong to others.
- PROPOSAL: **pre-render chosen parts to 2D sprites** in Blender (top view, lamp off/on) instead of importing 3D;
  procedural materials do not export through glTF. Not tested.

## 3. Other asset sources
| Source | Licence | Commercial use | Status |
|---|---|---|---|
| https://polyhaven.com/license (HDRIs, textures, models) | CC0 for assets; site logos, renders and texts excluded | yes | VERIFIED |
| https://docs.ambientcg.com/license/ (materials) | CC0 1.0 | yes | VERIFIED |
| https://opengameart.org/node/115619 "Simple sprites for a 2D sample pinball" | shown as CC0 | yes if confirmed | TO VERIFY (search result only) |
| Pinball Maker files (pinballmakers.com) | per item | per item | TO VERIFY |
| Sketchfab | per item | only CC0 / CC BY / CC BY-SA items | TO VERIFY |
| CGTrader, Unity Asset Store | marketplace licences | use in a product may be allowed, **open redistribution of the files generally not** | excluded (sampled items; check terms) |
| MakerWorld items seen | Standard Digital File License, no redistribution | restricted | excluded |
| VPX assets, community tables, VPUniverse downloads | none or per author; brands | no | excluded unless written permission |

## 4. Software and code resources
| Resource | Licence seen | With GPL-3.0-or-later | Use allowed here |
|---|---|---|---|
| VPX files whose first line is `// license:GPLv3+` | GPL-3.0-or-later | yes | translate with credit (D-028) |
| VPX other files, incl. `src/scripts/*.vbs` | old MAME-like, non-commercial | **no** | never copy or translate |
| PinMAME, game ROMs | non-commercial / owned by makers | **no** | exclude |
| libwinevbs (Wine files) | LGPL-2.1-or-later | yes | possible; headers in `atl/`, `atlmfc/` TO VERIFY |
| vpx-js | GPL v2; most script files "or later" | only the "or later" files | file by file |
| Visual Pinball Engine | GPL-3.0-or-later (sampled headers) | yes | check the file used; parts derived from VPX keep their history |
| vbscript.rs | MIT | yes | reference or reuse with notice |
| Mission Pinball Framework | MIT | yes | ideas or reuse with notice |
| Godot Block Coding | MIT | yes | reference |
| Godot Engine, godot-cpp | MIT (godot-cpp TO VERIFY) | yes | godot-cpp not seen in `DEPENDENCY_LICENSES`: add after checking |

## 5. Licence compatibility
| Licence of the material | Can go into this project? | Commercial use | Note |
|---|---|---|---|
| CC0 1.0 | yes | yes | no patent grant |
| MIT / BSD | yes | yes | keep notices |
| Apache-2.0 | yes (GPL v3) | yes | keep notices |
| LGPL-2.1-or-later | yes | yes | editor release check does not list it |
| GPL-3.0-or-later | yes | yes | source must be offered |
| GPL-2.0-or-later | yes (used as v3) | yes | editor release check does not list it |
| GPL-2.0-only | **no** | – | incompatible with GPLv3 |
| CC BY 4.0 | yes | yes | credit |
| CC BY-SA 4.0 | yes for content; one-way compatible into GPLv3 | yes | share-alike, credit |
| CC BY-NC (any) | **no** | **no** | blocked |
| CC BY-ND (any) | **no** for modified art | – | blocked |
| Marketplace / "royalty free" | **no** in the public repository | per contract | |
| No licence stated | **no** | **no** | treat as all rights reserved |

Sources: https://www.gnu.org/licenses/license-list.html (read in part, 100,000 of 109,150 characters) and
https://creativecommons.org/share-your-work/licensing-considerations/compatible-licenses (CC BY-SA 4.0 declared
one-way compatible with GPLv3 on 8 October 2015).

## 6. To do before using any asset
1. Record source URL, version or commit, author, licence and date in `docs/licensing/` and in the table's licence
   registry.
2. Check that no manufacturer name, logo or copyrighted artwork is in the model or texture.
3. For pinball-parts: pick the parts, check each origin, remove the NC node group, render a small trial, compare
   with the current piece graphics.
4. Decide whether new ready-made content may be CC BY-SA 4.0 (share-alike for table makers who reuse it).
5. Legal advice before selling a machine or content.
