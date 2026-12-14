extends Node2D
# =====================================================================
#  paso.gd  -  ESCENA 8 · LA PRUEBA DEL ESCUADRÓN
#
#  Un antiguo paso de montaña bloqueado por los españoles. Usa Main.tscn /
#  main.gd (mismos controles, habilidades y combate) y añade el guion.
#
#  Línea de tiempo (objetivo: unos 55 s):
#    "intro"    3,5 s  el escuadrón encuentra el paso bloqueado
#    "seguir"          pulsar F (o H) para avanzar en formación
#    "avance"   ~3 s   acercarse: aparecen dos soldados, un mosquetero y un fraile
#    "defensa"         pulsar G antes de la descarga del mosquetero
#    "combate"  ~30 s  atacar al fraile (clic): cura a sus compañeros
#    "cierre"   6 s    la barrera cae y el escuadrón se prepara para la última defensa
# =====================================================================

const ScriptPersonaje = preload("res://scripts/personaje.gd")

const DORADO = Color(0.98, 0.82, 0.3)
const CREMA = Color(0.96, 0.92, 0.82)
const TURQUESA = Color(0.3, 0.8, 0.76)
const VERDE = Color(0.4, 1.0, 0.5)
const ROJIZO = Color(0.95, 0.45, 0.3)

const DURACION_INTRO: float = 3.5
const ESPERA_AVANCE: float = 4.0      # si Rumiñahui no avanza, los españoles salen igual
const X_EMBOSCADA: float = 420.0      # al llegar aquí aparecen
const TIEMPO_GUARDIA: float = 1.6     # desde que se pulsa G hasta la descarga
const DANO_DESCARGA: int = 16         # con la guardia en alto se queda en 6
const DURACION_CIERRE: float = 6.0
const RECORDATORIO: float = 5.0

const FILAS: Array = [
	["seguir", "1.  F  ·  Avanzar en formación"],
	["defender", "2.  G  ·  Cubrirse de la descarga"],
	["atacar", "3.  Clic en el Fraile  ·  Atacar"],
]

var main: Node = null
var fase: String = "espera"
var t: float = 0.0                 # segundos totales de escena
var t_fase: float = 0.0
var t_guardia: float = -1.0        # -1 = todavía no se ha pulsado G
var recordar: float = 0.0
var escudo_roto: bool = false      # el fraile está protegido hasta que un guerrero lo ataca
var apertura: float = 0.0          # 0 = paso cerrado, 1 = abierto
var fraile = null
var mosquetero = null
var hechas: Dictionary = {"seguir": false, "defender": false, "atacar": false}

var etiquetas: Node2D
var capa: CanvasLayer
var caja_tarjeta: ColorRect
var lbl_titulo: Label
var lbl_texto: Label
var caja_ordenes: ColorRect
var filas: Dictionary = {}


func _ready() -> void:
	crear_interfaz()
	etiquetas = Node2D.new()
	etiquetas.z_index = 10
	etiquetas.draw.connect(_dibujar_etiquetas)
	add_child(etiquetas)


func _process(_delta: float) -> void:
	queue_redraw()
	if etiquetas != null:
		etiquetas.queue_redraw()


func crear_interfaz() -> void:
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

	caja_ordenes = ColorRect.new()
	caja_ordenes.color = Color(0.075, 0.05, 0.035, 0.85)
	caja_ordenes.position = Vector2(948, 140)
	caja_ordenes.size = Vector2(316, 112)
	caja_ordenes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja_ordenes.visible = false
	capa.add_child(caja_ordenes)
	main.crear_etiqueta("LA PRUEBA DEL ESCUADRÓN", Vector2(10, 5), Vector2(296, 22), 15, DORADO, HORIZONTAL_ALIGNMENT_LEFT, caja_ordenes)
	for i in range(FILAS.size()):
		filas[FILAS[i][0]] = main.crear_etiqueta(FILAS[i][1], Vector2(10, 32 + i * 25), Vector2(296, 22), 14, CREMA, HORIZONTAL_ALIGNMENT_LEFT, caja_ordenes)


func mostrar_tarjeta(titulo: String, texto: String) -> void:
	lbl_titulo.text = titulo
	lbl_texto.text = texto
	caja_tarjeta.visible = true


func marcar(clave: String) -> void:
	if hechas[clave]:
		return
	hechas[clave] = true
	filas[clave].add_theme_color_override("font_color", VERDE)
	AudioManager.reproducir_sfx("habilidad_lista", -4.0, 0.0)


func cambiar_fase(nueva: String) -> void:
	fase = nueva
	t_fase = 0.0
	recordar = 0.0


# --- Lo que main.gd le pide a este script -----------------------------

