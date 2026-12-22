# Go Go Kart Racer!: design notes

An original 3D kart racer that plays and looks like a 2000–2004 console or PC arcade racer.
No characters, names, tracks or items are taken from existing games. The research below
informed the *mechanics* and *presentation*, and everything in the game is new.

## Research: what defined 2000–2004 racing and arcade games

| Era reference (genre) | What made it feel the way it did | What we took (as a mechanic, not content) |
|---|---|---|
| Kart racers of 2003 (e.g. Crash Nitro Kart; Mario Kart: Double Dash!!) | Hop into a power slide; exhaust and spark colour tells you when a boost is ready; charge more by holding the slide; boost on release. Jumps reward hang time. | **Tiered drift boost** (blue → orange → pink sparks), **hop-drift** on one button, **big-air landing boost**. |
| Kart racers (item design) | Items weighted by race position so trailing players get stronger tools; a turbo start at the countdown. | **Position-weighted item roulette**, **turbo start** timing window, **too-early stall**. |
| Burnout 2 (2002) / Burnout 3: Takedown (2004) | The boost meter fills only from risky driving: near misses, drafting, aggression. It pushes players to take risks. | **Nitro meter** filled by near misses, slipstreaming, bumps, drifting and tricks; spend it any time. |
| SSX Tricky (2001) | "Tricks equal boost": airborne tricks fill a meter you then spend. | **Air tricks**: tap drift while airborne to spin; land it for nitro and a boost, bail if you land mid-spin. |
| PC arcade and combat racers (Re-Volt 1999, Mashed / FlatOut 2004) | Physical bumping, weight classes, chaos. | **Kart weight** stat decides who gets shoved in bumps. |
| Era presentation (PS2 / GameCube / Xbox) | 480p, low-poly models, small bilinear-filtered textures, per-vertex lighting, distance fog hiding the draw distance, heavy bloom, blob shadows, chunky bubbly HUD fonts, a minimap, upbeat looping music. | 854×480 internal resolution, per-vertex shaded materials, 16–64 px generated textures, fog, glow, blob shadows, bold outlined HUD, minimap, generated chip-style music. |

Sources:
- Crash Nitro Kart overview and controls: https://crashbandicoot.fandom.com/wiki/Crash_Nitro_Kart
- Power slide turbo timing (exhaust colour cue, up to three boosts per slide, hang-time turbo): https://www.pushsquare.com/news/2019/07/guide_ctr_nitro-fueled_-_how_to_boost and https://www.gamesatlas.com/crash-team-racing/features/crash-team-racing-nitro-fueled-controls-gameplay-tips-tricks
- Burnout 2 boost meter refilled only by reckless driving: https://www.gamespot.com/reviews/burnout-2-point-of-impact-review/1900-2882100/
- Burnout 3 takedowns and the era's arcade racers: https://www.operationsports.com/every-burnout-fan-should-try-this-ps2-racer-when-the-series-was-at-its-peak and https://www.gamesradar.com/uk/history-of-burnout-series-retrospective
- SSX Tricky "tricks equal boost" and the Uber trick meter: https://giantbomb.com/wiki/Concepts/Uber_Trick_System and https://www.gamespot.com/articles/ssx-tricky-updated-preview/1100-2809577
- PC kart and combat racers 2000–2004: https://Www.Wikipedia.org/wiki/Car_combat and https://www.gamepressure.com/games/pc/kart-racing/22
- Making a game look like a PS2 title (low poly, small textures, baked or vertex lighting, fog): https://discussions.unity.com/t/making-a-game-look-like-a-ps2-title/917427
- Per-vertex shading for an early-PS2 look in Godot: https://forum.godotengine.org/t/sun-world-environment-and-per-vertex-shading/136980

## Pillars

1. **Drift is the skill.** Every corner is a chance to bank a boost.
2. **Risk refuels you.** Near misses, drafting, bumps and tricks fill the nitro meter.
3. **Always a comeback.** Items and gentle rubber-banding keep the pack close.
4. **Looks like 2002.** Chunky, bright, foggy and bloomy, and it runs at 480p.

## Milestones

