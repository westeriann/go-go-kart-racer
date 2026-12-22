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

## Build a Windows .exe

```
powershell -ExecutionPolicy Bypass -File tools/build_windows.ps1
```

This writes one self-contained `export/GoGoKartRacer.exe` (about 105 MB, game data embedded).
It needs the Godot 4.7.2 export templates (Editor > Manage Export Templates). The game is
pure GDScript, so the standard Windows template works even from the .NET editor build; the
script points the `Windows Desktop` preset at it for the export and then restores
`export_presets.cfg`. Pass `-Godot <path>` if `godot` is not on your PATH.

When the game runs, its settings, memory card and log are in
`%APPDATA%\Godot\app_userdata\Go Go Kart Racer!` (the log is `logs\godot.log`).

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

In 2 players, player 1 uses W A S D, Space (drift), E (item) and Q (nitro) or the first
gamepad. Player 2 uses the arrow keys, Shift (drift), Ctrl or Enter (item) and / or
numpad 0 (nitro), or the second gamepad.

## Game modes

Choose **Race** on the title screen, then a mode:

- **Grand Prix:** a cup of three races (six in the All-Star Cup). Points go 10, 8, 6, 5,
  4, 3, 2, 1. Standings show after each race, and the top three get gold, silver or bronze
  trophies on the podium at the end.
- **Single race:** any track, 1 to 5 laps, with weather, time of day and mirror mode.
- **Time trial:** you alone with three Turbo Sodas. Your best lap is saved, and next time a
  see-through ghost of your best run races with you.
- **Battle:** 2 minutes in the Battle Bowl arena. Hit rivals with items to score points.
- **2 players:** split screen, top and bottom, against six AI rivals.

Races, cups and battles run in one of four engine classes, picked on the setup screen:
**50cc** (the original pace), **100cc** (default, 1.25x), **150cc** (1.45x) and
**200cc** (1.7x). Acceleration, steering and rockets scale with the class. Time Trial always
runs 150cc so records and ghosts stay comparable.

Leave the title screen alone for 25 seconds and a demo race plays, like an arcade cabinet.
Press any button to return.

## Tracks

Each track has its own road surface, landmarks and set pieces, not just a new colour scheme.

| Track | Road | Set pieces |
|---|---|---|
| Sunset Shores | Asphalt | A wooden pier over the sea, a sandy patch that slows you, a lighthouse with a sweeping beam, a shipwreck |
| Moonlit Gorge | Packed dirt | A plank and rope bridge over a glowing gorge, a cave lit by glowing mushrooms, a huge moon |
| Frostbite Pass | Packed snow | Ice patches where the kart slides, an ice tunnel with icicles, an ice palace, rolling snowballs |
| Candy Canyon | Candy stripes | Gumdrops on the road that bounce you, a chocolate river under a wafer bridge, a caramel patch that slows you, conveyor belts that push you sideways, a giant cake |
| Neon Overdrive | Glowing grid | Boost arches you drive through, a neon tunnel, an advertising blimp, a train that crosses the road |
| Spooky Funhouse | Cobblestones | A tunnel through a haunted house with flickering lamps, a mud patch, ghosts that drift across the road, a ferris wheel, a green moon |
| Battle Bowl | | A round arena for Battle mode |

**Shortcuts:** every race track has one risky lane through a gap in the wall, on the inside
of a big bend. It is shorter than the road but narrow and full of obstacles, so it pays off
most if you carry a boost or nitro through it. The minimap shows it as a dashed yellow line,
and the AI takes it now and then, more often when it has a boost to spend.

| Track | Shortcut |
|---|---|
| Sunset Shores | Palm Grove: a sand path between palms and tiki torches |
| Moonlit Gorge | Old Mine: a dirt track under timber mine frames and lanterns |
| Frostbite Pass | Frozen Lake: slippery ice between snowbanks, past a fishing hut |
| Candy Canyon | Gumdrop Alley: a wafer path with gumdrops that bounce you |
| Neon Overdrive | Service Lane: a glowing grid under hologram hoops and server racks |
| Spooky Funhouse | Graveyard Path: cobbles past gravestones and flickering lanterns |

**Weather and time:** each track has its own default, or pick clear, rain, fog or snow, and
day, dusk or night. In fog, the fog rolls in as the race goes on.

## Unlocks and the memory card