func empezar() -> void:
	for e in main.enemigos:
		if e.nombre == "Fraile":
			fraile = e
			fraile.parapetado = true
			fraile.sanado.connect(main._on_sanado)
		elif e.nombre == "Mosquetero":
			mosquetero = e
	t = 0.0
	cambiar_fase("intro")
	caja_ordenes.visible = true
	mostrar_tarjeta("EL PASO ESTÁ BLOQUEADO",
		"Entre las ruinas del antiguo camino, los españoles han levantado una barrera. No hay otra ruta.")


func orden_dada(tipo: int, _receptores: Array, blanco = null) -> void:
	var sigue: bool = tipo == ScriptPersonaje.ORDEN_SEGUIR or tipo == ScriptPersonaje.ORDEN_REAGRUPAR
	if fase == "seguir" and sigue:
		marcar("seguir")
		cambiar_fase("avance")
		mostrar_tarjeta("EN FORMACIÓN", "Avanza hacia la barrera (W A S D o clic en el suelo).")
	elif fase == "defensa" and tipo == ScriptPersonaje.ORDEN_DEFENDER and t_guardia < 0.0:
		marcar("defender")
		t_guardia = TIEMPO_GUARDIA
		mostrar_tarjeta("¡GUARDIA EN ALTO!", "Aguanta la descarga. Tú puedes cubrirte con ESPACIO.")
	elif tipo == ScriptPersonaje.ORDEN_ATACAR and blanco != null and blanco == fraile and (fase == "defensa" or fase == "combate"):
		marcar("atacar")


func _physics_process(delta: float) -> void:
	if main == null or fase == "espera" or fase == "fin":
		return
	if main.juego_terminado or not main.combate_activo:
		return
	t += delta
	t_fase += delta
	recordar += delta
	actualizar_escudo()
	if fase == "intro" and t_fase >= DURACION_INTRO:
		cambiar_fase("seguir")
		mostrar_tarjeta("ORDEN DE SEGUIMIENTO", "Pulsa F para que el escuadrón avance contigo en formación.")
	elif fase == "seguir" and recordar >= RECORDATORIO:
		recordar = 0.0
		main.mostrar_mensaje("El escuadrón espera: pulsa F para avanzar.")
	elif fase == "avance" and (main.heroes[0].position.x >= X_EMBOSCADA or t_fase >= ESPERA_AVANCE):
		aparecer_enemigos()
	elif fase == "defensa":
		actualizar_defensa(delta)
	elif fase == "combate":
		if t_fase >= 6.0:
			caja_tarjeta.visible = false
		if not hechas["atacar"] and recordar >= RECORDATORIO and fraile.vivo:
			recordar = 0.0
			main.mostrar_mensaje("¡El Fraile cura a los suyos! Haz clic sobre él para atacarlo.")
	elif fase == "cierre":
		apertura = minf(1.0, apertura + delta / 2.5)
		if t_fase >= DURACION_CIERRE:
			fin()


func actualizar_escudo() -> void:
	if escudo_roto or fraile == null:
		return
	for g in main.escuadron_vivo():
		if g.orden == ScriptPersonaje.ORDEN_ATACAR and g.objetivo_orden == fraile:
			escudo_roto = true
	if main.escuadron_vivo().is_empty():
		escudo_roto = true              # sin escuadrón no se puede exigir la orden
	if escudo_roto:
		fraile.parapetado = false


func aparecer_enemigos() -> void:
	cambiar_fase("defensa")
	t_guardia = -1.0
	for dato in main.emboscada.duplicate():
		var e = dato[0]
		e.position = dato[1]
		e.visible = true
		e.modulate.a = 0.0
		create_tween().tween_property(e, "modulate:a", 1.0, 0.6)
		main.emboscada.erase(dato)
	mostrar_tarjeta("¡EL MOSQUETERO APUNTA!",
		"Pulsa G: el escuadrón se cubre antes de la descarga (recibe un 60 % menos de daño).")
	main.sacudir(3.0, 0.25)
	AudioManager.reproducir_sfx("transicion_inicio", -2.0, 0.0)


func actualizar_defensa(delta: float) -> void:
	if mosquetero.vivo:
		if t_guardia < 0.0:
			if recordar >= RECORDATORIO:
				recordar = 0.0
				main.mostrar_mensaje("Pulsa G para cubrir al escuadrón (0 selecciona a todos).")
			return
		t_guardia -= delta
		if t_guardia > 0.0:
			return
		descarga()
	empezar_combate()


func descarga() -> void:
	AudioManager.reproducir_sfx_en("disparo_arcabuz", mosquetero.position, -1.0)
	mosquetero.animar("atacar", 0.5)
	for h in main.heroes:
		if not h.vivo:
			continue
		main.disparar_bala(mosquetero, h)
		var real: int = h.recibir_dano(DANO_DESCARGA)
		main.mostrar_numero(h, "-" + str(real), ROJIZO)
	main.sacudir(5.0, 0.3)