| # | Milestone | Status |
|---|---|---|
| 1 | Kart drives, chase camera | Built |
| 2 | Hop-drift with three spark tiers, boosts, nitro, air tricks | Built |
| 3 | Spline-built tracks, laps, sectors, timing | Built |
| 4 | 7 AI racers with racing lines, drifting, item use, rubber-banding | Built |
| 5 | Retro visual pass, HUD, minimap, generated music and SFX | Built |
| 6 | Items: Turbo Soda, Bottle Rocket, Gumball Trap, Bubble Shield, Rocket Rush | Built |
| 7 | Menus, racer select with stats, track select, results | Built |
| 8 | Grand Prix cups, Time Trial ghosts, Battle, 2-player split screen, unlocks | Built |
| 9 | Six tracks with their own set pieces, weather, announcer | Built |
| 10 | Speed classes, shortcuts, challenges, Windows build | Built |
| 11 | Polish pass: own kart per racer, new graphics, sound, UI and feel | Built |
| next | Adventure hub, replays with TV cameras, garage parts that change stats | Ideas |

## Tuning reference

| Value | Number |
|---|---|
| Base top speed | 27 m/s × racer speed stat |
| Drift tiers (seconds held) | 0.6 / 1.25 / 2.0 |
| Drift boost length (seconds) | 0.6 / 1.0 / 1.55 |
| Drift radius | follows the road, 15–110 m; the stick tightens or widens it (`Kart.DRIFT_IN`, `DRIFT_OUT`) |
| Kart footprint | capsule, 0.85 m radius, 3.2 m long (`Kart.RADIUS`, `HALF_LEN`) |
| Safe time after a hit | 1.5 s (`Kart.GRACE`) |
| Turbo start window | start holding accelerate 0.45–1.3 s before GO |
| Too-early stall | holding for more than 2.2 s before GO |
| Rubber band | ±0.09 % of top speed per metre behind or ahead, clamped to 0.88–1.12 |
| Item weights at 1st → last | Soda 3 → 3, Rocket 1 → 4, Trap 4 → 1, Shield 2.5 → 1, Rush 0 → 3.5 |

## Expansion: modes, tracks and the PS1/PS2 look

- **Modes from the era:** Grand Prix cups with points and trophies (every kart racer of
  2000–2004), Time Trial with a ghost of your best run, an item Battle arena, 2-player split
  screen, and an attract-mode demo on the title screen.
- **Unlocks and the memory card:** winning cups unlocks hidden racers, paints, the All-Star
  Cup and mirror mode. Saving shows an old memory card screen.
- **Tracks with their own identity:** each track gets one landmark you can see from far away
  (lighthouse, moon, ice palace, cake, blimp, ferris wheel), a set piece you drive through
  (pier, rope bridge, mushroom cave, ice tunnel, wafer bridge, neon tunnel, haunted house),
  its own road surface, and something that changes how you drive (sand, ice, gumdrop
  bumpers, caramel, boost arches, mud, conveyor belts, snowballs, a train, ghosts). The set
  pieces are listed per track in `GameData.TRACKS[...]["features"]` and built by
  `TrackFeatures`.
- **The PS1/PS2 look:** per-vertex lighting, tiny nearest-filtered textures with mipmaps,
  low internal resolution, 15-bit-style colour with ordered dithering, and fog. Vertex
  snapping and affine texture mapping are still in the shader but set to 0 in every preset.
  In play testing they made textures crawl as you drove past, which felt wrong rather than
  nostalgic.
- **Announcer:** Kenney's Voiceover Pack (CC0), chosen from a shortlist. A fighting-game
  style chain (pitch down, low boost, compression, slapback echo, hall reverb) gives it the
  arena boom of that era's announcers. GP races open with "Round N".
## Polish pass: graphics, sound and UI

- **Land and sky:** each track sits on a vertex-coloured terrain grid (`Terrain`) that always
  stays under the road, below a painted sky with clouds, sun, stars and far ridges
  (`PaintedSky`). Plants are cut-out cards and low-poly crowns (`Foliage`), as on PS2.
- **Paint:** shiny materials reflect a fake sky, the cheap environment-map trick of the era.
- **Sprites, not physics:** flames, smoke, sparks and dust are 16x16 sprites (`Fx`).
- **Sound is pre-rendered.** Music and effects used to be synthesised while racing, which
  caused hitches. `tools/bake_audio.mjs` renders them and `tools/pack_audio.gd` packs them.
- **UI:** bolted blue enamel with chrome rims, glossy capsules, painted lettering, and a
  rolling tyre as the cursor (`Metal`, `UI`). Yellow is always the selection and red the
  screen's main action. The earlier UI is kept on the `ui-classic` branch.
