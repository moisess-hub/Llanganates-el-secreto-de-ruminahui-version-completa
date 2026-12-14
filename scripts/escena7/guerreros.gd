extends Node2D
# =====================================================================
#  guerreros.gd  -  ESCENA 7 · LOS GUERREROS ELEGIDOS (Capítulo 3)
#
#  Rumiñahui comprende que no puede proteger el secreto solo. Esta escena
#  se apoya en Main.tscn / main.gd (mismos controles, habilidades y combate)
#  y solo añade el "guion" de la escena. NO crea personajes nuevos y NO toca
#  los poderes de Rumiñahui.
#
#  Línea de tiempo (objetivo: unos 55 s de escena):
#    0 - 14 s   Presentación: cuatro tarjetas de 3,5 s (Rumiñahui, Waman, Puma, Kuntur)
#    14 s       Llegan dos soldados españoles y un lancero (los crea main.gd, ocultos)
#    14 s - ...  Combate (unos 30 s si se coordina bien): el jugador coordina al escuadrón con las órdenes
#    al caer el último enemigo: cierre de 6 s con la frase final de Rumiñahui
#
#  Lo que main.gd le pide a este script:
#    empezar()      al pulsar "¡Comenzar!"
#    orden_dada()   cada vez que el jugador da una orden (1-3, F, G, H, clic)
#    cierre()       cuando cae el último enemigo
#    texto_victoria()  para completar el texto del panel final
# =====================================================================

const ScriptPersonaje = preload("res://scripts/personaje.gd")

const DORADO = Color(0.98, 0.82, 0.3)
const CREMA = Color(0.96, 0.92, 0.82)
const TURQUESA = Color(0.3, 0.8, 0.76)
const VERDE = Color(0.4, 1.0, 0.5)
const ROJIZO = Color(0.95, 0.45, 0.3)

const DURACION_TARJETA: float = 3.5      # segundos que se ve cada guerrero
const T_LLEGADA: float = 14.0            # 4 tarjetas x 3,5 s: entonces llegan los españoles
const DURACION_AVISO: float = 5.0        # cuánto se ve el aviso de llegada
const DURACION_CIERRE: float = 6.0       # diálogo final de Rumiñahui antes del panel de victoria
const AVISO_SIN_ORDENES: float = 10.0    # si pasan tantos segundos sin dar órdenes, se recuerda

# heroe = índice en main.heroes (0 Rumiñahui, 1 Waman, 2 Puma, 3 Kuntur)
const TARJETAS: Array = [
	{"heroe": 0, "titulo": "RUMIÑAHUI  ·  EL GENERAL",
	 "texto": "«No puedo proteger este secreto yo solo. Mi escuadrón es la fuerza que mantiene viva la resistencia.»",
	 "funcion": "Tú lo diriges: W A S D · ESPACIO defiende · Q E R habilidades",
	 "mensaje": "Rumiñahui: «No puedo proteger este secreto yo solo.»"},
	{"heroe": 1, "titulo": "WAMAN  ·  EL GUERRERO",
	 "texto": "Pone el cuerpo frente al acero.",
	 "funcion": "En combate: sostiene la línea con la guardia en alto  (tecla 1 · G)",
	 "mensaje": "Waman, el Guerrero: sostiene la línea."},
	{"heroe": 2, "titulo": "PUMA  ·  EL YACHAK",
	 "texto": "Lee el clima y cura las heridas.",
	 "funcion": "En combate: acompaña a Rumiñahui y lo apoya de cerca  (tecla 2 · F)",
	 "mensaje": "Puma, el Yachak: apoya a Rumiñahui."},
	{"heroe": 3, "titulo": "KUNTUR  ·  EL HONDERO",
	 "texto": "Vigila desde la distancia.",
	 "funcion": "En combate: cae sobre el enemigo que le señalas  (tecla 3 · clic en un enemigo)",
	 "mensaje": "Kuntur, el Hondero: remata al enemigo señalado."},
]
const ROLES: Array = ["GENERAL", "GUERRERO", "YACHAK", "HONDERO"]

# Tres órdenes que se enseñan en esta escena: clave, título y detalle
const FILAS_ORDENES: Array = [
	["defender", "Waman al frente  ·  1 + G", "Sostiene la línea con la guardia en alto"],
	["atacar", "Kuntur ataca  ·  3 + clic en el Lancero", "Derriba al lancero antes de que hiera"],
	["seguir", "Puma apoya  ·  2 + F", "Sigue a Rumiñahui y golpea a su lado"],
]

