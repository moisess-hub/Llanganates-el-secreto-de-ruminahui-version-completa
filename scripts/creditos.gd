extends Control
# =====================================================================
#  creditos.gd  -  Escena de créditos finales (desplazamiento vertical)
#
#  Los textos suben desde la parte inferior de la pantalla. Mantener
#  Enter / Espacio / clic acelera el desplazamiento; Esc lo salta.
#  Al terminar aparecen los botones "Volver al menú principal" y
#  "Salir del juego".
#  Letras: Cinzel (las mismas del menú principal y de la presentación).
# =====================================================================

const FUENTE_TITULO := "res://assetsiu/Cinzel-ExtraBold.ttf"
const FUENTE_TEXTO := "res://assetsiu/Cinzel-Medium.ttf"

const DORADO := Color(0.98, 0.82, 0.3)
const CREMA := Color(0.96, 0.92, 0.82)
const ARENA := Color(0.82, 0.74, 0.6)
const MARRON := Color(0.075, 0.05, 0.035, 0.96)

const VELOCIDAD := 55.0          # píxeles por segundo
const ACELERACION := 5.0         # multiplicador al mantener Enter / clic

# Estructura de los créditos: [encabezado, rol, [nombres]]
const SECCIONES := [
	["DIRECCIÓN Y LIDERAZGO", "Dirección y Liderazgo", ["German Gustavo Chele Ortega"]],
	["MUNDO Y ARTE 2D", "Diseño de Mundo y Arte", ["Doménica Nicole Sanchez Apolinario", "Elizabeth Abigail Carriel Ronquillo"]],
	["PROGRAMACIÓN Y SISTEMAS", "Código", ["German Gustavo Chele Ortega", "Doménica Nicole Sanchez Apolinario", "Elizabeth Abigail Carriel Ronquillo", "Moisés Alejandro Salazar Vargas"]],
	["PRUEBAS Y CALIDAD (QA)", "Testers", ["German Gustavo Chele Ortega", "Moisés Alejandro Salazar Vargas"]],
	["AGRADECIMIENTOS", "Agradecimientos", ["German Gustavo Chele Ortega"]],
]

@onready var rodillo: VBoxContainer = $Rodillo
@onready var botones: HBoxContainer = $Botones
@onready var btn_menu: Button = $Botones/BtnMenu
@onready var btn_salir: Button = $Botones/BtnSalir
@onready var ayuda: Label = $Ayuda

var fuente_titulo: Font
var fuente_texto: Font
var desplazando := false
var terminado := false
var eligiendo := false
var bloque_cierre: Control


func _ready() -> void:
	if ResourceLoader.exists(FUENTE_TITULO):
		fuente_titulo = load(FUENTE_TITULO) as Font
	if ResourceLoader.exists(FUENTE_TEXTO):
		fuente_texto = load(FUENTE_TEXTO) as Font

	_construir_creditos()
	_estilizar_botones()
	_etiqueta_estilo(ayuda, ARENA, 14, fuente_texto)
	ayuda.modulate.a = 0.75

	btn_menu.pressed.connect(_volver_menu)
	btn_salir.pressed.connect(_salir)

	AudioManager.reproducir_musica("exploracion", 2.0)

	# Esperar a que los contenedores calculen su tamaño antes de colocar el rodillo.
	await get_tree().process_frame
	await get_tree().process_frame
	var alto := get_viewport_rect().size
	rodillo.size = Vector2(alto.x, rodillo.get_combined_minimum_size().y)
	rodillo.position = Vector2(0, alto.y)
	desplazando = true


func _process(delta: float) -> void:
	if not desplazando:
		return
	var velocidad := VELOCIDAD
	if Input.is_action_pressed("ui_accept") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		velocidad *= ACELERACION
	rodillo.position.y -= velocidad * delta
	if _cierre_en_posicion():
		_terminar()


func _unhandled_input(event: InputEvent) -> void:
	if terminado or not desplazando:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		# Saltar: coloca el cierre en su sitio y muestra los botones.
		var alto := get_viewport_rect().size.y
		var destino_cierre := alto * 0.40
		var centro_actual := bloque_cierre.position.y + bloque_cierre.size.y / 2.0
		rodillo.position.y = destino_cierre - centro_actual
		_terminar()


func _cierre_en_posicion() -> bool:
	# Se detiene cuando el bloque de cierre llega al 40 % de la altura.
	var alto := get_viewport_rect().size.y
	var centro := rodillo.position.y + bloque_cierre.position.y + bloque_cierre.size.y / 2.0
	return centro <= alto * 0.40


func _terminar() -> void:
	if terminado:
		return
	terminado = true
	desplazando = false
	ayuda.hide()
	botones.modulate.a = 0.0
	botones.show()
	var t := create_tween()
	t.tween_property(botones, "modulate:a", 1.0, 0.6)
	btn_menu.grab_focus()
	AudioManager.reproducir_sfx("misterio_revelacion", -6.0, 0.0)


