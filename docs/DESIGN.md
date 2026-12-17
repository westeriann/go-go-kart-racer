# Pocket Rocket Rally: design notes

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
| 3 | Spline-built tracks (2), laps, sectors, timing | Built |
| 4 | 7 AI racers with racing lines, drifting, item use, rubber-banding | Built |
| 5 | Retro visual pass, HUD, minimap, generated music and SFX | Built |
| 6 | Items: Turbo Soda, Bottle Rocket, Gumball Trap, Bubble Shield, Rocket Rush | Built |
| 7 | Menus, racer select (4 racers with stats), track select, results | Built |
| next | Grand prix cups, time trial ghosts, split-screen, real 3D models and textures | Not started |

## Tuning reference

| Value | Number |
|---|---|
| Base top speed | 27 m/s × racer speed stat |
| Drift tiers (seconds held) | 0.55 / 1.15 / 1.9 |
| Drift boost length (seconds) | 0.45 / 0.85 / 1.3 |
| Turbo start window | start holding accelerate 0.45–1.3 s before GO |
| Too-early stall | holding for more than 2.2 s before GO |
| Rubber band | ±0.09 % of top speed per metre behind or ahead, clamped to 0.88–1.12 |
| Item weights at 1st → last | Soda 3 → 3, Rocket 1 → 4, Trap 4 → 1, Shield 2.5 → 1, Rush 0 → 3.5 |