var main: Node = null                    # main.gd (lo pone main.gd antes de añadirlo)
var fase: String = "espera"              # "espera" -> "presentacion" -> "combate" -> "cierre" -> "fin"
var t: float = 0.0                       # segundos desde "¡Comenzar!" (solo cuenta con el juego en marcha)
var t_combate: float = 0.0
var t_cierre: float = 0.0
var tarjeta_actual: int = -1
var aviso_resto: float = 0.0
var resaltado = null                     # guerrero que se está presentando
var ordenes_dadas: int = 0
var sin_ordenes: float = 0.0
var hechas: Dictionary = {"defender": false, "atacar": false, "seguir": false}

var etiquetas: Node2D                    # anillo, flecha y roles (se dibuja encima de los personajes)
var capa: CanvasLayer
var caja_tarjeta: ColorRect
var lbl_titulo: Label
var lbl_texto: Label
var lbl_funcion: Label
var caja_ordenes: ColorRect
var lbl_escuadron: Label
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


# =====================================================================
#  INTERFAZ DE LA ESCENA (tarjeta de diálogo y lista de órdenes)
# =====================================================================

func crear_interfaz() -> void:
	capa = CanvasLayer.new()      # capa 1 = la misma que main.capa_ui; al estar antes, queda DEBAJO del HUD y de los paneles
	add_child(capa)

	# --- Tarjeta de presentación / diálogo (centro, bajo la banda del título) ---
	caja_tarjeta = ColorRect.new()
	caja_tarjeta.color = Color(0.075, 0.05, 0.035, 0.9)
	caja_tarjeta.position = Vector2(240, 162)
	caja_tarjeta.size = Vector2(680, 100)
	caja_tarjeta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja_tarjeta.visible = false
	capa.add_child(caja_tarjeta)
	var filo = ColorRect.new()
	filo.color = DORADO
	filo.size = Vector2(680, 3)
	filo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja_tarjeta.add_child(filo)
	lbl_titulo = main.crear_etiqueta("", Vector2(16, 5), Vector2(648, 26), 21, DORADO, HORIZONTAL_ALIGNMENT_LEFT, caja_tarjeta)
	lbl_texto = main.crear_etiqueta("", Vector2(16, 31), Vector2(648, 42), 15, CREMA, HORIZONTAL_ALIGNMENT_LEFT, caja_tarjeta)
	lbl_funcion = main.crear_etiqueta("", Vector2(16, 74), Vector2(648, 22), 14, TURQUESA, HORIZONTAL_ALIGNMENT_LEFT, caja_tarjeta)

	# --- Lista de órdenes (derecha): solo aparece cuando llegan los españoles ---
	caja_ordenes = ColorRect.new()
	caja_ordenes.color = Color(0.075, 0.05, 0.035, 0.85)
	caja_ordenes.position = Vector2(948, 140)
	caja_ordenes.size = Vector2(316, 218)
	caja_ordenes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja_ordenes.visible = false
	capa.add_child(caja_ordenes)
	var filo2 = ColorRect.new()
	filo2.color = DORADO
	filo2.size = Vector2(316, 3)
	filo2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja_ordenes.add_child(filo2)
	main.crear_etiqueta("ÓRDENES PARA EL ESCUADRÓN", Vector2(10, 5), Vector2(296, 22), 15, DORADO, HORIZONTAL_ALIGNMENT_LEFT, caja_ordenes)
	lbl_escuadron = main.crear_etiqueta("", Vector2(10, 27), Vector2(296, 20), 13, CREMA, HORIZONTAL_ALIGNMENT_LEFT, caja_ordenes)
	for i in range(FILAS_ORDENES.size()):
		var datos: Array = FILAS_ORDENES[i]
		var y: float = 54.0 + float(i) * 54.0
		var casilla = ColorRect.new()
		casilla.color = Color(0.55, 0.45, 0.25)
		casilla.position = Vector2(10, y + 6)
		casilla.size = Vector2(18, 18)
		casilla.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caja_ordenes.add_child(casilla)
		var interior = ColorRect.new()
		interior.color = Color(0.1, 0.065, 0.04)
		interior.position = Vector2(3, 3)
		interior.size = Vector2(12, 12)
		interior.mouse_filter = Control.MOUSE_FILTER_IGNORE
		casilla.add_child(interior)
		var titulo = main.crear_etiqueta(datos[1], Vector2(36, y), Vector2(272, 24), 14, CREMA, HORIZONTAL_ALIGNMENT_LEFT, caja_ordenes)
		var detalle = main.crear_etiqueta(datos[2], Vector2(36, y + 22), Vector2(272, 24), 12, Color(0.8, 0.75, 0.65), HORIZONTAL_ALIGNMENT_LEFT, caja_ordenes)
		for etiqueta in [titulo, detalle]:
			etiqueta.autowrap_mode = TextServer.AUTOWRAP_OFF
			etiqueta.clip_text = true
		filas[datos[0]] = {"interior": interior, "titulo": titulo}


