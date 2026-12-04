extends CanvasLayer
## Intro MUY retro al abrir el juego: pantalla de arranque tipo computador de los 90 (texto verde que
## se escribe solo, barra de carga), destello de "encendido de monitor CRT" y el título con colores
## de arcade, líneas de barrido y parpadeo. Cualquier tecla o clic la salta.
##
## Se lanza una sola vez por ejecución desde MainMenu:
##     preload("res://scripts/ui/Intro.gd").play_once(self)
## (No usa class_name a propósito: así no depende del caché de clases de Godot.)

const PATH := "res://scripts/ui/Intro.gd"

## Texto del arranque: [texto, segundo en que empieza a escribirse].
const BOOT_LINES: Array = [
	["ESIRF-OS  v1.0   (C) 1991", 0.5],
	["MEMORIA ............ 640K  OK", 1.5],
	["VIDEO .............. CGA   OK", 2.4],
	["SIRENAS ............ LISTAS", 3.3],
	["CARGANDO PATRIA MILAGRO...", 4.2],
]
const TYPE_SPEED: float = 30.0      # letras por segundo
const BAR_START: float = 4.9       # segundo en que empieza a llenarse la barra de carga
const BOOT_END: float = 7.0         # segundo en que termina el arranque y salta el destello
const TITLE_START: float = 7.5
const PROMPT_START: float = 9.5
const AUTO_END: float = 22.0        # si nadie toca nada, sigue sola al menú
const FADE_OUT: float = 0.45

const GREEN := Color(0.45, 1.0, 0.55)
## Colores del título (paleta de arcade).
const ARCADE: Array[Color] = [
	Color(1.0, 0.25, 0.20), Color(1.0, 0.65, 0.15), Color(1.0, 0.95, 0.25),
	Color(0.35, 1.0, 0.45), Color(0.30, 0.85, 1.0), Color(0.80, 0.45, 1.0),
]

static var _shown: bool = false

var _t: float = 0.0
var _closing: bool = false
var _skipped_to_title: bool = false
var _typed_chars: int = 0

var _bg: ColorRect
var _boot: Label
var _bar: Label
var _title_box: VBoxContainer
var _sub: Label
var _title: Label
var _prompt: Label
var _flash: ColorRect
var _crt: ColorRect
var _title_shown: bool = false


static func play_once(host: Node) -> void:
	if _shown:
		return
	_shown = true
	var intro: CanvasLayer = (load(PATH) as GDScript).new()
	host.get_tree().root.add_child.call_deferred(intro)


func _ready() -> void:
	layer = 200
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _make_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Courier New", "Consolas", "Lucida Console", "monospace"])
	font.font_weight = 700
	return font


func _build() -> void:
	var font := _make_font()
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP   # el menú de abajo no recibe clics
	add_child(root)

	_bg = ColorRect.new()
	_bg.color = Color(0.0, 0.02, 0.0, 1.0)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bg)

	# --- texto de arranque (arriba a la izquierda)
	var boot_box := VBoxContainer.new()
	boot_box.position = Vector2(64, 56)
	boot_box.add_theme_constant_override("separation", 6)
	root.add_child(boot_box)
	_boot = Label.new()
	_boot.add_theme_font_override("font", font)
	_boot.add_theme_font_size_override("font_size", 24)
	_boot.add_theme_color_override("font_color", GREEN)
	boot_box.add_child(_boot)
	_bar = Label.new()
	_bar.add_theme_font_override("font", font)
	_bar.add_theme_font_size_override("font_size", 24)
	_bar.add_theme_color_override("font_color", GREEN)
	boot_box.add_child(_bar)

	# --- título (centrado)
	_title_box = VBoxContainer.new()
	_title_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_box.add_theme_constant_override("separation", 10)
	_title_box.visible = false
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_title_box)
	_sub = _make_title_label(font, "BIENVENIDO A LA", 34, 5)
	_title = _make_title_label(font, "PATRIA MILAGRO", 88, 14)
	_prompt = _make_title_label(font, "- PRESIONA CUALQUIER TECLA -", 24, 5)
	_prompt.add_theme_color_override("font_color", Color(0.95, 0.95, 0.85))
	_prompt.visible = false
	_title_box.add_child(_sub)
	_title_box.add_child(_title)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 40)
	_title_box.add_child(gap)
	_title_box.add_child(_prompt)

	# --- destello de "encendido"
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)

	# --- monitor CRT: líneas de barrido, viñeta y parpadeo (todo en un shader)
	_crt = ColorRect.new()
	_crt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float time_s = 0.0;
