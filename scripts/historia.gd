extends Node2D
# =====================================================================
#  historia.gd  -  Pantallas ilustradas de cada capítulo (portada y narrativa)
#  Campania.paso dice cuál toca:
#    "portada"   -> imagen a pantalla completa + número y título del capítulo
#    "narrativa" -> imagen arriba + tarjeta con el texto (se escribe poco a poco)
#  Enter, Espacio o clic: completan el texto / avanzan.
# =====================================================================

const ScriptUiAndina = preload("res://scripts/ui_andina.gd")
const RUTA_FUENTE = "res://fuentes/Lora-Bold.ttf"
const ANCHO = 1280.0
const DORADO = Color(0.98, 0.82, 0.3)
const CREMA = Color(0.96, 0.92, 0.82)

var fuente: Font = null
var datos: Dictionary = {}
var tipo: String = "portada"
var capa: CanvasLayer
var cuerpo: Label = null
var escritura: Tween = null
var boton: Button = null
var listo: bool = false


func _ready() -> void:
	if ResourceLoader.exists(RUTA_FUENTE):
		fuente = load(RUTA_FUENTE) as Font
	var paso: Dictionary = Campania.paso
	if paso.is_empty():
		paso = {"tipo": "portada", "cap": 2}      # por si se abre esta escena sola (F6)
	tipo = paso["tipo"]
	datos = Campania.CAPITULOS[paso["cap"]]
	capa = CanvasLayer.new()
	add_child(capa)
	AudioManager.reproducir_musica("exploracion")
	if tipo == "portada":
		construir_portada()
	else:
		construir_narrativa()


func _unhandled_input(event: InputEvent) -> void:
	var avanzar = false
	var tecla = event as InputEventKey
	if tecla != null and tecla.pressed and not tecla.echo:
		avanzar = tecla.keycode == KEY_ENTER or tecla.keycode == KEY_KP_ENTER or tecla.keycode == KEY_SPACE
	var clic = event as InputEventMouseButton
	if clic != null and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT:
		avanzar = true
	if avanzar:
		continuar()


func continuar() -> void:
	# En la narrativa, el primer toque completa el texto y el siguiente avanza
	if tipo == "narrativa" and not listo:
		completar_texto()
		return
	if Campania.ocupado:
		return
	AudioManager.reproducir_sfx("ui_click", -2.0, 0.02)
	Campania.siguiente()


func crear_etiqueta(texto: String, pos: Vector2, tam: Vector2, tamano: int, color: Color, padre: Node = null) -> Label:
	var e = Label.new()
	e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	if padre == null:
		padre = capa
	padre.add_child(e)
	return e


func crear_foto(ruta: String, pos: Vector2, tam: Vector2) -> TextureRect:
	# Imagen con recorte "cubrir": llena el rectángulo sin deformarse
	var foto = TextureRect.new()
	var textura = Campania.cargar_imagen(ruta)
	if textura != null:
		foto.texture = textura
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	foto.position = pos
	foto.size = tam
	foto.pivot_offset = tam / 2.0
	foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foto.clip_contents = true
	capa.add_child(foto)
	# Movimiento lento de cámara (la imagen "respira")
	var tween = foto.create_tween()
	tween.tween_property(foto, "scale", Vector2(1.07, 1.07), 22.0)
	return foto


func crear_greca(y: float, alto: float) -> void:
	var greca = ScriptUiAndina.new()
	greca.position = Vector2(0, y)
	greca.size = Vector2(ANCHO, alto)
	capa.add_child(greca)


func aparecer(nodo: CanvasItem, retraso: float, duracion: float = 1.0) -> void:
	nodo.modulate.a = 0.0
	var tween = nodo.create_tween()
	tween.tween_property(nodo, "modulate:a", 1.0, duracion).set_delay(retraso)


func crear_boton(texto: String, pos: Vector2, tam: Vector2) -> Button:
	var b = Button.new()
	b.text = texto
	b.position = pos
	b.size = tam
	b.focus_mode = Control.FOCUS_NONE
	if fuente != null:
		b.add_theme_font_override("font", fuente)
	b.add_theme_font_size_override("font_size", 22)
	for nombre in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(nombre, Color(1, 1, 1))
	var color = Color(0.65, 0.4, 0.1)
	b.add_theme_stylebox_override("normal", estilo_boton(color))
	b.add_theme_stylebox_override("hover", estilo_boton(color.lightened(0.25)))
	b.add_theme_stylebox_override("pressed", estilo_boton(color.darkened(0.25)))
	b.mouse_entered.connect(func(): AudioManager.reproducir_sfx("ui_hover", -4.0, 0.03))
	capa.add_child(b)
	return b


func estilo_boton(color: Color) -> StyleBoxFlat:
	var estilo = StyleBoxFlat.new()
	estilo.bg_color = color
	estilo.set_corner_radius_all(10)
	estilo.set_border_width_all(3)
	estilo.border_color = Color(0.95, 0.8, 0.35)
	return estilo


# ---------------------------------------------------------------------
#  Portada
# ---------------------------------------------------------------------