func mostrar_tarjeta(titulo: String, texto: String, funcion: String) -> void:
	lbl_titulo.text = titulo
	lbl_texto.text = texto
	lbl_funcion.text = funcion
	caja_tarjeta.visible = true


# =====================================================================
#  LÍNEA DE TIEMPO
# =====================================================================

func empezar() -> void:
	# main.gd lo llama al pulsar "¡Comenzar!"
	fase = "presentacion"
	t = 0.0
	t_combate = 0.0
	tarjeta_actual = -1


func _physics_process(delta: float) -> void:
	if main == null or fase == "espera" or fase == "fin":
		return
	if main.juego_terminado or not main.combate_activo:
		return
	t += delta
	if fase == "presentacion":
		actualizar_presentacion()
	elif fase == "combate":
		actualizar_combate(delta)
	elif fase == "cierre":
		t_cierre -= delta
		if t_cierre <= 0.0:
			fin()


func actualizar_presentacion() -> void:
	var i: int = int(t / DURACION_TARJETA)
	if i < TARJETAS.size() and i != tarjeta_actual:
		presentar(i)
	if t >= T_LLEGADA:
		llegada()


func presentar(i: int) -> void:
	# Una tarjeta por guerrero: nombre, a qué se dedica y qué orden lo maneja
	tarjeta_actual = i
	var d: Dictionary = TARJETAS[i]
	var g = main.heroes[int(d["heroe"])]
	resaltado = g
	mostrar_tarjeta(d["titulo"], d["texto"], d["funcion"])
	main.mostrar_mensaje(d["mensaje"])
	main.capa_efectos.anillo(g.position, 70.0, DORADO, 0.6, 5.0, 20.0)
	AudioManager.reproducir_sfx("ui_click", -3.0, 0.02)


func llegada() -> void:
	# Entran los españoles: dos soldados y un lancero (creados por main.gd, estaban ocultos)
	fase = "combate"
	resaltado = null
	for dato in main.emboscada.duplicate():
		var e = dato[0]
		e.position = dato[1]
		e.visible = true
		e.modulate.a = 0.0
		create_tween().tween_property(e, "modulate:a", 1.0, 0.8)
		e.en_combate = true
		e.ia_alerta = 90.0           # ya saben dónde está el escuadrón: avanzan sin dudar
		main.emboscada.erase(dato)
	mostrar_tarjeta("¡SOLDADOS ESPAÑOLES!",
		"Un grupo avanza desde el este y lo guía un lancero. Protege al escuadrón y derrótalos.",
		"Elige con 1 · 2 · 3 y da órdenes: F seguir · G defender · H reagrupar · clic en un enemigo")
	aviso_resto = DURACION_AVISO
	caja_ordenes.visible = true
	main.mostrar_mensaje("¡Soldados españoles y un lancero! El escuadrón no actúa solo: dale órdenes.")
	main.sacudir(4.0, 0.3)
	AudioManager.reproducir_sfx("transicion_inicio", -2.0, 0.0)


func actualizar_combate(delta: float) -> void:
	t_combate += delta
	if aviso_resto > 0.0:
		aviso_resto -= delta
		if aviso_resto <= 0.0 and fase == "combate":
			caja_tarjeta.visible = false
	var vivos: int = main.escuadron_vivo().size() + (1 if main.heroes[0].vivo else 0)
	lbl_escuadron.text = "Escuadrón en pie: %d / 4" % vivos
	lbl_escuadron.add_theme_color_override("font_color", CREMA if vivos == 4 else ROJIZO)
	# Recordatorio: los guerreros solo golpean si se les ordena
	if ordenes_dadas == 0:
		sin_ordenes += delta
		if sin_ordenes >= AVISO_SIN_ORDENES:
			sin_ordenes = 0.0
			main.mostrar_mensaje("¡Tus guerreros esperan órdenes! Elige con 1, 2 o 3 y pulsa F, G o haz clic en un enemigo.")