func empezar_combate() -> void:
	cambiar_fase("combate")
	for e in main.enemigos:
		if e.vivo:
			e.en_combate = true
			e.ia_alerta = 90.0
	mostrar_tarjeta("¡AHORA, AL FRAILE!",
		"Cura a sus compañeros y solo cae fácil si tu escuadrón lo ataca: haz clic sobre él. Q aturde y corta su cura.")


func cierre() -> void:
	# Cayó el último enemigo (main._on_murio)
	if fase == "cierre" or fase == "fin":
		return
	cambiar_fase("cierre")
	caja_ordenes.visible = false
	var color: Color = ScriptPersonaje.DATOS_ORDEN[ScriptPersonaje.ORDEN_REAGRUPAR]["color"]
	for g in main.escuadron_vivo():
		g.dar_orden(ScriptPersonaje.ORDEN_REAGRUPAR)
		main.marcar_orden(g, color)
	mostrar_tarjeta("RUMIÑAHUI",
		"«El paso es nuestro. Luchamos como uno solo. Preparen las armas: defenderemos nuestra última posición.»")
	main.mostrar_mensaje("La barrera cae. El camino hacia la última posición está abierto.")
	AudioManager.reproducir_sfx("tesoro_hallazgo", -4.0, 0.0)


func fin() -> void:
	fase = "fin"
	caja_tarjeta.visible = false
	print("Escena 8 · duración real: %.1f s" % t)
	main.terminar(true)


func texto_victoria(base: String) -> String:
	var caidos: Array = []
	for i in range(1, main.heroes.size()):
		if not main.heroes[i].vivo:
			caidos.append(main.heroes[i])
	if caidos.is_empty():
		return base + "\n\nEl escuadrón entero sigue en pie."
	return base + "\n\nCayeron en el paso: %s." % main.nombres(caidos)


# --- Dibujo: ruinas, vegetación y barrera (detrás de los personajes) ---

func bloque(x: float, y: float, w: float, h: float, tono: float = 0.0) -> void:
	draw_rect(Rect2(x, y, w, h), Color(0.47, 0.44, 0.39).darkened(tono))
	draw_rect(Rect2(x, y, w, h), Color(0.2, 0.18, 0.15), false, 2.0)
	draw_rect(Rect2(x, y, w, 4), Color(0.3, 0.45, 0.22, 0.8))        # musgo


func mata(p: Vector2) -> void:
	for k in range(7):
		var ang: float = deg_to_rad(-160.0 + k * 23.0)
		draw_line(p, p + Vector2.from_angle(ang) * 26.0, Color(0.33, 0.5, 0.24), 3.0)


func _draw() -> void:
	# Muros incas en ruinas al fondo (piedra trapezoidal, puerta rota)
	for base_x in [150.0, 620.0]:
		for fila in range(3):
			var piezas: int = 5 - fila
			for k in range(piezas):
				bloque(base_x + k * 44.0 + fila * 18.0, 444.0 - fila * 30.0, 42.0, 28.0, 0.06 * ((k + fila) % 3))
	bloque(440, 388, 26, 84)
	bloque(528, 404, 26, 68, 0.1)
	bloque(432, 368, 80, 20)
	for p in [Vector2(120, 474), Vector2(400, 470), Vector2(580, 476), Vector2(880, 470), Vector2(330, 610), Vector2(960, 612)]:
		mata(p)
	# Peñascos que estrechan el paso
	draw_colored_polygon(PackedVector2Array([Vector2(1130, 472), Vector2(1170, 250), Vector2(1215, 340), Vector2(1280, 215), Vector2(1280, 472)]), Color(0.23, 0.22, 0.22))
	# Barrera de estacas y piedras: se derrumba al vencer
	var giro: float = apertura * 1.45
	for k in range(5):
		var pie := Vector2(1190.0 + k * 19.0, 478.0 + k * 29.0)
		draw_line(pie, pie + Vector2.from_angle(-PI / 2.0 + giro + 0.12 * (k % 2)) * 92.0, Color(0.36, 0.23, 0.12), 10.0)
		bloque(pie.x - 18.0 + apertura * 45.0, pie.y - 16.0, 34.0, 20.0, 0.1)


func _dibujar_etiquetas() -> void:
	if fraile == null or not fraile.vivo or not fraile.visible:
		return
	var fuente: Font = main.fuente if main.fuente != null else ThemeDB.fallback_font
	var texto: String = "OBJETIVO PRIORITARIO"
	var color: Color = DORADO
	if fraile.cura_carga > 0.0:
		texto = "¡VA A CURAR!"
		color = VERDE
		etiquetas.draw_arc(fraile.position + Vector2(0, -62), 48.0, 0.0, TAU, 32, VERDE, 4.0)
	elif not escudo_roto:
		texto = "PROTEGIDO · ¡atácalo!"
		color = TURQUESA
	var sitio: Vector2 = fraile.position + Vector2(-90, -196)
	etiquetas.draw_string_outline(fuente, sitio, texto, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 14, 5, Color.BLACK)
	etiquetas.draw_string(fuente, sitio, texto, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 14, color)
