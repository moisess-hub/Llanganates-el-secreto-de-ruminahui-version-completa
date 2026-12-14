extends Node2D
# =====================================================================
#  menu.gd  -  Menú principal: elegir capítulo, campaña completa o la demo original
#  Todo se construye por código (igual que main.gd).
# =====================================================================

const ScriptUiAndina = preload("res://scripts/ui_andina.gd")
const RUTA_FUENTE = "res://fuentes/Lora-Bold.ttf"
const ANCHO = 1280.0
const DORADO = Color(0.98, 0.82, 0.3)
const CREMA = Color(0.96, 0.92, 0.82)

var fuente: Font = null


func _ready() -> void:
	if ResourceLoader.exists(RUTA_FUENTE):
		fuente = load(RUTA_FUENTE) as Font
	AudioManager.reproducir_musica("exploracion")
	var capa = CanvasLayer.new()
	add_child(capa)

	var foto = TextureRect.new()
	var textura = Campania.cargar_imagen("res://imagenes/portada_capitulo2.png")
	if textura != null:
		foto.texture = textura
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	foto.size = Vector2(ANCHO, 720)
	foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(foto)
	var velo = ColorRect.new()
	velo.color = Color(0.03, 0.02, 0.02, 0.55)
	velo.size = Vector2(ANCHO, 720)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(velo)
	for y in [0.0, 698.0]:
		var greca = ScriptUiAndina.new()
		greca.position = Vector2(0, y)
		greca.size = Vector2(ANCHO, 22)
		capa.add_child(greca)

	crear_etiqueta(capa, "LLANGANATES", Vector2(0, 40), Vector2(ANCHO, 90), 76, DORADO)
	crear_etiqueta(capa, "El Secreto de Rumiñahui", Vector2(0, 128), Vector2(ANCHO, 44), 32, CREMA)

	var centro = CenterContainer.new()
	centro.position = Vector2(0, 190)
	centro.size = Vector2(ANCHO, 470)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(centro)
	var caja = VBoxContainer.new()
	caja.add_theme_constant_override("separation", 14)
	centro.add_child(caja)
	crear_boton(caja, "Campaña completa  (capítulos 2 y 3)", Campania.iniciar_campania)
	crear_boton(caja, "Capítulo 2 · La leyenda de los Llanganates", func(): Campania.iniciar_capitulo(2))
	crear_boton(caja, "Capítulo 3 · Tu escuadrón y el juramento", func(): Campania.iniciar_capitulo(3))
	crear_boton(caja, "Demo original · La misión de Rumiñahui", Campania.jugar_demo)
	if not OS.has_feature("web"):
		crear_boton(caja, "Salir", func(): get_tree().quit())
	crear_etiqueta(capa, "En el juego, pulsa ESC para pausar y ver la guía de controles.", Vector2(0, 664), Vector2(ANCHO, 26), 16, Color(0.85, 0.8, 0.7))


func crear_etiqueta(padre: Node, texto: String, pos: Vector2, tam: Vector2, tamano: int, color: Color) -> Label:
	var e = Label.new()
	e.text = texto
	e.position = pos
	e.size = tam
	e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if fuente != null:
		e.add_theme_font_override("font", fuente)
	e.add_theme_font_size_override("font_size", tamano)
	e.add_theme_color_override("font_color", color)
	e.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	e.add_theme_constant_override("outline_size", maxi(3, int(tamano / 6.0)))
	padre.add_child(e)
	return e


func crear_boton(padre: Node, texto: String, accion: Callable) -> Button:
	var b = Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(560, 56)
	b.focus_mode = Control.FOCUS_NONE
	if fuente != null:
		b.add_theme_font_override("font", fuente)
	b.add_theme_font_size_override("font_size", 22)
	for nombre in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(nombre, Color(1, 1, 1))
	var color = Color(0.5, 0.3, 0.1)
	b.add_theme_stylebox_override("normal", estilo(color))
	b.add_theme_stylebox_override("hover", estilo(color.lightened(0.28)))
	b.add_theme_stylebox_override("pressed", estilo(color.darkened(0.25)))
	b.pressed.connect(func(): AudioManager.reproducir_sfx("ui_click", -2.0, 0.02))
	b.pressed.connect(accion)
	b.mouse_entered.connect(func(): AudioManager.reproducir_sfx("ui_hover", -4.0, 0.03))
	padre.add_child(b)
	return b


func estilo(color: Color) -> StyleBoxFlat:
	var e = StyleBoxFlat.new()
	e.bg_color = color
	e.set_corner_radius_all(10)
	e.set_border_width_all(3)
	e.border_color = Color(0.95, 0.8, 0.35)
	return e
