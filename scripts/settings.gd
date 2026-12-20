class_name Settings
extends RefCounted
## Player settings and kart customization, saved to user://settings.cfg.
## Static so menus, the race and tests can all read it without an autoload.

## Where settings live. Tests point this elsewhere.
static var path := "user://settings.cfg"
const DIFFICULTIES := ["Easy", "Normal", "Hard"]
## Retro look: Off, Soft (480p, light dither) or Crunchy (288p pixels, 15-bit colour).
## [vertex snap, affine amount] for each. Both stay at 0: wobbling vertices and swimming
## textures made the road crawl as you drove, so the look comes from resolution,
## colour depth, dither and tiny textures instead.
const RETRO_LOOKS := ["Off", "Soft", "Crunchy"]
## Race announcer voice (Kenney Voiceover Pack through a fighting-game style reverb chain).
const ANNOUNCERS := ["Male", "Female", "Off"]
const RETRO_SHADER := [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0]]
## AI pace per difficulty: [min skill, max skill, rubber-band strength]
const DIFFICULTY_PACE := [[0.86, 0.9, 0.6], [0.95, 1.0, 1.0], [1.0, 1.04, 1.25]]

## Paint jobs for the customizer. "Factory" keeps the racer's own colours.
const PAINTS := [
	["Factory", Color(0, 0, 0, 0)],
	["Cherry", Color(0.86, 0.12, 0.16)],
	["Tangerine", Color(1.0, 0.5, 0.1)],
	["Lemon", Color(1.0, 0.86, 0.15)],
	["Lime", Color(0.45, 0.85, 0.2)],
	["Lagoon", Color(0.1, 0.72, 0.75)],
	["Cobalt", Color(0.15, 0.35, 0.9)],
	["Grape", Color(0.5, 0.25, 0.8)],
	["Bubblegum", Color(1.0, 0.45, 0.72)],
	["Chrome", Color(0.78, 0.8, 0.84)],
	["Midnight", Color(0.12, 0.13, 0.2)],
	["Gold leaf", Color(1.0, 0.76, 0.18), "paint_gold"],
	["Prism", Color(0.75, 0.45, 1.0), "paint_prism"],
]
const TRIMS := [
	["Factory", Color(0, 0, 0, 0)],
	["White", Color(0.95, 0.95, 0.95)],
	["Black", Color(0.1, 0.1, 0.12)],
	["Gold", Color(1.0, 0.78, 0.2)],
	["Silver", Color(0.75, 0.77, 0.82)],
	["Hot pink", Color(1.0, 0.3, 0.65)],
	["Cyan", Color(0.3, 0.9, 1.0)],
]

static var master := 80
static var music := 70
static var effects := 90
static var laps := 3
static var difficulty := 1
static var chatter := true
static var announcer := 0
static var shake := true
static var fullscreen := false
static var classic_480p := true
static var retro_look := 2
static var racer := 0
static var track := 0
static var paint := 0
static var trim := 0
static var number := 7
static var _loaded := false


static func ensure_loaded() -> void:
	if not _loaded:
		load_file()


static func load_file() -> void:
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	master = cfg.get_value("audio", "master", master)
	music = cfg.get_value("audio", "music", music)
	effects = cfg.get_value("audio", "effects", effects)
	laps = clampi(cfg.get_value("race", "laps", laps), 1, 5)
	difficulty = clampi(cfg.get_value("race", "difficulty", difficulty), 0, 2)
	chatter = cfg.get_value("race", "chatter", chatter)
	announcer = clampi(cfg.get_value("audio", "announcer", announcer), 0, ANNOUNCERS.size() - 1)
	shake = cfg.get_value("race", "shake", shake)
	fullscreen = cfg.get_value("display", "fullscreen", fullscreen)
	classic_480p = cfg.get_value("display", "classic_480p", classic_480p)
	retro_look = clampi(cfg.get_value("display", "retro_look", retro_look), 0, RETRO_LOOKS.size() - 1)
	racer = clampi(cfg.get_value("kart", "racer", racer), 0, GameData.RACERS.size() - 1)
	track = clampi(cfg.get_value("kart", "track", track), 0, GameData.TRACKS.size() - 1)
	paint = clampi(cfg.get_value("kart", "paint", paint), 0, PAINTS.size() - 1)
	trim = clampi(cfg.get_value("kart", "trim", trim), 0, TRIMS.size() - 1)
	number = clampi(cfg.get_value("kart", "number", number), 1, 99)


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master)
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "effects", effects)
	cfg.set_value("race", "laps", laps)
	cfg.set_value("race", "difficulty", difficulty)
	cfg.set_value("race", "chatter", chatter)
	cfg.set_value("audio", "announcer", announcer)
	cfg.set_value("race", "shake", shake)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "classic_480p", classic_480p)
	cfg.set_value("display", "retro_look", retro_look)
	cfg.set_value("kart", "racer", racer)
	cfg.set_value("kart", "track", track)
	cfg.set_value("kart", "paint", paint)
	cfg.set_value("kart", "trim", trim)
	cfg.set_value("kart", "number", number)
	cfg.save(path)


## Push audio and display settings to the engine.
static func apply() -> void:
	Sfx.set_value("master", master / 100.0)
	Sfx.set_value("music_vol", 0.55 * music / 100.0)
	Sfx.set_value("sfx_vol", effects / 100.0)
	RenderingServer.global_shader_parameter_set("psx_snap", RETRO_SHADER[retro_look][0])
	RenderingServer.global_shader_parameter_set("psx_affine", RETRO_SHADER[retro_look][1])
	if DisplayServer.get_name() == "headless":
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		# Classic: render at 854x480 and scale up. Sharp: render at the window's size.
		tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT if classic_480p else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS


## The racer dictionary for the player, with their paint job and number applied.
static func player_racer(index: int) -> Dictionary:
	var d: Dictionary = GameData.RACERS[index].duplicate()
	if paint > 0:
		d["paint"] = PAINTS[paint][1]
	if trim > 0:
		d["trim"] = TRIMS[trim][1]
	d["number"] = number
	return d


static func ai_pace() -> Array:
	return DIFFICULTY_PACE[difficulty]