func _volver_menu() -> void:
	if eligiendo:
		return
	eligiendo = true
	AudioManager.reproducir_sfx("ui_click", -2.0, 0.02)
	AudioManager.detener_musica(0.4)
	# El menú principal tiene su propia música (nodo Musica de main_menu.tscn).
	await get_tree().create_timer(0.3).timeout
	AudioManager.parar_todo()
	Campania.volver_menu()


func _salir() -> void:
	if eligiendo:
		return
	eligiendo = true
	AudioManager.reproducir_sfx("ui_click", -2.0, 0.02)
	await get_tree().create_timer(0.25).timeout
	get_tree().quit()


# ---------------------------------------------------------------------
#  Construcción de los textos
# ---------------------------------------------------------------------

func _construir_creditos() -> void:
	rodillo.add_theme_constant_override("separation", 6)
	rodillo.alignment = BoxContainer.ALIGNMENT_BEGIN

	# Título y estudio
	_agregar(_etiqueta("Llanganates; El secreto de Rumiñahui", DORADO, 46, fuente_titulo))
	_agregar(_etiqueta("Un proyecto de PixelPy", CREMA, 24, fuente_texto))
	_espacio(90)

	# Secciones
	for seccion in SECCIONES:
		_agregar(_etiqueta(seccion[0], DORADO, 28, fuente_titulo))
		_agregar(_separador())
		_agregar(_etiqueta(seccion[1] + ":", ARENA, 19, fuente_texto))
		for nombre in seccion[2]:
			_agregar(_etiqueta(nombre, CREMA, 24, fuente_texto))
		_espacio(70)

	_espacio(60)

	# Cierre (un solo bloque para poder detenerlo en el centro)
	var cierre := VBoxContainer.new()
	cierre.add_theme_constant_override("separation", 10)
	cierre.add_child(_etiqueta("Gracias por jugar Llanganates; El secreto de Rumiñahui.", CREMA, 26, fuente_texto))
	cierre.add_child(_etiqueta("PixelPy", DORADO, 40, fuente_titulo))
	_agregar(cierre)
	bloque_cierre = cierre

	# Margen final para que el cierre pueda llegar al centro de la pantalla
	_espacio(int(get_viewport_rect().size.y))


func _agregar(nodo: Control) -> void:
	nodo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rodillo.add_child(nodo)


func _espacio(alto: int) -> void:
	var hueco := Control.new()
	hueco.custom_minimum_size = Vector2(0, alto)
	hueco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_agregar(hueco)


func _separador() -> Control:
	# Línea dorada corta bajo cada encabezado
	var caja := CenterContainer.new()
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var linea := ColorRect.new()
	linea.color = Color(DORADO.r, DORADO.g, DORADO.b, 0.7)
	linea.custom_minimum_size = Vector2(180, 2)
	linea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.add_child(linea)
	caja.custom_minimum_size = Vector2(0, 14)
	return caja


func _etiqueta(texto: String, color: Color, tamano: int, fuente: Font) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_etiqueta_estilo(etiqueta, color, tamano, fuente)
	etiqueta.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	etiqueta.add_theme_constant_override("outline_size", 4)
	return etiqueta


func _etiqueta_estilo(etiqueta: Label, color: Color, tamano: int, fuente: Font) -> void:
	etiqueta.add_theme_color_override("font_color", color)
	etiqueta.add_theme_font_size_override("font_size", tamano)
	if fuente != null:
		etiqueta.add_theme_font_override("font", fuente)


func _estilizar_botones() -> void:
	botones.add_theme_constant_override("separation", 30)
	for boton: Button in [btn_menu, btn_salir]:
		boton.custom_minimum_size = Vector2(300, 56)
		boton.add_theme_font_size_override("font_size", 20)
		boton.add_theme_color_override("font_color", CREMA)
		boton.add_theme_color_override("font_hover_color", DORADO)
		boton.add_theme_color_override("font_focus_color", DORADO)
		boton.add_theme_color_override("font_pressed_color", DORADO)
		if fuente_texto != null:
			boton.add_theme_font_override("font", fuente_texto)
		var normal := StyleBoxFlat.new()
		normal.bg_color = MARRON
		normal.border_color = DORADO
		normal.set_border_width_all(2)
		normal.set_corner_radius_all(10)
		normal.shadow_color = Color(0, 0, 0, 0.5)
		normal.shadow_size = 6
		normal.content_margin_left = 16
		normal.content_margin_right = 16
		var encima := normal.duplicate() as StyleBoxFlat
		encima.bg_color = Color(0.2, 0.13, 0.07, 0.96)
		encima.set_border_width_all(3)
		boton.add_theme_stylebox_override("normal", normal)
		boton.add_theme_stylebox_override("hover", encima)
		boton.add_theme_stylebox_override("focus", encima)
		boton.add_theme_stylebox_override("pressed", encima)
		boton.mouse_entered.connect(func(): AudioManager.reproducir_sfx("ui_hover", -4.0, 0.03))