# =====================================================================
#  ÓRDENES DEL JUGADOR (main.gd avisa aquí)
# =====================================================================

func orden_dada(tipo: int, receptores: Array, blanco = null) -> void:
	if fase != "combate":
		return
	ordenes_dadas += 1
	var waman = main.heroes[1]
	var puma = main.heroes[2]
	var kuntur = main.heroes[3]
	if tipo == ScriptPersonaje.ORDEN_DEFENDER and receptores.has(waman):
		marcar("defender")
	elif tipo == ScriptPersonaje.ORDEN_ATACAR and receptores.has(kuntur) and blanco != null and blanco.nombre == "Lancero":
		marcar("atacar")
	elif (tipo == ScriptPersonaje.ORDEN_SEGUIR or tipo == ScriptPersonaje.ORDEN_REAGRUPAR) and receptores.has(puma):
		marcar("seguir")


func marcar(clave: String) -> void:
	if hechas[clave]:
		return
	hechas[clave] = true
	var fila: Dictionary = filas[clave]
	fila["interior"].color = VERDE
	fila["titulo"].add_theme_color_override("font_color", VERDE)
	AudioManager.reproducir_sfx("habilidad_lista", -4.0, 0.0)
	if hechas["defender"] and hechas["atacar"] and hechas["seguir"]:
		main.mostrar_mensaje("¡Escuadrón coordinado! Waman sostiene, Puma apoya y Kuntur remata.")
	else:
		main.mostrar_mensaje("Orden cumplida. Cada guerrero tiene su función: sigue coordinándolos.")


# =====================================================================
#  CIERRE Y FINAL
# =====================================================================

func cierre() -> void:
	# Cayó el último enemigo (main._on_murio): el escuadrón se reúne y Rumiñahui habla
	if fase == "cierre" or fase == "fin":
		return
	fase = "cierre"
	t_cierre = DURACION_CIERRE
	resaltado = null
	caja_ordenes.visible = false
	var color: Color = ScriptPersonaje.DATOS_ORDEN[ScriptPersonaje.ORDEN_REAGRUPAR]["color"]
	for g in main.escuadron_vivo():
		g.dar_orden(ScriptPersonaje.ORDEN_REAGRUPAR)     # se reúnen junto a Rumiñahui: unidos
		main.marcar_orden(g, color)
	mostrar_tarjeta("RUMIÑAHUI",
		"«Mantengámonos unidos. Mientras estemos juntos, el oro de los Llanganates estará a salvo.»",
		"Waman, Puma y Kuntur se reúnen en torno a su general.")
	main.mostrar_mensaje("Rumiñahui: «Mantengámonos unidos para proteger el oro.»")
	AudioManager.reproducir_sfx("tesoro_hallazgo", -4.0, 0.0)


func fin() -> void:
	fase = "fin"
	caja_tarjeta.visible = false
	print("Escena 7 · presentación %.0f s + combate %.1f s + cierre %.1f s = %.1f s de escena" % [T_LLEGADA, t_combate, DURACION_CIERRE, T_LLEGADA + t_combate + DURACION_CIERRE])
	main.terminar(true)


func texto_victoria(base: String) -> String:
	var caidos: Array = []
	for i in range(1, main.heroes.size()):
		if not main.heroes[i].vivo:
			caidos.append(main.heroes[i])
	if caidos.is_empty():
		return base + "\n\nNadie del escuadrón cayó: así se protege un secreto."
	return base + "\n\nCayeron en el combate: %s. Su sacrificio mantiene viva la resistencia." % main.nombres(caidos)


# =====================================================================
#  DIBUJO: el oro que se protege (debajo de los personajes) y las marcas (encima)
# =====================================================================

