extends Control
## Menú principal - "Llanganates: El Secreto de Rumiñahui"
## Escena: res://scenes/main_menu.tscn   (ver árbol de nodos en la guía)
## Requiere nodos con "Unique Name in Owner" (%).

const INTRO_SCENE := "res://scenes/intro_contexto.tscn"
const BG_PATH := "res://assets/menu/fondo_llanganates.png"   # tu ilustración (opcional)
const FADE_TIME := 0.8
const POPUP_FADE := 0.25

# Shader de neblina: ruido seamless que se desplaza lentamente.
const FOG_SHADER := """
shader_type canvas_item;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec2 speed = vec2(0.02, 0.0);
uniform vec2 tiling = vec2(2.0, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.5;
uniform vec4 fog_color : source_color = vec4(0.85, 0.9, 0.95, 1.0);
void fragment() {
	vec2 uv = UV * tiling + TIME * speed;
	float n1 = texture(noise_tex, uv).r;
	float n2 = texture(noise_tex, uv * 1.7 + vec2(-TIME * speed.x * 0.6, 0.3)).r;
	float f = smoothstep(0.40, 0.85, (n1 + n2) * 0.5);
	float lower = mix(0.5, 1.0, UV.y); // más densa abajo
	COLOR = vec4(fog_color.rgb, f * density * lower);
}
"""

const TEXTO_ESCUADRON := """[b][color=#e0b43c]EL ESCUADRÓN[/color][/b]
Tres hombres y mujeres de confianza escoltan al general Rumiñahui. Si él cae, la misión fracasa.

[b][color=#e0b43c]GUERRERO — El Escudo[/color][/b]
Tanque del grupo. Su habilidad [b]Proteger[/b] le permite recibir los golpes dirigidos a Rumiñahui. Alta vida y defensa, ataque cuerpo a cuerpo.

[b][color=#e0b43c]YACHAK — El Chamán[/color][/b]
Sanador del escuadrón. Cura aliados y convoca la [b]Neblina[/b] sagrada: reduce la puntería de los enemigos durante varios turnos.

[b][color=#e0b43c]HONDERO — La Piedra Certera[/color][/b]
Ataque a distancia. Frágil de cerca, pero castiga a los enemigos desde la retaguardia.

[b][color=#e0b43c]REGLAS BÁSICAS[/color][/b]
• El combate es por turnos: elige la acción de cada personaje.
• [b]Protege a Rumiñahui[/b]: si su vida llega a cero, la historia termina.
• Tus decisiones en el camino cambian el destino: existen [b]3 finales[/b] distintos.
"""

const TEXTO_CREDITOS := """[b][color=#e0b43c]LLANGANATES: EL SECRETO DE RUMIÑAHUI[/color][/b]

[b]Equipo de desarrollo[/b]
• Programación: [Nombre]
• Diseño y guion: [Nombre]
• Arte: [Nombre]
• Música y sonido: [Nombre]

[b]Atribución de imágenes[/b]
• Fondo del menú: [Autor / Fuente / Licencia]
• Imágenes históricas de la introducción: ver créditos en cada diapositiva.
• Fuente tipográfica: [Nombre / Licencia]

[b]Agradecimientos[/b]
[Profesor, institución, testers...]
"""

@onready var background: TextureRect = %Background
@onready var fog_back: ColorRect = %FogBack
@onready var fog_front: ColorRect = %FogFront
@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var btn_iniciar: Button = %BtnIniciar
@onready var btn_escuadron: Button = %BtnEscuadron
@onready var btn_creditos: Button = %BtnCreditos
@onready var btn_salir: Button = %BtnSalir
@onready var popup_escuadron: Control = %PopupEscuadron
@onready var popup_creditos: Control = %PopupCreditos
@onready var panel_escuadron: PanelContainer = %PanelEscuadron
@onready var panel_creditos: PanelContainer = %PanelCreditos
@onready var titulo_escuadron: Label = %TituloEscuadron
@onready var titulo_creditos: Label = %TituloCreditos
@onready var texto_escuadron: RichTextLabel = %TextoEscuadron
@onready var texto_creditos: RichTextLabel = %TextoCreditos
@onready var btn_cerrar_escuadron: Button = %BtnCerrarEscuadron
@onready var btn_cerrar_creditos: Button = %BtnCerrarCreditos
@onready var fade_rect: ColorRect = %FadeRect

var _busy := false
var _open_popup: Control = null
var _popup_tween: Tween


