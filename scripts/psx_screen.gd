class_name PsxScreen
extends CanvasLayer
## Full-screen pass over the 3D view, under the HUD: big low-res pixels and a reduced
## colour depth with ordered (Bayer) dithering, the way early-2000s console frame
## buffers looked on a TV. Settings.retro_look picks the strength.

## [pixel grid, colour levels per channel, dither strength] per Settings.RETRO_LOOKS entry.
const LOOKS := [[Vector2(854, 480), 255.0, 0.0], [Vector2(854, 480), 47.0, 0.7], [Vector2(512, 288), 40.0, 0.8]]

var _rect: ColorRect
var _mat: ShaderMaterial
var _look := -1


func _ready() -> void:
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	var s := Shader.new()
	s.code = CODE
	_mat.shader = s
	_rect.material = _mat
	add_child(_rect)
	_sync()


func _process(_d: float) -> void:
	_sync()


func _sync() -> void:
	if Settings.retro_look == _look:
		return
	_look = Settings.retro_look
	var l: Array = LOOKS[clampi(_look, 0, LOOKS.size() - 1)]
	_rect.visible = _look > 0
	_mat.set_shader_parameter("res", l[0])
	_mat.set_shader_parameter("levels", l[1])
	_mat.set_shader_parameter("dither", l[2])


const CODE := """shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec2 res = vec2(427.0, 240.0);
uniform float levels = 31.0;
uniform float dither = 1.0;
const float BAYER[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};

void fragment() {
	vec2 cell = floor(SCREEN_UV * res);
	vec3 c = texture(screen_tex, (cell + 0.5) / res).rgb;
	int i = int(mod(cell.y, 4.0)) * 4 + int(mod(cell.x, 4.0));
	float b = (BAYER[i] + 0.5) / 16.0 - 0.5;
	c = floor(c * levels + 0.5 + b * dither) / levels;
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
"""