void fragment() {
	vec2 uv = UV;
	float line = step(0.5, fract(FRAGCOORD.y / 3.0));           // línea oscura cada 3 px
	float roll = 0.5 + 0.5 * sin(uv.y * 5.0 - time_s * 1.6);    // banda lenta que sube
	float vig = smoothstep(0.95, 0.35, distance(uv, vec2(0.5)));  // esquinas oscuras
	float flick = 0.04 * sin(time_s * 60.0);
	float a = 0.22 * line + 0.05 * roll + (1.0 - vig) * 0.55 + flick * 0.5;
	COLOR = vec4(0.0, 0.0, 0.0, clamp(a, 0.0, 0.9));
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_crt.material = mat
	root.add_child(_crt)


func _make_title_label(font: Font, text: String, size: int, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 6)
	l.add_theme_constant_override("shadow_offset_y", 6)
	return l


func _process(delta: float) -> void:
	_t += delta
	(_crt.material as ShaderMaterial).set_shader_parameter("time_s", _t)
	if _closing:
		return
	if _t < BOOT_END:
		_update_boot()
	elif not _title_shown and _t >= TITLE_START:
		_show_title()
	elif not _title_shown:
		_update_flash()
	if _title_shown:
		_update_title()
	if _t >= AUTO_END:
		_close()


## Escribe el texto de arranque letra por letra (con un "bip" cada pocas letras) y llena la barra.
func _update_boot() -> void:
	var text := ""
	var chars := 0
	for line in BOOT_LINES:
		var started: float = line[1]
		if _t < started:
			break
		var n: int = mini(String(line[0]).length(), int((_t - started) * TYPE_SPEED))
		text += String(line[0]).substr(0, n) + "\n"
		chars += n
	_boot.text = text
	if chars > _typed_chars and chars % 3 == 0:
		AudioManager.play("click", -16.0, 0.1, 1.6)
	_typed_chars = chars
	# barra de carga durante la última línea
	var k: float = clampf((_t - BAR_START) / (BOOT_END - BAR_START - 0.2), 0.0, 1.0)
	if _t >= BAR_START:
		var filled: int = int(k * 24.0)
		_bar.text = "[%s%s] %3d%%" % ["#".repeat(filled), ".".repeat(24 - filled), int(k * 100.0)]


## Destello blanco entre el arranque y el título, como un monitor que se enciende.
func _update_flash() -> void:
	if _t < BOOT_END:
		return
	var k: float = clampf((_t - BOOT_END) / (TITLE_START - BOOT_END), 0.0, 1.0)
	_boot.visible = k < 0.25
	_bar.visible = k < 0.25
	_flash.color.a = sin(k * PI) * 0.9
	_bg.color = Color(0, 0, 0, 1) if k > 0.4 else _bg.color


func _show_title() -> void:
	_title_shown = true
	_boot.visible = false
	_bar.visible = false
	_flash.color.a = 0.0
	_bg.color = Color(0.02, 0.0, 0.06, 1.0)
	_title_box.visible = true
	AudioManager.play("event_start", -4.0, 0.0, 0.8)


func _update_title() -> void:
	var tt: float = _t - TITLE_START
	# primeros 0.6 s: el título "tiembla" y parpadea como una señal mala
	if tt < 0.6:
		_title_box.position.x = randf_range(-14.0, 14.0) * (1.0 - tt / 0.6)
		_title_box.modulate.a = 1.0 if randf() > 0.3 else 0.25
	else:
		_title_box.position.x = 0.0
		_title_box.modulate.a = 1.0
	# colores de arcade que giran por el título y el subtítulo
	var idx: int = int(_t * 7.0)
	_title.add_theme_color_override("font_color", ARCADE[idx % ARCADE.size()])
	_sub.add_theme_color_override("font_color", ARCADE[(idx + 3) % ARCADE.size()].lightened(0.2))
	# "presiona cualquier tecla" parpadea
	_prompt.visible = _t >= PROMPT_START and int(_t * 2.5) % 2 == 0


func _input(event: InputEvent) -> void:
	if _closing:
		get_viewport().set_input_as_handled()
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()   # esa tecla no llega al menú
	if not _title_shown and _t < TITLE_START and not _skipped_to_title:
		_skipped_to_title = true
		_t = TITLE_START      # salta el arranque y va directo al título
		_show_title()
	elif _t >= TITLE_START + 0.3:
		_close()


func _close() -> void:
	if _closing:
		return
	_closing = true
	AudioManager.play("pickup", -6.0, 0.0, 1.3)
	var tween := create_tween()
	tween.set_ignore_time_scale(true)
	tween.tween_property(_title_box, "modulate:a", 0.0, FADE_OUT)
	tween.parallel().tween_property(_bg, "color:a", 0.0, FADE_OUT)
	tween.parallel().tween_property(_crt, "modulate:a", 0.0, FADE_OUT)
	tween.tween_callback(queue_free)
