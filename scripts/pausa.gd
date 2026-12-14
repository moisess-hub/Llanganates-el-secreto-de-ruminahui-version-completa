extends CanvasLayer
# =====================================================================
#  pausa.gd  -  Menú de pausa con la guía del juego (ESC o P)
#  Pausa el árbol de escenas con get_tree().paused = true; este nodo tiene
#  process_mode ALWAYS, así que sigue funcionando mientras todo lo demás espera.
#  Muestra: la misión del nivel, controles, órdenes del escuadrón y habilidades.
#  main.gd lo crea y le pasa "main" y "fuente".
# =====================================================================

const ScriptPersonaje = preload("res://scripts/personaje.gd")
const DORADO = Color(0.98, 0.82, 0.3)
const CREMA = Color(0.96, 0.92, 0.82)

var main: Node = null
var fuente: Font = null
var raiz: Control = null
var construido: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	var tecla = event as InputEventKey
	if tecla == null or not tecla.pressed or tecla.echo:
		return
	if tecla.keycode == KEY_ESCAPE or tecla.keycode == KEY_P:
		if get_tree().paused and visible:
			cerrar()
		elif main != null and main.combate_activo and not main.juego_terminado and not get_tree().paused:
			abrir()
		else:
			return
		get_viewport().set_input_as_handled()


func abrir() -> void:
	if not construido:
		construir()
	visible = true
	get_tree().paused = true
	AudioManager.reproducir_sfx("ui_click", -4.0, 0.02)


func cerrar() -> void:
	visible = false
	get_tree().paused = false
	AudioManager.reproducir_sfx("ui_click", -4.0, 0.02)


# ---------------------------------------------------------------------
#  Construcción (con contenedores: la tarjeta siempre queda centrada)
# ---------------------------------------------------------------------

func construir() -> void:
	construido = true
	raiz = Control.new()
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(raiz)

	var velo = ColorRect.new()
	velo.color = Color(0, 0, 0, 0.74)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	raiz.add_child(velo)

	var centro = CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(centro)

	var tarjeta = PanelContainer.new()
	tarjeta.add_theme_stylebox_override("panel", estilo_caja(Color(0.1, 0.07, 0.05), 4, 28.0))
	tarjeta.custom_minimum_size = Vector2(1000, 0)
	centro.add_child(tarjeta)

	var caja = VBoxContainer.new()
	caja.add_theme_constant_override("separation", 10)
	tarjeta.add_child(caja)

	etiqueta(caja, "PAUSA", 40, DORADO, HORIZONTAL_ALIGNMENT_CENTER)
	var nivel_actual: Dictionary = Campania.datos_nivel()
	etiqueta(caja, nivel_actual["titulo_intro"], 18, CREMA, HORIZONTAL_ALIGNMENT_CENTER)
	var aviso = etiqueta(caja, "Si Rumiñahui muere, la partida termina.", 20, Color(1.0, 0.55, 0.4), HORIZONTAL_ALIGNMENT_CENTER)
	aviso.add_theme_constant_override("outline_size", 4)

	var pestanas = TabContainer.new()
	pestanas.custom_minimum_size = Vector2(940, 340)
	if fuente != null:
		pestanas.add_theme_font_override("font", fuente)
	pestanas.add_theme_font_size_override("font_size", 18)
	pestanas.add_theme_color_override("font_selected_color", DORADO)
	pestanas.add_theme_color_override("font_unselected_color", CREMA)
	pestanas.add_theme_color_override("font_hovered_color", Color(1, 1, 1))
	pestanas.add_theme_stylebox_override("panel", estilo_caja(Color(0.06, 0.045, 0.035), 2, 12.0))
	pestanas.add_theme_stylebox_override("tab_selected", estilo_pestana(Color(0.4, 0.26, 0.1)))
	pestanas.add_theme_stylebox_override("tab_unselected", estilo_pestana(Color(0.2, 0.13, 0.07)))
	pestanas.add_theme_stylebox_override("tab_hovered", estilo_pestana(Color(0.3, 0.2, 0.09)))
	caja.add_child(pestanas)
	agregar_pestana(pestanas, "Misión", texto_mision(nivel_actual))
	agregar_pestana(pestanas, "Controles", texto_controles())
	agregar_pestana(pestanas, "Escuadrón", texto_escuadron())
	agregar_pestana(pestanas, "Habilidades", texto_habilidades())

	var fila = HBoxContainer.new()
	fila.add_theme_constant_override("separation", 16)
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	caja.add_child(fila)
	boton(fila, "Continuar (Esc)", cerrar)
	boton(fila, "Reiniciar nivel", func():
		get_tree().paused = false
		Campania.reiniciar_nivel())
	boton(fila, "Menú principal", func():
		get_tree().paused = false
		Campania.volver_menu())


