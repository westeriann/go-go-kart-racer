# Go Go Kart Racer!

An original 3D kart racer in the style of 2000–2004 console and PC arcade racers, made with
Godot 4.7 (GDScript, Compatibility renderer). Everything is generated in code: tracks,
karts, textures, music and sound. No asset files are needed.

See [docs/DESIGN.md](docs/DESIGN.md) for the research and how it shaped the design.

## Run it

Open the folder in the Godot 4.7 editor and press F5, or run from a terminal:

```
godot --path . 
```

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Accelerate | W / Up | A or RT |
| Brake / reverse | S / Down | X or LT |
| Steer | A D / Left Right | Left stick, D-pad |
| Hop / drift (hold while steering) | Space / Shift | RB |
| Trick (tap while airborne) | Space / Shift | RB |
| Use item | E / Ctrl | B or LB |
| Nitro | Q / F | Y |
| Pause | Esc / P | Start |
| Menu (paused or results) | M | Back |
| Next track (results) | N | Y |

## How to drive fast

- **Drift:** hold drift while steering. Sparks go blue, then orange, then pink.
  Release for a boost that gets longer with each colour.
- **Turbo start:** start holding accelerate during the "2". If you hold too early,
  the kart stalls.
- **Nitro:** fill the meter by drifting, near misses, slipstreaming behind a kart,
  bumping rivals and landing tricks, then spend it with Q.
- **Ramps:** tap drift in the air to spin. Land it for nitro and a boost. If you land
  mid-spin, you wipe out.
- **Items:** Turbo Soda (boost), Bottle Rocket (homes on the racer ahead), Gumball Trap
  (drop behind you), Bubble Shield (blocks one hit), Rocket Rush (long boost, only in the
  back half of the pack).

## The cast

| Racer | Look | Personality (also how the AI drives them) |
|---|---|---|
| Dash Diaz | Spiky hair, goggles | Brash trash-talker; all-rounder driving |
| Pip Pockets | Propeller cap, big head | Squeaky; fires items instantly |
| Bolt Brickman | Square head, flat-top, unibrow | Bully; steers into rivals to bump them |
| Zuzu Zoom | Ponytail and bow | Stylish; drifts every corner possible |
| Rusty Revs | Beanie, white beard | Grumpy veteran; patient with items |
| Mimi Marsh | Bunny-ear headband | Sweet and sneaky |
| Tango Tread | Afro and headphones | Laid-back; drifts a lot |
| Nova Nitro | Alien in a glass dome | Robotic one-liners |

Drivers blink, lean into turns, look into corners and glance at rivals beside them. They
pump a fist after hitting someone, shake a fist when overtaken, see stars when spun out,
open their mouths on big air, and cheer or slump at the finish. Each one has their own
gibberish voice pitch and one-liners shown in speech bubbles. Your racer's face appears
live in the bottom-left of the HUD.

## Callouts and the victory podium

Callouts such as NEAR MISS!, ULTRA DRIFT! and FINAL LAP! pop in letter by letter, each
letter with its own blip, then wobble and blow apart. Each callout plays a chord stab;
big ones also get rainbow letters, a whoosh, a boom and a cymbal.

After the race you go to a stadium with a cheering crowd for a drum roll. The top three
drop onto the podium one at a time, 3rd first, and each says a line. The winner gets a
fanfare, an air horn, confetti and fireworks. If you finish off the podium, your kart sulks
in front of it. The results board slides in when the ceremony ends. Press ENTER to skip the
ceremony.

## Menus, settings and your kart

The title screen shows the logo, a rotating tagline (driving tips, racer catchphrases and\njokes, typed out one at a time) and Race, Customize kart, How to play, Settings and Quit. Everything works
with keyboard, gamepad or mouse: up and down move the cursor, left and right change a value,
Enter confirms and Esc goes back.

- **Race:** pick a racer, a track and 1 to 5 laps. The screen shows the racer's stats, their
  catchphrase and a map of the track.
- **Customize kart:** pick a paint colour, trim colour and racing number (1 to 99) for your
  kart. The kart on the turntable updates as you change them, and rivals keep their own
  colours and numbers.
- **Settings:** master, music and effects volume, fullscreen, classic 480p rendering, laps,
  rival difficulty (Easy, Normal, Hard), driver chatter and camera shake. Changes save as you
  make them, to `user://settings.cfg`.
- **Pause** (Esc) has Resume, Restart race, Settings and Quit to menu.

The menus and HUD copy early-2000s console racers: slanted outlined plates, chunky italic
numbers, a bouncing arrow on whatever is selected, segmented volume bars, and panels that
swoosh in from the side.

## Pre-race intro

Before the countdown the camera flies over the track with its name card. Then it cuts to
each rival on the grid, from the front of the grid back. Each close-up has a TV-style
caption with the racer's name and number, and a comic speech balloon that types out their
catchphrase. Your racer comes last, then the camera swings down behind your kart for the
countdown. Press Enter to skip.

## Tests

```
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 --script res://tests/test_runner.gd
godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://tests/capture.gd
```

The test runner checks track geometry, item odds, drift and boost, lap counting, saving\nsettings, kart customization and the intro. It checks that every menu screen has something\nselected, fits the 480p screen and returns the cursor when you go back. It also runs a full\n1-lap AI race on each track.

Known issue: with the .NET build of Godot 4.7.2, the headless test runner sometimes crashes
while shutting down, after it has printed its `Results` line. The game itself exits cleanly.
Trust the `Results` line when the exit code is -1073741819 (0xC0000005). `capture.gd` writes screenshots to `shots/`.