Progress saves to `user://memcard.cfg` behind an old-style memory card screen ("Saving...
do not remove the memory card"). The Records screen shows trophies and best laps.

| Unlock | How |
|---|---|
| King Krank (racer) | Win a trophy in the Rocket Cup |
| Pixel Unit-7 (racer) | Win a trophy in the Comet Cup |
| All-Star Cup and Mirror mode | Win trophies in the Rocket and Comet Cups |
| Gold Leaf paint | Win gold in any cup |
| Prism paint | Win gold in the All-Star Cup |
| Ruby Flake paint | Earn 3 challenge stars |
| Gus Gearbox (racer) | Earn 9 challenge stars |
| Superstar paint | Earn all 18 challenge stars |

## Challenges

Every track has three challenges, shown on the Challenges screen from the title menu. Each
one earns a star the first time you clear it, and stars unlock the last three extras above.
They count in single-player races and Grand Prix races of 3 or more laps; the lap-time
challenges count in Time Trial. The race setup screen shows how many stars you have on the
chosen track, and the results screen calls out each challenge you clear.

Challenges include taking the shortcut every lap and finishing top 3, holding one drift for
3 or 4 seconds, landing ramp tricks, bouncing off gumdrops, flying through boost hoops,
finishing without a spin-out, winning without using an item, winning at 150cc or 200cc, and
beating a lap time in Time Trial.

## How to drive fast

- **Drift:** hold drift and steer into a corner to start sliding. The slide follows the bend
  by itself; steer into the corner to hug the inside or out of it to run wide, and it eases
  you back if you are about to slide into a wall. You keep your speed. Sparks go blue,
  then orange, then pink, faster the more you work the stick. Release for a boost that gets
  longer with each colour.
- **Turbo start:** start holding accelerate during the "2". If you hold too early,
  the kart stalls.
- **Nitro:** fill the meter by drifting, near misses, slipstreaming behind a kart,
  bumping rivals and landing tricks, then spend it with Q.
- **Ramps:** tap drift in the air to spin. Land it for nitro and a boost. If you land
  mid-spin, you wipe out.
- **Items:** Turbo Soda (boost), Bottle Rocket (homes on the racer ahead), Gumball Trap
  (drop behind you), Bubble Shield (blocks one hit), Rocket Rush (long boost, only in the
  back half of the pack), Homing Comet (chases down the leader), Decoy Box (a trap that looks
  like an item box), Shrink Zap (shrinks everyone ahead of you) and Ink Splat (splats ink over
  the screens of everyone ahead).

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

Three more racers are hidden: King Krank, Pixel Unit-7 and Gus Gearbox, a mechanic in a
backwards cap with goggles who goes for the shortcut more than anyone.

Drivers blink, lean into turns, look into corners and glance at rivals beside them. They
pump a fist after hitting someone, shake a fist when overtaken, see stars when spun out,
open their mouths on big air, and cheer or slump at the finish. Each one has their own
gibberish voice pitch and one-liners shown in speech bubbles. Your racer's face appears
live above the speedometer.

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

The title screen shows the logo, a tagline ticker (driving tips, racer catchphrases and
jokes, typed out one at a time; long lines pause, then roll left until their end is in view, so a line can be any length) and Race, Customize kart, Records, How to play, Settings and
Quit. Everything works
with keyboard, gamepad or mouse: up and down move the cursor, left and right change a value,
Enter confirms and Esc goes back.

- **Race:** pick a racer, a track, an engine class and 1 to 5 laps. The screen shows the racer's stats, their
  catchphrase and a map of the track.
- **Customize kart:** pick a paint colour, trim colour and racing number (1 to 99) for your
  kart. The kart on the turntable updates as you change them, and rivals keep their own
  colours and numbers.
- **Settings:** master, music and effects volume, announcer voice (Male, Female or Off), fullscreen, a **Pixelation** slider
  (0% is no filter, 50% the standard look of 288p pixels, fewer colours and dithering, 100% the
  chunkiest), **Units** (Metric km/h or Imperial mph for the speedometer), laps,
  rival difficulty (Easy, Normal, Hard), driver chatter, camera shake and gamepad vibration. Changes save as you
  make them, to `user://settings.cfg`.
- **Pause** (Esc) has Resume, Restart race, Settings and Quit to menu.

The menus copy the front ends of early-2000s console racers: bolted blue enamel panels with
chrome rims, glossy buttons, a racing tyre that rolls beside whatever is selected, and your
kart on a turntable in a garage. In a race, a speedometer shows your speed with the nitro tank
round its edge and your drift charge inside it, and your item sits inside a tyre at the top.
Button prompts switch between keyboard and gamepad depending on which you used last.

## Pre-race intro

Before the countdown the camera flies over the track with its name card. Then it cuts to
each rival on the grid, from the front of the grid back. Each close-up has a TV-style
caption with the racer's name and number, and a comic speech balloon that types out their
catchphrase. Your racer comes last, then the camera swings down behind your kart for the
countdown. Press Enter to skip.

## Announcer

A booming fighting-game style announcer calls the race: "Round 2" before each Grand Prix race,
"Ready?" before other races, the 3-2-1-GO count, "Final round" on the last lap, "You win",
"Congratulations" or "You lose" at the finish, "Hurry up" and "Time over" in Battle, "New
high score" for a time-trial record, plus "Power up", "Look out" and "Target destroyed" in
the action. The music dips while it talks.

The lines are Kenney's [Voiceover Pack](https://kenney.nl/assets/voiceover-pack) (CC0,
`audio/announcer/`). They run through an effects chain on their own audio bus: pitched down,
lows boosted, compressed with a little grit, a two-tap slapback echo and a big hall reverb.
Pick **Male** (default), **Female** or **Off** under Settings > Announcer.

## Tests

```
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 --script res://tests/test_runner.gd
bash tools/run_tests.sh <godot>      # the same tests in five parallel parts, under a minute
godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://tests/capture.gd
```

The test runner checks track geometry, item odds, drift and boost, lap counting, saving
settings, kart customization and the intro. It checks that every menu screen has something
selected, fits the 480p screen and returns the cursor when you go back. It covers each
track's set pieces and surfaces, the save file and unlocks, the new items, split screen, the
demo, time trial ghosts, battle scoring and a whole Grand Prix. It checks that every shortcut
leaves the road through a wall gap and that AI karts can drive it lap after lap, and it checks
the challenge rules, stars and star unlocks. A simulated keyboard player drifts round the
corners and gets thrown into pile-ups, to check that drifts stay off the walls and that
crashes never leave a kart stuck, overlapping another or behind a wall. It also runs a full AI race on each track at
100cc and 200cc.

Known issue: with the .NET build of Godot 4.7.2, the headless test runner sometimes crashes
while shutting down, after it has printed its `Results` line. The game itself exits cleanly.
Trust the `Results` line when the exit code is -1073741819 (0xC0000005). `capture.gd` writes screenshots to `shots/`.