func texto_mision(nivel_actual: Dictionary) -> String:
	var t = nivel_actual["historia"] + "\n\n"
	if nivel_actual["objetivo"] != "":
		t += "OBJETIVO\n" + String(nivel_actual["objetivo"]).substr(0, 1).to_upper() + String(nivel_actual["objetivo"]).substr(1) + "\n\n"
	else:
		t += "OBJETIVO\nDerrota a todos los enemigos.\n\n"
	t += "REGLAS\n"
	t += "• Si Rumiñahui muere, la partida termina: la misión fracasa y debes reintentar el nivel.\n"
	t += "• Si cae un guerrero, la partida continúa, pero pierdes su ayuda.\n"
	t += "• Los enemigos avisan antes de golpear con un aro rojo: esquiva o cúbrete.\n"
	t += "• Toca las hierbas verdes del suelo para curar a todo el escuadrón."
	return t


func texto_controles() -> String:
	var t = "RUMIÑAHUI (tú)\n"
	t += "• Mover: W A S D, flechas o clic en el suelo.\n"
	t += "• Atacar: acércate a un enemigo (el 3.er golpe seguido es más fuerte).\n"
	t += "• Defender: mantén ESPACIO (recibes un 60 % menos de daño; te mueves más lento).\n"
	t += "• Curar: toca las hierbas verdes del suelo.\n"
	t += "• Pausa y guía: ESC o P."
	return t


func texto_escuadron() -> String:
	var t = "Los guerreros NO atacan solos: solo hacen lo que tú ordenas.\n\n"
	t += "• 1 · 2 · 3: elige a Waman, Puma o Kuntur (Mayús suma o quita; 0 elige a todos).\n"
	t += "• F: Seguir. Los elegidos te siguen en cuña, sin atacar.\n"
	t += "• G: Defender. Los elegidos mantienen su posición con la guardia alta (60 % menos de daño).\n"
	t += "• H: Reagrupar. TODOS corren junto a Rumiñahui y luego te siguen.\n"
	t += "• Clic sobre un enemigo: Atacar. Los elegidos lo rodean sin apilarse y solo lo golpean a él.\n\n"
	t += "LOS TRES COMPAÑEROS\n"
	t += "• Waman, el Guerrero: lanza y escudo con chakana.\n"
	t += "• Puma, el Yachak: bastón ceremonial, poncho verde y espíritus que lo rodean.\n"
	t += "• Kuntur, el Hondero: honda y ropa de explorador (sombrero y bandolera)."
	return t


