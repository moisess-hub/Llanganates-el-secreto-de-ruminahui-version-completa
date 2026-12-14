
extends PanelContainer

signal continuar

# Texto que mostrará la caja
@export_multiline var texto: String = "En los Llanganates, cada decisión pesa. Apresurarse puede dejarte al descubierto; detenerse demasiado puede darle ventaja al enemigo.\nEl eco de los pasos españoles ya se escucha detrás de las crestas. Rumiñahui avanza con el semblante duro, decidido a que este oro no vuelva a ser moneda de traición.\nPrepárense. La huida comienza ahora."

const RUTA_FUENTE = "res://fuentes/Lora-Bold.ttf"

const DORADO = Color(0.98, 0.82, 0.3)
const CREMA = Color(0.96, 0.92, 0.82)
const MARRON = Color(0.075, 0.05, 0.035, 0.96)

var cuerpo: RichTextLabel
var boton: Button
var escritura: Tween
var texto_completo: bool = false
var ya_continuo: bool = false


func _ready() -> void:
	crear_caja()
	mostrar_texto()


func crear_caja() -> void:
	# Posición: parte inferior de la pantalla
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)

	offset_left = 70
	offset_top = -300
	offset_right = -70
	offset_bottom = -50

	# Apariencia exterior
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = MARRON
	estilo.border_color = DORADO
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(10)
	estilo.shadow_color = Color(0, 0, 0, 0.5)
	estilo.shadow_size = 8

	add_theme_stylebox_override("panel", estilo)

	# Márgenes interiores
	var margen := MarginContainer.new()
	margen.add_theme_constant_override("margin_left", 28)
	margen.add_theme_constant_override("margin_right", 28)
	margen.add_theme_constant_override("margin_top", 18)
	margen.add_theme_constant_override("margin_bottom", 14)
	add_child(margen)

	# Organización vertical
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 12)
	margen.add_child(columna)

	# Encabezado
	var encabezado := Label.new()
	encabezado.text = "LLANGANATES  •  EL VIAJE COMIENZA"
	encabezado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	encabezado.add_theme_color_override("font_color", DORADO)
	encabezado.add_theme_font_size_override("font_size", 20)
	columna.add_child(encabezado)

	# Texto principal
	cuerpo = RichTextLabel.new()
	cuerpo.bbcode_enabled = false
	cuerpo.fit_content = true
	cuerpo.scroll_active = false
	cuerpo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cuerpo.custom_minimum_size = Vector2(0, 100)

	cuerpo.add_theme_color_override("default_color", CREMA)
	cuerpo.add_theme_font_size_override("normal_font_size", 19)

	columna.add_child(cuerpo)

	# Botón continuar
	boton = Button.new()
	boton.text = "Continuar"
	boton.custom_minimum_size = Vector2(150, 38)
	boton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	boton.visible = false

	boton.add_theme_color_override("font_color", CREMA)
	boton.add_theme_color_override("font_hover_color", DORADO)
	boton.add_theme_color_override("font_pressed_color", DORADO)

	boton.pressed.connect(avanzar)
	boton.mouse_entered.connect(func(): AudioManager.reproducir_sfx("ui_hover", -4.0, 0.03))
	columna.add_child(boton)

	# Cargar fuente original
	if ResourceLoader.exists(RUTA_FUENTE):
		var fuente = load(RUTA_FUENTE) as Font
		encabezado.add_theme_font_override("font", fuente)
		cuerpo.add_theme_font_override("normal_font", fuente)
		boton.add_theme_font_override("font", fuente)


func mostrar_texto() -> void:
	cuerpo.text = texto
	cuerpo.visible_ratio = 0.0

	texto_completo = false
	boton.visible = false

	var caracteres := cuerpo.get_total_character_count()
	var duracion := maxf(0.8, float(caracteres) / 42.0)

	escritura = create_tween()
	escritura.tween_property(
		cuerpo,
		"visible_ratio",
		1.0,
		duracion
	)

	escritura.finished.connect(al_terminar_escritura)


func al_terminar_escritura() -> void:
	texto_completo = true
	cuerpo.visible_ratio = 1.0
	boton.visible = true


func avanzar() -> void:
	if ya_continuo:
		return

	# Si todavía se está escribiendo, mostrar todo inmediatamente
	if not texto_completo:
		if escritura and escritura.is_running():
			escritura.kill()

		cuerpo.visible_ratio = 1.0
		al_terminar_escritura()
		return

	# Si ya terminó, continuar con la siguiente parte
	ya_continuo = true
	AudioManager.reproducir_sfx("ui_click", -2.0, 0.02)
	continuar.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.pressed and not event.echo:
			if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
				avanzar()
				get_viewport().set_input_as_handled()
