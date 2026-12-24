# Live account asset IDs (account 10580142461, place 95250976097809, uploaded 2026-12-13)

The game runs on this account. assets/blender/map1/asset_ids.md lists the old test account's copies.

| Name | Type | Asset ID |
|---|---|---|
| rug_dirt.png | Image | 111539409929047 |
| rug_clean.png | Image | 108209396474374 |
| rug | Model | 113683440508772 |
| stand_mat | Model | 139996597771785 |
| pile_stage1 | Model | 131457709151543 |
| pile_stage2 | Model | 108109167098508 |
| pile_stage3 | Model | 110725176531766 |
| pile_stage4 | Model | 100986106666559 |
| pile_stage5 | Model | 131117836135877 |
| carpet_roll | Model | 76888605479979 |
| vacuum_robot | Model | 77292276952912 |
| helper_rug | Model | 117987259816311 |
| floor_tile | Model | 104593576304678 |
| wall_segment | Model | 122563980834259 |
| wall_window | Model | 119845989407973 |
| plant_pot_1 | Model | 82197221096945 |
| plant_pot_2 | Model | 98358718061854 |
| shelf_bottles | Model | 114575675535153 |
| hose_reel | Model | 137217009504161 |
| bucket | Model | 107939341244874 |
| tree_outside | Model | 86846586464872 |
| toothbrush | Model | 78965992520857 |
| sponge | Model | 98837821163843 |
| premium_sponge | Model | 92809021431576 |
| scrub_brush | Model | 77351778880511 |
| carpet_cleaner | Model | 137590540638248 |
| pegboard | Model | 113039443786032 |
| dirt_shaggy.png | Image | 91110559599580 |
| foam.png | Image | 97178615853382 |

## Step HUD (assets/ui/steps, from docs/references/ui/steps_sheet.jpg) — 2026-12-14
| key | file | asset id |
|---|---|---|
| stepSpray | step_spray.png | 125093601718860 |
| stepScrub | step_scrub.png | 132146635592747 |
| stepSqueegee | step_squeegee.png | 80149655211542 |
| starFull | star_full.png | 127096700896302 |
| starEmpty | star_empty.png | 97570025161826 |
| missRing | miss_ring.png | 130736999532938 |

## Sounds — 2026-12-14
| key | source | asset id |
|---|---|---|
| unroll | Creator Store "sfx cloth whoosh" | 111061205266488 |
| scrubLoop | ElevenLabs assets/sfx/scrubLoop.mp3 | 71261684415507 |
| squeegee | ElevenLabs assets/sfx/squeegee.mp3 | 71217434080136 |
| stepDone | ElevenLabs assets/sfx/stepDone.mp3 | 91134332130801 |
| star | ElevenLabs assets/sfx/star.mp3 | 117702889121777 |
| rollUp | ElevenLabs assets/sfx/rollUp.mp3 | 103114768702334 |

## Step tools (assets/blender/tools) — 2026-12-14
| model | asset id | FootprintLength |
|---|---|---|
| spray_gun → Tools.sprayGun | 102959841382206 | 0.160 |
| squeegee → Tools.squeegee | 110947676562732 | 3.800 |

## Physics prototype textures — 2026-12-14
| key | file | asset id |
|---|---|---|
| images.carpetClean | assets/carpet/carpet_clean.png | 132423120594220 |
| images.dirtCrust | assets/carpet/dirt_crust.png | 99560252233915 |
| uiImages.stepShampoo | assets/ui/steps/step_shampoo.png | 135929894727816 |

## Sounds, Musik und Stimmen (ElevenLabs) — 2026-12-22
88 Dateien, IDs in `assets/sfx/ids.json` (key → asset id), im Spiel in `Config/Global.luau` (`sounds`) und `Config/Voices.luau`.
Ersetzt aus der Liste oben: unroll, rollUp. scrubLoop, squeegee, stepDone und star hat der Nutzer ausgesucht, sie bleiben.
Fertig gebaut, aber nicht hochgeladen (Kontingent 100 Audio-Uploads im Monat): lightsOn, kidsLaugh, carpetGlow.
Alle 254 Takes mit Prompt: `assets/sfx/takes`. Anderen Take nehmen: `tools/sfx/build_sounds.py` (Anleitung im Kopf der Datei).
