extends Node2D
# =====================================================================
#  juramento.gd  -  ESCENA 9 · EL JURAMENTO DE RUMIÑAHUI
#
#  Usa Main.tscn / main.gd (mismos controles y combate) y añade el guion.
#
#  Línea de tiempo (objetivo: unos 55 s):
#    "juramento"  10 s   narración (Enter / Espacio / clic pasa de línea)
#    "marcha"    3,5 s   el escuadrón llega al antiguo paso
#    "combate"   ~30 s   2 soldados y 2 lanceros; a los 8 s carga el caballero
#    "hallazgo"    8 s   descubren que se prepara un ataque mayor
#  Al ganar se desbloquea el ESPÍRITU DEL HALCÓN de Waman (ver main.gd y campana.gd).
# =====================================================================

const ScriptPersonaje = preload("res://scripts/personaje.gd")

const DORADO = Color(0.98, 0.82, 0.3)
const CREMA = Color(0.96, 0.92, 0.82)
const ROJIZO = Color(0.95, 0.45, 0.3)

const LINEAS: Array = [
	"«Este oro es sagrado. No pagará las armas que quieren conquistar a nuestros pueblos.»",
	"Waman, Puma y Kuntur ponen la mano sobre el corazón junto a su general.",
	"«Juramos proteger el oro e impedir que los españoles lo utilicen. Mientras quede uno en pie.»",
]
const DURACION_LINEA: float = 3.4
const DURACION_MARCHA: float = 3.5
const ENTRADA_CABALLERO: float = 8.0
const DURACION_HALLAZGO: float = 8.0
const PUESTO = Vector2(420, 535)      # la posición que hay que defender
const X_LIMITE: float = 270.0         # si un español la rebasa, el paso fue vulnerado

var main: Node = null
var fase: String = "espera"
var t: float = 0.0
var t_fase: float = 0.0
var linea: int = 0
var paso_vulnerado: bool = false
var caballero = null
var caballero_dato: Array = []

var capa_narracion: CanvasLayer = null
var lbl_linea: Label
var capa: CanvasLayer
var caja_tarjeta: ColorRect
var lbl_titulo: Label
var lbl_texto: Label


func _ready() -> void:
	capa = CanvasLayer.new()
	add_child(capa)
	caja_tarjeta = ColorRect.new()
	caja_tarjeta.color = Color(0.075, 0.05, 0.035, 0.9)
	caja_tarjeta.position = Vector2(240, 162)
	caja_tarjeta.size = Vector2(680, 84)
	caja_tarjeta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja_tarjeta.visible = false
	capa.add_child(caja_tarjeta)
	lbl_titulo = main.crear_etiqueta("", Vector2(16, 5), Vector2(648, 26), 21, DORADO, HORIZONTAL_ALIGNMENT_LEFT, caja_tarjeta)
	lbl_texto = main.crear_etiqueta("", Vector2(16, 33), Vector2(648, 46), 15, CREMA, HORIZONTAL_ALIGNMENT_LEFT, caja_tarjeta)


func _process(_delta: float) -> void:
	queue_redraw()


func mostrar_tarjeta(titulo: String, texto: String) -> void:
	lbl_titulo.text = titulo
	lbl_texto.text = texto
	caja_tarjeta.visible = true


func cambiar_fase(nueva: String) -> void:
	fase = nueva
	t_fase = 0.0


# --- Narración del juramento -----------------------------------------

func empezar() -> void:
	t = 0.0
	linea = 0
	# El caballero se aparta de la emboscada: entra más tarde
	for dato in main.emboscada.duplicate():
		if dato[0].nombre == "Caballero":
			caballero = dato[0]
			caballero_dato = dato
			main.emboscada.erase(dato)
	for h in main.heroes:
		h.en_combate = false          # nadie se mueve ni usa habilidades durante el juramento
	crear_narracion()
	cambiar_fase("juramento")