func construir_portada() -> void:
	crear_foto(datos["portada"], Vector2.ZERO, Vector2(ANCHO, 720))
	# Degradado oscuro abajo para que el título se lea
	var degradado = Gradient.new()
	degradado.set_color(0, Color(0.02, 0.012, 0.01, 0.0))
	degradado.set_color(1, Color(0.02, 0.012, 0.01, 0.92))
	var textura = GradientTexture2D.new()
	textura.gradient = degradado
	textura.fill_from = Vector2(0, 0)
	textura.fill_to = Vector2(0, 1)
	textura.width = 4
	textura.height = 256
	var sombra = TextureRect.new()
	sombra.texture = textura
	sombra.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sombra.stretch_mode = TextureRect.STRETCH_SCALE
	sombra.position = Vector2(0, 330)
	sombra.size = Vector2(ANCHO, 390)
	sombra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(sombra)
	crear_greca(0, 22)
	crear_greca(698, 22)
	var numero = crear_etiqueta(datos["numero"], Vector2(0, 392), Vector2(ANCHO, 44), 32, DORADO)
	var titulo = crear_etiqueta(datos["titulo"], Vector2(40, 436), Vector2(ANCHO - 80, 150), 58, CREMA)
	var linea = ColorRect.new()
	linea.color = Color(DORADO, 0.8)
	linea.position = Vector2(440, 596)
	linea.size = Vector2(400, 3)
	linea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(linea)
	boton = crear_boton("Continuar", Vector2(515, 616), Vector2(250, 52))
	boton.pressed.connect(continuar)
	var pista = crear_etiqueta("Enter, Espacio o clic para continuar", Vector2(0, 672), Vector2(ANCHO, 24), 15, Color(0.85, 0.8, 0.7))
	aparecer(numero, 0.4)
	aparecer(titulo, 0.9, 1.3)
	aparecer(linea, 1.6)
	aparecer(boton, 2.0)
	aparecer(pista, 2.0)
	listo = true


# ---------------------------------------------------------------------
#  Narrativa: imagen + texto
# ---------------------------------------------------------------------

func construir_narrativa() -> void:
	var fondo = ColorRect.new()
	fondo.color = Color(0.05, 0.035, 0.025)
	fondo.size = Vector2(ANCHO, 720)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(fondo)
	crear_foto(datos["imagen"], Vector2.ZERO, Vector2(ANCHO, 392))
	crear_greca(392, 18)

	# Tarjeta del texto: se ajusta a su contenido y queda pegada abajo
	var tarjeta = PanelContainer.new()
	var estilo = StyleBoxFlat.new()
	estilo.bg_color = Color(0.1, 0.07, 0.05, 0.96)
	estilo.set_border_width_all(3)
	estilo.border_color = DORADO
	estilo.set_corner_radius_all(8)
	estilo.content_margin_left = 28.0
	estilo.content_margin_right = 28.0
	estilo.content_margin_top = 12.0
	estilo.content_margin_bottom = 14.0
	tarjeta.add_theme_stylebox_override("panel", estilo)
	tarjeta.position = Vector2(50, 418)
	tarjeta.custom_minimum_size = Vector2(1180, 0)
	tarjeta.size = Vector2(1180, 10)
	capa.add_child(tarjeta)
	var caja = VBoxContainer.new()
	caja.add_theme_constant_override("separation", 6)
	tarjeta.add_child(caja)

	var encabezado = Label.new()
	encabezado.text = "%s · %s" % [datos["numero"], datos["encabezado"]]
	encabezado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if fuente != null:
		encabezado.add_theme_font_override("font", fuente)
	encabezado.add_theme_font_size_override("font_size", 24)
	encabezado.add_theme_color_override("font_color", DORADO)
	caja.add_child(encabezado)

	cuerpo = Label.new()
	cuerpo.text = datos["texto"]
	cuerpo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cuerpo.custom_minimum_size = Vector2(1120, 0)
	cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if fuente != null:
		cuerpo.add_theme_font_override("font", fuente)
	cuerpo.add_theme_font_size_override("font_size", 17)
	cuerpo.add_theme_color_override("font_color", CREMA)
	caja.add_child(cuerpo)

	boton = Button.new()
	boton.text = "Continuar"
	boton.focus_mode = Control.FOCUS_NONE
	boton.custom_minimum_size = Vector2(220, 42)
	boton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if fuente != null:
		boton.add_theme_font_override("font", fuente)
	boton.add_theme_font_size_override("font_size", 20)
	for nombre in ["font_color", "font_hover_color", "font_pressed_color"]:
		boton.add_theme_color_override(nombre, Color(1, 1, 1))
	var color = Color(0.65, 0.4, 0.1)
	boton.add_theme_stylebox_override("normal", estilo_boton(color))
	boton.add_theme_stylebox_override("hover", estilo_boton(color.lightened(0.25)))
	boton.add_theme_stylebox_override("pressed", estilo_boton(color.darkened(0.25)))
	boton.pressed.connect(continuar)
	boton.modulate.a = 0.0
	caja.add_child(boton)

	# El texto se escribe poco a poco (un clic lo completa)
	cuerpo.visible_ratio = 0.0
	var duracion = clampf(float(cuerpo.text.length()) / 55.0, 3.0, 14.0)
	escritura = create_tween()
	escritura.tween_property(cuerpo, "visible_ratio", 1.0, duracion).set_delay(0.8)
	escritura.tween_callback(completar_texto)


func completar_texto() -> void:
	if listo:
		return
	listo = true
	if escritura != null:
		escritura.kill()
	cuerpo.visible_ratio = 1.0
	var tween = boton.create_tween()
	tween.tween_property(boton, "modulate:a", 1.0, 0.4)