func texto_habilidades() -> String:
	var hab: Dictionary = ScriptPersonaje.HABILIDADES
	var descripciones = {
		"Q": "onda expansiva que daña, empuja y aturde a los enemigos cercanos.",
		"E": "más velocidad y más daño durante %d segundos." % int(hab["E"]["duracion"]),
		"R": "fortalece y cura a todo el escuadrón durante %d segundos." % int(hab["R"]["duracion"]),
	}
	var t = ""
	for id in ["Q", "E", "R"]:
		var d: Dictionary = hab[id]
		t += "%s · %s\n   Cuesta %d de energía · recarga %d s · %s\n\n" % [id, d["nombre"], int(d["costo"]), int(d["recarga"]), descripciones[id]]
	t += "La energía (barra turquesa) se recupera sola y también al golpear a los enemigos."
	if Campana.furia_condor:
		t += "\nT · Furia del Cóndor (Kuntur): daña y aturde a los enemigos a la vista."
	if Campana.halcon:
		t += "\nV · Espíritu del Halcón (Waman): cae sobre un enemigo y se potencia 8 s."
	return t


# ---------------------------------------------------------------------
#  Piezas de interfaz
# ---------------------------------------------------------------------

func etiqueta(padre: Node, texto: String, tamano: int, color: Color, alineacion: HorizontalAlignment) -> Label:
	var e = Label.new()
	e.text = texto
	e.horizontal_alignment = alineacion
	e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	e.custom_minimum_size = Vector2(940, 0)
	if fuente != null:
		e.add_theme_font_override("font", fuente)
	e.add_theme_font_size_override("font_size", tamano)
	e.add_theme_color_override("font_color", color)
	e.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	e.add_theme_constant_override("outline_size", 3)
	padre.add_child(e)
	return e


func agregar_pestana(pestanas: TabContainer, titulo: String, texto: String) -> void:
	var desplazable = ScrollContainer.new()
	desplazable.name = titulo
	desplazable.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margen = MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 14)
	margen.add_theme_constant_override("margin_right", 14)
	margen.add_theme_constant_override("margin_top", 10)
	margen.add_theme_constant_override("margin_bottom", 10)
	margen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desplazable.add_child(margen)
	var e = Label.new()
	e.text = texto
	e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	e.custom_minimum_size = Vector2(880, 0)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if fuente != null:
		e.add_theme_font_override("font", fuente)
	e.add_theme_font_size_override("font_size", 17)
	e.add_theme_color_override("font_color", CREMA)
	margen.add_child(e)
	pestanas.add_child(desplazable)


func boton(padre: Node, texto: String, accion: Callable) -> Button:
	var b = Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(250, 50)
	b.focus_mode = Control.FOCUS_NONE
	if fuente != null:
		b.add_theme_font_override("font", fuente)
	b.add_theme_font_size_override("font_size", 19)
	for nombre in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(nombre, Color(1, 1, 1))
	var color = Color(0.65, 0.4, 0.1)
	b.add_theme_stylebox_override("normal", estilo_caja(color, 3, 8.0))
	b.add_theme_stylebox_override("hover", estilo_caja(color.lightened(0.25), 3, 8.0))
	b.add_theme_stylebox_override("pressed", estilo_caja(color.darkened(0.25), 3, 8.0))
	b.pressed.connect(accion)
	padre.add_child(b)
	return b


func estilo_caja(color: Color, borde: int, margen: float) -> StyleBoxFlat:
	var e = StyleBoxFlat.new()
	e.bg_color = color
	e.set_border_width_all(borde)
	e.border_color = DORADO
	e.set_corner_radius_all(8)
	e.content_margin_left = margen
	e.content_margin_right = margen
	e.content_margin_top = maxf(margen * 0.6, 6.0)
	e.content_margin_bottom = maxf(margen * 0.6, 6.0)
	return e


func estilo_pestana(color: Color) -> StyleBoxFlat:
	var e = StyleBoxFlat.new()
	e.bg_color = color
	e.set_border_width_all(2)
	e.border_color = Color(0.7, 0.52, 0.2)
	e.corner_radius_top_left = 8
	e.corner_radius_top_right = 8
	e.content_margin_left = 18.0
	e.content_margin_right = 18.0
	e.content_margin_top = 6.0
	e.content_margin_bottom = 6.0
	return e