func crear_narracion() -> void:
	capa_narracion = CanvasLayer.new()
	capa_narracion.layer = 10
	add_child(capa_narracion)
	var fondo = ColorRect.new()
	fondo.color = Color(0.03, 0.02, 0.02)
	fondo.size = Vector2(1280, 720)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	fondo.gui_input.connect(_clic_narracion)
	capa_narracion.add_child(fondo)
	var foto = TextureRect.new()
	foto.texture = Campania.cargar_imagen("res://imagenes/fogata_juramento.png")
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	foto.size = Vector2(1280, 530)
	foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fondo.add_child(foto)
	main.crear_etiqueta("EL JURAMENTO DE RUMIÑAHUI", Vector2(0, 540), Vector2(1280, 40), 30, DORADO, HORIZONTAL_ALIGNMENT_CENTER, fondo)
	lbl_linea = main.crear_etiqueta(LINEAS[0], Vector2(140, 590), Vector2(1000, 70), 21, CREMA, HORIZONTAL_ALIGNMENT_CENTER, fondo)
	main.crear_etiqueta("Enter o clic: continuar", Vector2(0, 680), Vector2(1260, 24), 13, CREMA, HORIZONTAL_ALIGNMENT_RIGHT, fondo)


func _clic_narracion(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		avanzar_linea()


func _unhandled_input(event: InputEvent) -> void:
	if fase != "juramento":
		return
	var tecla = event as InputEventKey
	if tecla != null and tecla.pressed and not tecla.echo and tecla.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		avanzar_linea()


func avanzar_linea() -> void:
	if fase != "juramento":
		return
	linea += 1
	t_fase = 0.0
	if linea < LINEAS.size():
		lbl_linea.text = LINEAS[linea]
	else:
		llegar_al_paso()


func llegar_al_paso() -> void:
	cambiar_fase("marcha")
	capa_narracion.queue_free()
	capa_narracion = null
	for h in main.heroes:
		h.en_combate = true
	main.heroes[0].ir_a(PUESTO)        # el escuadrón lo sigue en formación
	mostrar_tarjeta("EL ANTIGUO PASO", "El escuadrón llega a las ruinas que dominan el camino de la montaña.")
	AudioManager.reproducir_sfx("transicion_escena", -4.0, 0.0)


# --- Combate ----------------------------------------------------------

func orden_dada(_tipo: int, _receptores: Array, _blanco = null) -> void:
	pass


func _physics_process(delta: float) -> void:
	if main == null or fase == "espera" or fase == "fin":
		return
	if main.juego_terminado or not main.combate_activo:
		return
	t += delta
	t_fase += delta
	if fase == "juramento" and t_fase >= DURACION_LINEA:
		avanzar_linea()
	elif fase == "marcha" and t_fase >= DURACION_MARCHA:
		cerrar_el_paso()
	elif fase == "combate":
		if t_fase >= 6.0 and t_fase < ENTRADA_CABALLERO:
			caja_tarjeta.visible = false
		if not caballero_dato.is_empty() and (t_fase >= ENTRADA_CABALLERO or main.enemigos_vivos().size() <= 3):
			entra_el_caballero()
		elif caballero_dato.is_empty() and t_fase >= 14.0:
			caja_tarjeta.visible = false
		vigilar_paso()
	elif fase == "hallazgo" and t_fase >= DURACION_HALLAZGO:
		fin()


func hacer_entrar(dato: Array) -> void:
	var e = dato[0]
	e.position = dato[1]
	e.visible = true
	e.modulate.a = 0.0
	create_tween().tween_property(e, "modulate:a", 1.0, 0.6)
	e.en_combate = true
	e.ia_alerta = 90.0


func cerrar_el_paso() -> void:
	cambiar_fase("combate")
	for dato in main.emboscada.duplicate():
		hacer_entrar(dato)
		main.emboscada.erase(dato)
	mostrar_tarjeta("¡QUIEREN CERRAR EL PASO!",
		"Defiende las ruinas: que ningún español pase de los estandartes. G cubre, clic ataca, H reagrupa.")
	main.sacudir(3.0, 0.25)
	AudioManager.reproducir_sfx("transicion_inicio", -2.0, 0.0)


func entra_el_caballero() -> void:
	hacer_entrar(caballero_dato)
	caballero_dato = []
	t_fase = ENTRADA_CABALLERO      # así el aviso se ve 6 s completos
	mostrar_tarjeta("¡UN CABALLERO!", "Aguanta mucho y golpea fuerte. Rodéalo con el escuadrón y usa tus habilidades.")
	main.sacudir(6.0, 0.4)
	AudioManager.reproducir_sfx("transicion_inicio", -2.0, 0.0)


func vigilar_paso() -> void:
	if paso_vulnerado:
		return
	for e in main.enemigos:
		if e.vivo and e.visible and e.position.x < X_LIMITE:
			paso_vulnerado = true
			main.mostrar_mensaje("¡Un español ha rebasado los estandartes! Deténlo.")


# --- Final ------------------------------------------------------------

func cierre() -> void:
	# Cayó el último enemigo (main._on_murio)
	if fase == "hallazgo" or fase == "fin":
		return
	cambiar_fase("hallazgo")
	for g in main.escuadron_vivo():
		g.dar_orden(ScriptPersonaje.ORDEN_REAGRUPAR)
	mostrar_tarjeta("¡SE PREPARA UN ATAQUE MAYOR!",
		"Kuntur: «General, mire el valle... cientos de antorchas. Lo de hoy era solo la avanzada.»")
	main.mostrar_mensaje("Los españoles reúnen un ejército al otro lado de la montaña.")
	AudioManager.reproducir_sfx("misterio_revelacion", -4.0, 0.0)


func fin() -> void:
	fase = "fin"
	caja_tarjeta.visible = false
	print("Escena 9 · duración real: %.1f s" % t)
	main.terminar(true)


func texto_victoria(base: String) -> String:
	if paso_vulnerado:
		return base + "\nEl enemigo llegó a rebasar la posición, pero no pudo tomarla."
	return base + "\nNingún español pasó de los estandartes."


# --- Dibujo: ruinas, estandartes y el ejército a lo lejos -------------

func _draw() -> void:
	# Torreón y muro en ruinas
	for fila in range(5):
		for k in range(2):
			dibujar_bloque(40.0 + k * 46.0 + (fila % 2) * 8.0, 444.0 - fila * 30.0)
	for k in range(7):
		dibujar_bloque(520.0 + k * 46.0, 444.0)
		if k % 3 == 0:
			dibujar_bloque(520.0 + k * 46.0, 414.0)
	# Estandartes que marcan la posición
	var onda: float = sin(float(Time.get_ticks_msec()) / 280.0) * 4.0
	for base in [Vector2(X_LIMITE, 476), Vector2(X_LIMITE, 610)]:
		draw_line(base, base + Vector2(0, -74), Color(0.36, 0.23, 0.12), 5.0)
		draw_colored_polygon(PackedVector2Array([base + Vector2(2, -74), base + Vector2(38, -66 + onda), base + Vector2(2, -52)]),
			ROJIZO if paso_vulnerado else DORADO)
	# Las antorchas del ejército que se acerca
	if fase == "hallazgo" or fase == "fin":
		var a: float = clampf(t_fase / 2.0, 0.0, 1.0)
		draw_rect(Rect2(770, 270, 490, 110), Color(0.05, 0.02, 0.03, 0.55 * a))
		for i in range(60):
			var p := Vector2(785.0 + fmod(i * 83.0, 460.0), 300.0 + fmod(i * 37.0, 68.0))
			var llama: float = 2.5 + sin(float(Time.get_ticks_msec()) / 110.0 + i) * 1.0
			draw_line(p, p + Vector2(0, 10), Color(0.08, 0.05, 0.04, a), 3.0)
			draw_circle(p, llama * 2.4, Color(1.0, 0.45, 0.1, 0.25 * a))
			draw_circle(p, llama, Color(1.0, 0.8, 0.3, a))


func dibujar_bloque(x: float, y: float) -> void:
	draw_rect(Rect2(x, y, 44, 28), Color(0.44, 0.41, 0.37))
	draw_rect(Rect2(x, y, 44, 28), Color(0.2, 0.18, 0.15), false, 2.0)
	draw_rect(Rect2(x, y, 44, 4), Color(0.3, 0.45, 0.22, 0.8))