func elipse(centro: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var puntos := PackedVector2Array()
	for k in range(25):
		var ang: float = TAU * float(k) / 24.0
		puntos.append(centro + Vector2(cos(ang) * rx, sin(ang) * ry))
	return puntos


func lingote(centro: Vector2, escala: float = 1.0) -> void:
	# Lingote de oro: cara de arriba clara y frente más oscura
	var frente := PackedVector2Array([Vector2(-18, 0), Vector2(18, 0), Vector2(14, -13), Vector2(-14, -13)])
	var arriba := PackedVector2Array([Vector2(-14, -13), Vector2(14, -13), Vector2(10, -19), Vector2(-10, -19)])
	for i in range(4):
		frente[i] = centro + frente[i] * escala
		arriba[i] = centro + arriba[i] * escala
	draw_colored_polygon(frente, Color(0.85, 0.62, 0.14))
	draw_colored_polygon(arriba, Color(1.0, 0.86, 0.35))
	draw_polyline(PackedVector2Array([frente[0], frente[1], frente[2], frente[3], frente[0]]), Color(0.45, 0.3, 0.06), 1.5)


func _draw() -> void:
	# Reserva de oro a la izquierda del campo: lo que el escuadrón debe proteger
	var base := Vector2(110, 548)
	draw_colored_polygon(elipse(base + Vector2(0, 10), 84.0, 17.0), Color(0, 0, 0, 0.30))
	for lado in [-1.0, 1.0]:                                   # dos sacos de tela
		var s: Vector2 = base + Vector2(60.0 * lado, 2)
		draw_colored_polygon(elipse(s + Vector2(0, -16), 22.0, 22.0), Color(0.55, 0.4, 0.24))
		draw_colored_polygon(PackedVector2Array([s + Vector2(-8, -34), s + Vector2(8, -34), s + Vector2(5, -42), s + Vector2(-5, -42)]), Color(0.45, 0.32, 0.18))
		draw_line(s + Vector2(-8, -35), s + Vector2(8, -35), Color(0.85, 0.7, 0.35), 3.0)
	for k in range(3):
		lingote(base + Vector2(-34.0 + float(k) * 34.0, 0))
	for k in range(2):
		lingote(base + Vector2(-17.0 + float(k) * 34.0, -17))
	lingote(base + Vector2(0, -34))
	var brillo: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 320.0)    # destello
	var p: Vector2 = base + Vector2(6, -44)
	draw_line(p + Vector2(-9, 0), p + Vector2(9, 0), Color(1, 1, 0.85, brillo), 2.0)
	draw_line(p + Vector2(0, -9), p + Vector2(0, 9), Color(1, 1, 0.85, brillo), 2.0)


func _dibujar_etiquetas() -> void:
	if main == null or main.heroes.is_empty() or fase == "espera" or fase == "fin":
		return
	var fuente: Font = main.fuente if main.fuente != null else ThemeDB.fallback_font
	var reloj: float = float(Time.get_ticks_msec()) / 1000.0
	# Función de cada guerrero, bajo sus pies
	for i in range(1, main.heroes.size()):
		var g = main.heroes[i]
		if not g.vivo:
			continue
		var sitio: Vector2 = g.position + Vector2(-60, 17)
		etiquetas.draw_string_outline(fuente, sitio, ROLES[i], HORIZONTAL_ALIGNMENT_CENTER, 120.0, 12, 4, Color(0, 0, 0, 0.9))
		etiquetas.draw_string(fuente, sitio, ROLES[i], HORIZONTAL_ALIGNMENT_CENTER, 120.0, 12, Color(DORADO.r, DORADO.g, DORADO.b, 0.9))
	# Guerrero que se está presentando: anillo de luz y flecha dorada sobre su cabeza
	if resaltado != null and resaltado.vivo and fase == "presentacion":
		var pulso: float = 0.5 + 0.5 * sin(reloj * 6.0)
		var centro: Vector2 = resaltado.position + Vector2(0, 4)
		var anillo := PackedVector2Array()
		for k in range(41):
			var ang: float = TAU * float(k) / 40.0
			anillo.append(centro + Vector2(cos(ang) * (52.0 + pulso * 6.0), sin(ang) * (18.0 + pulso * 2.0)))
		etiquetas.draw_polyline(anillo, DORADO, 4.0)
		var punta: Vector2 = resaltado.position + Vector2(0, -182.0 + pulso * 6.0)
		etiquetas.draw_colored_polygon(PackedVector2Array([punta, punta + Vector2(-13, -20), punta + Vector2(13, -20)]), DORADO)