func _ready() -> void:
	_setup_background()
	_setup_fog(fog_back, Vector2(0.010, 0.0), Vector2(2.0, 1.0), 0.55, 11)
	_setup_fog(fog_front, Vector2(-0.018, 0.002), Vector2(3.0, 1.5), 0.35, 42)
	_setup_styles()

	texto_escuadron.text = TEXTO_ESCUADRON
	texto_creditos.text = TEXTO_CREDITOS

	btn_iniciar.pressed.connect(_on_iniciar)
	btn_escuadron.pressed.connect(func(): _show_popup(popup_escuadron, btn_cerrar_escuadron))
	btn_creditos.pressed.connect(func(): _show_popup(popup_creditos, btn_cerrar_creditos))
	btn_salir.pressed.connect(func(): get_tree().quit())
	btn_cerrar_escuadron.pressed.connect(_close_popup)
	btn_cerrar_creditos.pressed.connect(_close_popup)

	popup_escuadron.hide()
	popup_creditos.hide()

	# Entrada: fade desde negro
	fade_rect.color = Color(0, 0, 0, 1)
	create_tween().tween_property(fade_rect, "color:a", 0.0, FADE_TIME)
	btn_iniciar.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _open_popup:
		_close_popup()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- Visual

func _setup_background() -> void:
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists(BG_PATH):
		background.texture = load(BG_PATH)
		# background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # si es pixel art
	else:
		# Fallback: degradado de cielo andino hasta tierra, para probar sin arte.
		var g := Gradient.new()
		g.colors = PackedColorArray([Color("1f2a38"), Color("6d8190"), Color("b7a98a"), Color("3a3027")])
		g.offsets = PackedFloat32Array([0.0, 0.45, 0.75, 1.0])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0.5, 0.0)
		gt.fill_to = Vector2(0.5, 1.0)
		gt.width = 16
		gt.height = 256
		background.texture = gt


func _setup_fog(rect: ColorRect, speed: Vector2, tiling: Vector2, density: float, noise_seed: int) -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.seed = noise_seed
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.width = 512
	tex.height = 256
	var sh := Shader.new()
	sh.code = FOG_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("noise_tex", tex)
	mat.set_shader_parameter("speed", speed)
	mat.set_shader_parameter("tiling", tiling)
	mat.set_shader_parameter("density", density)
	mat.set_shader_parameter("fog_color", Color(0.86, 0.90, 0.95))
	rect.color = Color.WHITE
	rect.material = mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _setup_styles() -> void:
	RpgTheme.apply_title(title_label, 72, RpgTheme.COL_GOLD)
	RpgTheme.apply_title(subtitle_label, 30, RpgTheme.COL_TEXT)
	for b: Button in [btn_iniciar, btn_escuadron, btn_creditos, btn_salir]:
		RpgTheme.apply_button(b, 24)
		b.custom_minimum_size = Vector2(380, 58)
	for b: Button in [btn_cerrar_escuadron, btn_cerrar_creditos]:
		RpgTheme.apply_button(b, 20)
		b.custom_minimum_size = Vector2(200, 48)
	RpgTheme.apply_panel(panel_escuadron)
	RpgTheme.apply_panel(panel_creditos)
	RpgTheme.apply_title(titulo_escuadron, 32)
	RpgTheme.apply_title(titulo_creditos, 32)
	RpgTheme.apply_body_text(texto_escuadron, 20)
	RpgTheme.apply_body_text(texto_creditos, 20)


# ---------------------------------------------------------------- Popups

func _show_popup(popup: Control, focus_btn: Button) -> void:
	if _busy:
		return
	_open_popup = popup
	popup.modulate.a = 0.0
	popup.show()
	if _popup_tween:
		_popup_tween.kill()
	_popup_tween = create_tween()
	_popup_tween.tween_property(popup, "modulate:a", 1.0, POPUP_FADE)
	focus_btn.grab_focus()


func _close_popup() -> void:
	if _open_popup == null:
		return
	var p := _open_popup
	_open_popup = null
	if _popup_tween:
		_popup_tween.kill()
	_popup_tween = create_tween()
	_popup_tween.tween_property(p, "modulate:a", 0.0, POPUP_FADE)
	_popup_tween.tween_callback(p.hide)
	btn_iniciar.grab_focus()


# ---------------------------------------------------------------- Navegación

func _on_iniciar() -> void:
	if _busy:
		return
	_busy = true
	for b: Button in [btn_iniciar, btn_escuadron, btn_creditos, btn_salir]:
		b.disabled = true
	var t := create_tween()
	t.tween_property(fade_rect, "color:a", 1.0, FADE_TIME)
	await t.finished
	if ResourceLoader.exists(INTRO_SCENE):
		get_tree().change_scene_to_file(INTRO_SCENE)
	else:
		push_error("No existe la escena: " + INTRO_SCENE)
		_busy = false
