extends CanvasLayer
# =====================================================================
#  hud_huida.gd  -  Interfaz de la huida (Bloque 4)
#
#  * Contador visible 0/15 ... 15/15 (Label dentro de este CanvasLayer).
#  * Pantalla de derrota: "¡Te han atrapado!" + botón Reintentar.
#  * Pantalla de victoria: mensaje + botón Continuar (o avance automático).
#  Usa la misma paleta y la letra Lora de la caja de diálogo de la
#  introducción del bloque (caja_texto.gd).
# =====================================================================

signal reintentar
signal continuar

const RUTA_FUENTE = "res://fuentes/Lora-Bold.ttf"
const DORADO = Color(0.98, 0.82, 0.3)
const CREMA = Color(0.96, 0.92, 0.82)
const MARRON = Color(0.075, 0.05, 0.035, 0.96)
const ROJO = Color(0.95, 0.35, 0.3)

@onready var contador: PanelContainer = $Contador
@onready var etiqueta_titulo: Label = $Contador/Margen/Columna/Titulo
@onready var etiqueta_valor: Label = $Contador/Margen/Columna/Valor
@onready var ayuda: Label = $Ayuda

@onready var pantalla_derrota: Control = $PantallaDerrota
@onready var boton_reintentar: Button = $PantallaDerrota/Centro/Panel/Margen/Columna/BotonReintentar

@onready var pantalla_victoria: Control = $PantallaVictoria
@onready var boton_continuar: Button = $PantallaVictoria/Centro/Panel/Margen/Columna/BotonContinuar

var fuente: Font
var total: int = 15
var ya_elegido := false


func _ready() -> void:
	if ResourceLoader.exists(RUTA_FUENTE):
		fuente = load(RUTA_FUENTE) as Font

	# --- Contador (esquina superior derecha) ---
	contador.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	contador.offset_left = -220
	contador.offset_right = -24
	contador.offset_top = 24
	contador.offset_bottom = 124
	contador.add_theme_stylebox_override("panel", _estilo_panel(DORADO, 0.85))
	$Contador/Margen.add_theme_constant_override("margin_left", 18)
	$Contador/Margen.add_theme_constant_override("margin_right", 18)
	$Contador/Margen.add_theme_constant_override("margin_top", 8)
	$Contador/Margen.add_theme_constant_override("margin_bottom", 8)
	_estilizar_label(etiqueta_titulo, DORADO, 16)
	_estilizar_label(etiqueta_valor, CREMA, 40)

	# --- Ayuda de controles (esquina superior izquierda) ---
	ayuda.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ayuda.offset_left = 24
	ayuda.offset_top = 24
	ayuda.offset_right = 700
	ayuda.offset_bottom = 60
	_estilizar_label(ayuda, CREMA, 17)
	ayuda.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	ayuda.add_theme_constant_override("outline_size", 6)

	# --- Pantallas de derrota y victoria ---
	_estilizar_pantalla(pantalla_derrota, ROJO)
	_estilizar_pantalla(pantalla_victoria, DORADO)

	boton_reintentar.pressed.connect(_al_reintentar)
	boton_continuar.pressed.connect(_al_continuar)

	pantalla_derrota.hide()
	pantalla_victoria.hide()
	actualizar_contador(0, total)


func actualizar_contador(valor: int, maximo: int) -> void:
	total = maximo
	etiqueta_valor.text = "%d/%d" % [valor, maximo]
	if valor > 0:
		# Pequeño "pulso" dorado cada vez que suma.
		etiqueta_valor.pivot_offset = etiqueta_valor.size / 2.0
		etiqueta_valor.scale = Vector2(1.35, 1.35)
		etiqueta_valor.add_theme_color_override("font_color", DORADO)
		var t = create_tween()
		t.tween_property(etiqueta_valor, "scale", Vector2.ONE, 0.25)
		t.tween_callback(func(): etiqueta_valor.add_theme_color_override("font_color", CREMA))


func mostrar_derrota() -> void:
	ayuda.hide()
	_aparecer(pantalla_derrota)
	boton_reintentar.grab_focus()


func mostrar_victoria() -> void:
	ayuda.hide()
	_aparecer(pantalla_victoria)
	boton_continuar.grab_focus()


func _al_reintentar() -> void:
	if ya_elegido:
		return
	ya_elegido = true
	AudioManager.reproducir_sfx("ui_click", -2.0, 0.02)
	reintentar.emit()


func _al_continuar() -> void:
	if ya_elegido:
		return
	ya_elegido = true
	AudioManager.reproducir_sfx("ui_click", -2.0, 0.02)
	continuar.emit()


# ---------------------------------------------------------------------
#  Estilo
# ---------------------------------------------------------------------

func _aparecer(pantalla: Control) -> void:
	pantalla.modulate.a = 0.0
	pantalla.show()
	var t = create_tween()
	t.tween_property(pantalla, "modulate:a", 1.0, 0.35)


func _estilo_panel(borde: Color, alfa: float = 0.96) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(MARRON.r, MARRON.g, MARRON.b, alfa)
	estilo.border_color = borde
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(10)
	estilo.shadow_color = Color(0, 0, 0, 0.5)
	estilo.shadow_size = 8
	return estilo


func _estilizar_label(etiqueta: Label, color: Color, tamano: int) -> void:
	etiqueta.add_theme_color_override("font_color", color)
	etiqueta.add_theme_font_size_override("font_size", tamano)
	if fuente != null:
		etiqueta.add_theme_font_override("font", fuente)


func _estilizar_pantalla(pantalla: Control, color: Color) -> void:
	var panel: PanelContainer = pantalla.get_node("Centro/Panel")
	panel.add_theme_stylebox_override("panel", _estilo_panel(color))
	panel.custom_minimum_size = Vector2(560, 0)

	var margen: MarginContainer = panel.get_node("Margen")
	for lado in ["margin_left", "margin_right"]:
		margen.add_theme_constant_override(lado, 40)
	for lado in ["margin_top", "margin_bottom"]:
		margen.add_theme_constant_override(lado, 28)

	var columna: VBoxContainer = margen.get_node("Columna")
	columna.add_theme_constant_override("separation", 18)

	var titulo: Label = columna.get_node("Titulo")
	_estilizar_label(titulo, color, 46)

	var detalle: Label = columna.get_node("Detalle")
	_estilizar_label(detalle, CREMA, 20)
	detalle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detalle.custom_minimum_size = Vector2(480, 0)

	for hijo in columna.get_children():
		if hijo is Button:
			var boton: Button = hijo
			boton.custom_minimum_size = Vector2(220, 48)
			boton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			boton.add_theme_font_size_override("font_size", 22)
			boton.add_theme_color_override("font_color", CREMA)
			boton.add_theme_color_override("font_hover_color", color)
			boton.add_theme_color_override("font_focus_color", color)
			boton.add_theme_color_override("font_pressed_color", color)
			if fuente != null:
				boton.add_theme_font_override("font", fuente)
			var normal := _estilo_panel(color, 0.9)
			normal.set_border_width_all(2)
			normal.content_margin_left = 16
			normal.content_margin_right = 16
			var encima := normal.duplicate() as StyleBoxFlat
			encima.bg_color = Color(0.2, 0.13, 0.07, 0.95)
			boton.add_theme_stylebox_override("normal", normal)
			boton.add_theme_stylebox_override("hover", encima)
			boton.add_theme_stylebox_override("focus", encima)
			boton.add_theme_stylebox_override("pressed", encima)
			boton.mouse_entered.connect(func(): AudioManager.reproducir_sfx("ui_hover", -4.0, 0.03))
