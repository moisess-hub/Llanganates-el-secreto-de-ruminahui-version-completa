extends Node2D
# =====================================================================
#  main.gd  -  Script principal del juego
#  Construye toda la escena por código y vigila el combate.
#
#  Cómo se juega:
#    - Tú controlas a Rumiñahui (WASD, flechas o clic en el suelo).
#    - Tus 3 guerreros incas NO atacan solos: obedecen tus órdenes
#      (1 2 3 elegir · F seguir · G defender · H reagrupar · clic en un enemigo: atacar).
#    - Los enemigos piensan solos (IA en personaje.gd): detectan, eligen objetivo,
#      avisan antes de golpear, se apartan, se retiran y cada tipo pelea distinto.
#    - Cuando la zona de ataque de un personaje TOCA (colisiona con)
#      el cuerpo de un rival, ataca (los guerreros, solo si es su objetivo).
#    - Mantén ESPACIO para defenderte.
#    - Toca las hierbas verdes del suelo para curar al escuadrón.
# =====================================================================

# Cargamos los otros scripts del proyecto
const ScriptFondo = preload("res://scripts/escena1/fondo.gd")
const ScriptPersonaje = preload("res://scripts/escena1/personaje.gd")
const ScriptHierba = preload("res://scripts/escena1/hierba.gd")
const ScriptEfectos = preload("res://scripts/escena1/efectos.gd")
const ScriptUiAndina = preload("res://scripts/escena1/ui_andina.gd")

const RUTA_FUENTE = "res://fuentes/Lora-Bold.ttf"
const ANCHO = 1280
const ALTO = 720
# Paleta andina: dorados, marrones y tonos oscuros (el turquesa y la terracota solo acentúan)
const DORADO = Color(0.98, 0.82, 0.3)
const DORADO_OSCURO = Color(0.66, 0.48, 0.15)
const CREMA = Color(0.96, 0.92, 0.82)
const MARRON_CLARO = Color(0.42, 0.26, 0.12)
const TURQUESA = Color(0.3, 0.8, 0.76)
const TERRACOTA = Color(0.78, 0.3, 0.18)
const ANCHO_PANEL_ANCHO = 1080  # ancho de la tarjeta de intro (instrucciones en dos columnas)
const ANCHO_PANEL = 840          # ancho de la tarjeta de intro / victoria / derrota
const ANCHO_TEXTO_PANEL = 760    # ancho disponible para el texto dentro de la tarjeta (840 - 2 x 40 de margen)
const ANCHO_TEXTO_RECUADRO = 722 # ancho del texto dentro del recuadro de instrucciones (760 - 2 x 16 - 2 x 2 de borde)

# --- Datos del juego ---
var heroes: Array = []             # [Rumiñahui, Waman, Puma, Kuntur]
var enemigos: Array = []           # soldados y arcabuceros
var hierbas_restantes: int = 3
var combate_activo: bool = false
var juego_terminado: bool = false
var fuente: Font = null

# --- Nodos (los creamos por código) ---
var capa_hierbas: Node2D
var capa_personajes: Node2D
var capa_ui: CanvasLayer
var etiqueta_estado: Label
var etiqueta_mensaje: Label
var panel_final: Control = null
var boton_musica: Button
var capa_efectos: Node2D                       # ondas, alas, arcos y chispas de combate
var hud: Dictionary = {}                       # barras de vida y energía de Rumiñahui
var hud_habilidades: Dictionary = {}           # un casillero por habilidad (Q, E, R)
var hud_enemigos: Dictionary = {}              # contador de enemigos y vida de cada uno
var hud_escuadron: Array = []                  # una fila por guerrero: número, nombre, orden y vida
var liberados: Array = []                      # guerreros que acaban de cumplir su orden de ataque (para un solo aviso)
var tween_sacudida: Tween = null
# --- Escena 1: El camino de la resistencia ---
var paso: int = 0                # 0 caminar · 1 defender · 2 seguir · 3 combate · 4 salir
const ALCANCE_COMANDO = 300.0     # distancia máxima (desde Rumiñahui) a la que un enemigo puede recibir la orden de ataque
const ESPERA_COMANDO = 1.5        # segundos entre un ESPACIO y el siguiente
var espera_comando: float = 0.0
var mensaje_inicio: String = "El escuadrón se pone en camino. (ESC: menú principal)"
var reloj_paso: float = 0.0
var reloj_senal: float = 0.0
var etiqueta_objetivo: Label
const META_INICIAL = Vector2(520, 535)
const OBJETIVOS = [
	"Camina hasta la señal dorada (W A S D, flechas o clic en el suelo)",
	"Pulsa G: ordena a tus guerreros que defiendan su posición",
	"Pulsa F: ordena a tus guerreros que te sigan",
	"¡Españoles! Acércate y pulsa ESPACIO: el escuadrón ataca · MAYÚS defiende · Q E R",
	"Camino despejado: avanza hacia el este, hacia los Llanganates →",
]

const COLORES_HABILIDAD = {
	"Q": Color(1.0, 0.9, 0.4),
	"E": Color(1.0, 0.8, 0.25),
	"R": Color(1.0, 0.55, 0.25),
}


func _exit_tree() -> void:
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	AudioManager.parar_todo()


func _ready() -> void:
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP   # el combate está diseñado a 1280x720
	if ResourceLoader.exists(RUTA_FUENTE):
		fuente = load(RUTA_FUENTE) as Font
	crear_fondo()
	crear_hierbas()
	crear_personajes()
	crear_audio()
	crear_interfaz()
	actualizar_estado()
	_comenzar.call_deferred()


# =====================================================================
#  1. CREACIÓN DE LA ESCENA
# =====================================================================

func crear_fondo() -> void:
	var fondo = ScriptFondo.new()
	fondo.name = "Fondo"
	add_child(fondo)


func crear_hierbas() -> void:
	capa_hierbas = Node2D.new()
	capa_hierbas.name = "Hierbas"
	add_child(capa_hierbas)
	var lugares = [Vector2(360, 590), Vector2(640, 485), Vector2(800, 585)]
	for lugar in lugares:
		var hierba = ScriptHierba.new()
		hierba.position = lugar
		hierba.recogida.connect(_on_hierba_recogida)
		capa_hierbas.add_child(hierba)


func crear_personajes() -> void:
	capa_personajes = Node2D.new()
	capa_personajes.name = "Personajes"
	capa_personajes.y_sort_enabled = true    # los de más abajo se dibujan delante
	add_child(capa_personajes)
	capa_efectos = ScriptEfectos.new()       # encima de los personajes
	capa_efectos.name = "Efectos"
	add_child(capa_efectos)

	# nombre, tipo, color, vida, daño mín, daño máx, ¿héroe?, posición, velocidad, alcance, enfriamiento
	heroes.append(nuevo_personaje("Rumiñahui", "rumi", Color(0.45, 0.15, 0.55), 160, 20, 28, true, Vector2(150, 520), 200.0, 66.0, 1.0))
	# Los guerreros ayudan, pero Rumiñahui es quien más daño hace: ellos pegan algo menos
	heroes.append(nuevo_personaje("Waman", "inca", Color(0.75, 0.18, 0.15), 85, 9, 14, true, Vector2(360, 480), 105.0, 58.0, 1.3))
	heroes.append(nuevo_personaje("Puma", "inca", Color(0.15, 0.45, 0.62), 85, 9, 14, true, Vector2(270, 570), 105.0, 58.0, 1.3))
	heroes.append(nuevo_personaje("Kuntur", "inca", Color(0.85, 0.5, 0.12), 85, 9, 14, true, Vector2(470, 545), 105.0, 58.0, 1.3))
	heroes[2].arma = "maza"                  # Puma pelea con una maza
	heroes[0].es_jugador = true              # Rumiñahui lo controlas tú
	for i in range(1, heroes.size()):          # los 3 guerreros reciben órdenes: tecla 1, 2 o 3
		heroes[i].numero_escuadron = i
		heroes[i].indice_formacion = i - 1
		heroes[i].punto_defensa = heroes[i].position
		heroes[i].orden_finalizada.connect(_on_orden_finalizada)
	heroes[0].habilidad_usada.connect(_on_habilidad_usada)
	heroes[0].habilidad_fallida.connect(_on_habilidad_fallida)
	heroes[0].sanado.connect(_on_sanado)

	crear_enemigos()

	# Cada equipo conoce a sus aliados y a sus rivales, y escucha sus avisos
	for h in heroes:
		h.aliados = heroes
		h.rivales = enemigos
		h.golpeo.connect(_on_golpeo)
		h.murio.connect(_on_murio)
	for e in enemigos:
		e.aliados = enemigos
		e.rivales = heroes
		e.golpeo.connect(_on_golpeo)
		e.murio.connect(_on_murio)


func crear_enemigos() -> void:
	# Escena 1: solo dos soldados. Esperan fuera del mapa hasta que termine el aprendizaje.
	for i in range(2):
		var soldado = nuevo_personaje("Soldado", "soldado", Color(0.55, 0.12, 0.12), 200, 7, 11, false, Vector2(2000, 510 + i * 65), 75.0, 58.0, 1.8)
		soldado.perfil = "recluta"
		soldado.visible = false
		enemigos.append(soldado)


func nuevo_personaje(nombre: String, tipo: String, color: Color, vida: int, dmin: int, dmax: int, heroe: bool, pos: Vector2, vel: float, alc: float, enf: float) -> Node2D:
	var p = ScriptPersonaje.new()
	p.configurar(nombre, tipo, color, vida, dmin, dmax, heroe, vel, alc, enf)
	p.efectos = capa_efectos
	p.position = pos
	capa_personajes.add_child(p)
	return p


func crear_audio() -> void:
	# Todo el audio vive en el autoload AudioManager (scripts/audio_manager.gd), que NO se
	# reinicia al recargar la escena. Aquí solo nos aseguramos de que suene el tema de
	# exploración; si ya está sonando, no se reinicia.
	AudioManager.iniciar_juego()


func alternar_musica() -> void:
	var activa = AudioManager.alternar_musica()
	boton_musica.text = "♫ Música: ON" if activa else "♫ Música: OFF"


func crear_control_volumen(texto: String, y: float, valor: float, al_cambiar: Callable) -> void:
	var etiqueta = crear_etiqueta(texto, Vector2(1068, y), Vector2(64, 20), 13, CREMA, HORIZONTAL_ALIGNMENT_LEFT)
	etiqueta.add_theme_constant_override("outline_size", 3)
	var deslizador = HSlider.new()
	deslizador.min_value = 0.0
	deslizador.max_value = 1.0
	deslizador.step = 0.05
	deslizador.value = valor
	deslizador.position = Vector2(1134, y + 2)
	deslizador.size = Vector2(112, 16)
	deslizador.focus_mode = Control.FOCUS_NONE
	deslizador.modulate = Color(1.0, 0.9, 0.55)
	deslizador.value_changed.connect(al_cambiar)
	capa_ui.add_child(deslizador)


func crear_interfaz() -> void:
	capa_ui = CanvasLayer.new()
	add_child(capa_ui)

	# --- Banda del título (marrón oscuro con filo dorado y greca andina) ---
	var banda = ColorRect.new()
	banda.color = Color(0.075, 0.05, 0.035, 0.84)
	banda.size = Vector2(ANCHO, 118)
	banda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(banda)
	var linea_titulo = ColorRect.new()
	linea_titulo.color = DORADO
	linea_titulo.position = Vector2(0, 118)
	linea_titulo.size = Vector2(ANCHO, 3)
	linea_titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(linea_titulo)
	var greca_alta = ScriptUiAndina.new()
	greca_alta.position = Vector2(0, 121)
	greca_alta.size = Vector2(ANCHO, 9)
	capa_ui.add_child(greca_alta)
	crear_etiqueta("LLANGANATES", Vector2(0, 4), Vector2(ANCHO, 74), 62, DORADO)
	crear_etiqueta("El Secreto de Rumiñahui", Vector2(0, 78), Vector2(ANCHO, 36), 26, CREMA)
	boton_musica = crear_boton("♫ Música: ON", Vector2(1070, 8), Vector2(175, 38), MARRON_CLARO)
	boton_musica.add_theme_font_size_override("font_size", 15)
	boton_musica.focus_mode = Control.FOCUS_NONE      # para que ESPACIO no pulse el botón
	boton_musica.pressed.connect(alternar_musica)
	if AudioManager.musica_silenciada:
		boton_musica.text = "♫ Música: OFF"
	# Volúmenes separados (se guardan en user://ajustes_audio.cfg)
	crear_control_volumen("Música", 52, AudioManager.vol_musica, AudioManager.set_volumen_musica)
	crear_control_volumen("Efectos", 72, AudioManager.vol_efectos, AudioManager.set_volumen_efectos)
	crear_control_volumen("Ambiente", 92, AudioManager.vol_ambiente, AudioManager.set_volumen_ambiente)

	# --- Panel inferior ---
	var panel = ColorRect.new()
	panel.color = Color(0.075, 0.05, 0.035, 0.93)
	panel.position = Vector2(0, 620)
	panel.size = Vector2(ANCHO, 100)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(panel)
	var linea_panel = ColorRect.new()
	linea_panel.color = DORADO
	linea_panel.position = Vector2(0, 620)
	linea_panel.size = Vector2(ANCHO, 3)
	linea_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(linea_panel)
	var greca_baja = ScriptUiAndina.new()
	greca_baja.position = Vector2(0, 611)
	greca_baja.size = Vector2(ANCHO, 9)
	capa_ui.add_child(greca_baja)

	etiqueta_estado = crear_etiqueta("", Vector2(30, 626), Vector2(600, 28), 21, DORADO, HORIZONTAL_ALIGNMENT_LEFT)
	etiqueta_mensaje = crear_etiqueta("", Vector2(30, 654), Vector2(600, 62), 16, CREMA, HORIZONTAL_ALIGNMENT_LEFT)

	# Separador y HUD de Rumiñahui (vida, energía y habilidades)
	var separador = ColorRect.new()
	separador.color = Color(DORADO.r, DORADO.g, DORADO.b, 0.4)
	separador.position = Vector2(638, 632)
	separador.size = Vector2(2, 80)
	separador.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(separador)
	crear_hud_ruminahui()
	crear_hud_escuadron()
	crear_hud_enemigos()
	crear_hud_escena()


# =====================================================================
#  HUD DEL ESCUADRÓN: número, orden actual y vida de cada guerrero
# =====================================================================

func crear_hud_escuadron() -> void:
	# Tarjeta de cada guerrero: [marca de selección] número · nombre · orden · vida (número y barra)
	var x0 = 16.0
	for i in range(1, heroes.size()):
		var y = 5.0 + (i - 1) * 27.0
		var fondo = ColorRect.new()
		fondo.position = Vector2(x0, y)
		fondo.size = Vector2(382, 25)
		fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		capa_ui.add_child(fondo)
		var marca = ColorRect.new()                 # tira turquesa a la izquierda: guerrero seleccionado
		marca.color = TURQUESA
		marca.position = Vector2(x0, y)
		marca.size = Vector2(4, 25)
		marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
		capa_ui.add_child(marca)
		var tecla = crear_etiqueta(str(i), Vector2(x0 + 6, y), Vector2(20, 25), 17, DORADO, HORIZONTAL_ALIGNMENT_CENTER)
		var nombre = crear_etiqueta(heroes[i].nombre, Vector2(x0 + 28, y), Vector2(60, 25), 15, CREMA, HORIZONTAL_ALIGNMENT_LEFT)
		var estado = crear_etiqueta("", Vector2(x0 + 90, y), Vector2(168, 25), 14, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT)
		var cifra = crear_etiqueta("", Vector2(x0 + 258, y), Vector2(46, 25), 12, CREMA, HORIZONTAL_ALIGNMENT_CENTER)
		for etiqueta in [tecla, nombre, estado, cifra]:
			etiqueta.autowrap_mode = TextServer.AUTOWRAP_OFF
			etiqueta.clip_text = true
		var marco = ColorRect.new()
		marco.color = Color(0, 0, 0, 0.85)
		marco.position = Vector2(x0 + 306, y + 7)
		marco.size = Vector2(72, 11)
		marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
		capa_ui.add_child(marco)
		var vida = ColorRect.new()
		vida.color = Color(0.3, 0.8, 0.3)
		vida.position = Vector2(x0 + 307, y + 8)
		vida.size = Vector2(70, 9)
		vida.mouse_filter = Control.MOUSE_FILTER_IGNORE
		capa_ui.add_child(vida)
		hud_escuadron.append({"fondo": fondo, "marca": marca, "tecla": tecla, "estado": estado, "cifra": cifra, "marco": marco, "vida": vida})
	var ayuda = crear_etiqueta("1-3 elegir · F seguir · G defender · H reagrupar · ESPACIO: atacar", Vector2(x0, 87), Vector2(430, 22), 12, CREMA, HORIZONTAL_ALIGNMENT_LEFT)
	ayuda.autowrap_mode = TextServer.AUTOWRAP_OFF


func actualizar_hud_escuadron() -> void:
	for i in range(hud_escuadron.size()):
		var g = heroes[i + 1]
		var fila: Dictionary = hud_escuadron[i]
		var datos: Dictionary = ScriptPersonaje.DATOS_ORDEN[g.orden]
		var texto: String = datos["texto"]
		if g.orden == ScriptPersonaje.ORDEN_ATACAR and g.objetivo_valido():
			texto += ": " + g.objetivo_orden.nombre
		if not g.vivo:
			texto = "Caído"
		var elegido: bool = g.vivo and g.seleccionado
		fila["estado"].text = texto
		fila["estado"].add_theme_color_override("font_color", datos["color"] if g.vivo else Color(0.6, 0.55, 0.5))
		fila["fondo"].color = Color(0.42, 0.27, 0.1, 0.85) if elegido else Color(0.1, 0.065, 0.04, 0.72)
		fila["marca"].visible = elegido
		fila["tecla"].add_theme_color_override("font_color", TURQUESA if elegido else DORADO)
		fila["cifra"].text = ("%d/%d" % [g.vida, g.vida_max]) if g.vivo else "-"
		fila["vida"].size = Vector2(70.0 * clampf(float(g.vida) / float(g.vida_max), 0.0, 1.0), 9.0)
		fila["vida"].color = Color(0.3, 0.8, 0.3) if g.vida > g.vida_max * 0.35 else Color(0.95, 0.75, 0.15)
		# Marco naranja mientras el Grito de Guerra lo fortalece
		fila["marco"].color = Color(1.0, 0.55, 0.2, 0.95) if (g.vivo and g.fortaleza_restante > 0.0) else Color(0, 0, 0, 0.85)


# =====================================================================
#  HUD DE RUMIÑAHUI: vida, energía y habilidades Q, E, R
# =====================================================================

func crear_hud_ruminahui() -> void:
	var x0 = 656.0
	var ancho = 340.0
	crear_etiqueta("RUMIÑAHUI", Vector2(x0, 622), Vector2(ancho, 24), 17, DORADO, HORIZONTAL_ALIGNMENT_LEFT)
	hud["vida"] = crear_barra_hud(Vector2(x0, 648), Vector2(ancho, 18), Color(0.25, 0.08, 0.08), Color(0.3, 0.8, 0.3))
	hud["energia"] = crear_barra_hud(Vector2(x0, 672), Vector2(ancho, 14), Color(0.05, 0.14, 0.15), TURQUESA)
	var ayuda = crear_etiqueta("WASD o clic: mover · ESPACIO: atacar · MAYÚS: defender · Q E R: habilidades", Vector2(x0, 692), Vector2(ancho + 12.0, 22), 12, CREMA, HORIZONTAL_ALIGNMENT_LEFT)
	ayuda.autowrap_mode = TextServer.AUTOWRAP_OFF

	var ids = ["Q", "E", "R"]
	for i in range(3):
		var id: String = ids[i]
		var datos: Dictionary = ScriptPersonaje.HABILIDADES[id]
		var panel = Panel.new()
		panel.position = Vector2(1012 + i * 80, 626)
		panel.size = Vector2(72, 66)
		panel.pivot_offset = Vector2(36, 33)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var estilo = StyleBoxFlat.new()
		estilo.bg_color = Color(0.16, 0.1, 0.06)
		estilo.set_border_width_all(3)
		estilo.set_corner_radius_all(8)
		estilo.border_color = DORADO
		panel.add_theme_stylebox_override("panel", estilo)
		capa_ui.add_child(panel)

		# Cortina oscura que baja mientras la habilidad se recarga
		var cortina = ColorRect.new()
		cortina.color = Color(0, 0, 0, 0.62)
		cortina.position = Vector2(3, 3)
		cortina.size = Vector2(66, 0)
		cortina.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(cortina)

		var tecla = crear_etiqueta(id, Vector2(0, 2), Vector2(72, 34), 28, COLORES_HABILIDAD[id], HORIZONTAL_ALIGNMENT_CENTER, panel)
		var segundos = crear_etiqueta("", Vector2(0, 2), Vector2(72, 34), 22, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, panel)
		crear_etiqueta(datos["corto"], Vector2(0, 36), Vector2(72, 18), 12, CREMA, HORIZONTAL_ALIGNMENT_CENTER, panel)
		crear_etiqueta(str(datos["costo"]), Vector2(44, 3), Vector2(24, 16), 12, Color(0.55, 0.9, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, panel)

		# Barrita inferior: tiempo que le queda al efecto mientras está activo
		var duracion = ColorRect.new()
		duracion.color = Color(0.4, 1.0, 0.5)
		duracion.position = Vector2(4, 57)
		duracion.size = Vector2(0, 4)
		duracion.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(duracion)

		# Estado en palabras bajo el casillero: Lista · Recarga · Activa · Sin energía
		var estado = crear_etiqueta("Lista", Vector2(1008 + i * 80, 694), Vector2(80, 20), 12, DORADO, HORIZONTAL_ALIGNMENT_CENTER)
		estado.autowrap_mode = TextServer.AUTOWRAP_OFF
		estado.clip_text = true

		hud_habilidades[id] = {"panel": panel, "estilo": estilo, "cortina": cortina, "tecla": tecla, "segundos": segundos, "duracion": duracion, "estado": estado, "listo": true}


func crear_barra_hud(pos: Vector2, tam: Vector2, color_fondo: Color, color_relleno: Color) -> Dictionary:
	var marco = ColorRect.new()
	marco.color = Color(0, 0, 0, 0.85)
	marco.position = pos - Vector2(2, 2)
	marco.size = tam + Vector2(4, 4)
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(marco)
	var fondo = ColorRect.new()
	fondo.color = color_fondo
	fondo.position = pos
	fondo.size = tam
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(fondo)
	var relleno = ColorRect.new()
	relleno.color = color_relleno
	relleno.position = pos
	relleno.size = tam
	relleno.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(relleno)
	var texto = crear_etiqueta("", pos, tam, 13, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER)
	return {"relleno": relleno, "texto": texto, "ancho": tam.x}


# =====================================================================
#  HUD DE ENEMIGOS: cuántos quedan y la vida de cada uno
# =====================================================================

func crear_hud_enemigos() -> void:
	var x0 = 906.0
	var panel = Panel.new()
	panel.position = Vector2(x0, 8)
	panel.size = Vector2(150, 104)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var estilo = StyleBoxFlat.new()
	estilo.bg_color = Color(0.12, 0.075, 0.045, 0.9)
	estilo.border_color = DORADO_OSCURO
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", estilo)
	capa_ui.add_child(panel)
	crear_etiqueta("ENEMIGOS", Vector2(x0, 10), Vector2(150, 20), 14, DORADO, HORIZONTAL_ALIGNMENT_CENTER)
	var cuenta = crear_etiqueta("", Vector2(x0, 30), Vector2(150, 42), 34, CREMA, HORIZONTAL_ALIGNMENT_CENTER)
	cuenta.autowrap_mode = TextServer.AUTOWRAP_OFF

	# Una columnita por enemigo: se vacía con su vida y se apaga al caer
	var n = enemigos.size()
	var ancho_pip = 26.0
	var separacion = 8.0
	var total = n * ancho_pip + (n - 1) * separacion
	var inicio = x0 + (150.0 - total) / 2.0
	var pips = []
	for i in range(n):
		var px = inicio + i * (ancho_pip + separacion)
		var marco = ColorRect.new()
		marco.color = Color(0, 0, 0, 0.85)
		marco.position = Vector2(px, 76)
		marco.size = Vector2(ancho_pip, 30)
		marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
		capa_ui.add_child(marco)
		var relleno = ColorRect.new()
		relleno.color = TERRACOTA
		relleno.position = Vector2(px + 2, 78)
		relleno.size = Vector2(ancho_pip - 4, 26)
		relleno.mouse_filter = Control.MOUSE_FILTER_IGNORE
		capa_ui.add_child(relleno)
		pips.append({"relleno": relleno, "x": px + 2.0, "y0": 78.0, "alto": 26.0})
	hud_enemigos = {"cuenta": cuenta, "pips": pips}


func actualizar_hud_enemigos() -> void:
	var ancho_pip_hud: float = 22.0
	var vivos = enemigos_vivos().size()
	hud_enemigos["cuenta"].text = "%d / %d" % [vivos, enemigos.size()]
	hud_enemigos["cuenta"].add_theme_color_override("font_color", CREMA if vivos > 0 else DORADO)
	var pips: Array = hud_enemigos["pips"]
	for i in range(pips.size()):
		var e = enemigos[i]
		var pip: Dictionary = pips[i]
		var fraccion = clampf(float(e.vida) / float(e.vida_max), 0.0, 1.0) if e.vivo else 0.0
		var alto: float = pip["alto"]
		var y0: float = pip["y0"]
		var x_pip: float = pip["x"]
		pip["relleno"].position = Vector2(x_pip, y0 + alto * (1.0 - fraccion))
		pip["relleno"].size = Vector2(ancho_pip_hud, alto * fraccion)


func _process(_delta: float) -> void:
	# Mantiene al día las barras y los indicadores de habilidades
	if heroes.is_empty() or hud.is_empty() or hud_enemigos.is_empty():
		return
	actualizar_hud_escuadron()
	actualizar_hud_enemigos()
	if combate_activo:
		espera_comando = maxf(0.0, espera_comando - _delta)
		actualizar_escena(_delta)
	var rumi = heroes[0]
	var barra_vida = hud["vida"]
	barra_vida["relleno"].size = Vector2(barra_vida["ancho"] * clampf(float(rumi.vida) / float(rumi.vida_max), 0.0, 1.0), 18.0)
	barra_vida["relleno"].color = Color(0.3, 0.8, 0.3) if rumi.vida > rumi.vida_max * 0.35 else Color(0.95, 0.75, 0.15)
	barra_vida["texto"].text = "Vida %d / %d" % [rumi.vida, rumi.vida_max]
	var barra_energia = hud["energia"]
	barra_energia["relleno"].size = Vector2(barra_energia["ancho"] * clampf(rumi.energia / rumi.energia_max, 0.0, 1.0), 14.0)
	barra_energia["texto"].text = "Energía %d / %d" % [int(rumi.energia), int(rumi.energia_max)]

	for id in hud_habilidades:
		var casillero: Dictionary = hud_habilidades[id]
		var datos: Dictionary = ScriptPersonaje.HABILIDADES[id]
		var recarga: float = rumi.recargas[id]
		var lista = recarga <= 0.0
		var sin_energia = rumi.energia < datos["costo"]

		# Cortina de recarga y segundos restantes
		casillero["cortina"].size = Vector2(66.0, 60.0 * clampf(recarga / datos["recarga"], 0.0, 1.0))
		casillero["segundos"].text = "%.1f" % recarga if recarga > 0.0 else ""
		casillero["tecla"].modulate = Color(1, 1, 1, 0.25 if recarga > 0.0 else 1.0)

		# Efecto activo (E y R): barrita con el tiempo que queda
		var activo = 0.0
		if id == "E":
			activo = rumi.espiritu_restante
		elif id == "R":
			activo = rumi.fortaleza_restante
		var duracion_total = float(datos.get("duracion", 1.0))
		casillero["duracion"].size = Vector2(64.0 * clampf(activo / duracion_total, 0.0, 1.0), 4.0)

		# Borde y texto de estado: dorado = lista · verde = activa · gris = en recarga · rojo = falta energía
		var borde = DORADO
		var texto_estado = "Lista"
		if activo > 0.0:
			borde = Color(0.4, 1.0, 0.5)
			texto_estado = "Activa %d s" % int(ceil(activo))
		elif not lista:
			borde = Color(0.5, 0.45, 0.4)
			texto_estado = "Recarga"
		elif sin_energia:
			borde = Color(0.85, 0.3, 0.3)
			texto_estado = "Sin energía"
		casillero["estilo"].border_color = borde
		casillero["estado"].text = texto_estado
		casillero["estado"].add_theme_color_override("font_color", borde)

		# Pequeño "pulso" cuando la habilidad vuelve a estar disponible
		if lista and not casillero["listo"]:
			var tween = create_tween()
			tween.tween_property(casillero["panel"], "scale", Vector2(1.2, 1.2), 0.12)
			tween.tween_property(casillero["panel"], "scale", Vector2(1.0, 1.0), 0.18)
		casillero["listo"] = lista


func crear_etiqueta(texto: String, pos: Vector2, tam: Vector2, tamano_fuente: int, color: Color, alineacion: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, padre: Node = null) -> Label:
	var etiqueta = Label.new()
	# IMPORTANTE: primero el ajuste de línea, después el texto y el tamaño.
	# Así la etiqueta respeta el ancho que le damos y el texto queda bien centrado.
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiqueta.text = texto
	etiqueta.position = pos
	etiqueta.size = tam
	etiqueta.horizontal_alignment = alineacion
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if fuente != null:
		etiqueta.add_theme_font_override("font", fuente)
	etiqueta.add_theme_font_size_override("font_size", tamano_fuente)
	etiqueta.add_theme_color_override("font_color", color)
	etiqueta.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	etiqueta.add_theme_constant_override("outline_size", maxi(3, int(tamano_fuente / 6.0)))
	if padre == null:
		padre = capa_ui
	padre.add_child(etiqueta)
	return etiqueta


func crear_boton(texto: String, pos: Vector2, tam: Vector2, color: Color, padre: Node = null) -> Button:
	var boton = Button.new()
	boton.text = texto
	boton.position = pos
	boton.size = tam
	boton.focus_mode = Control.FOCUS_NONE
	if fuente != null:
		boton.add_theme_font_override("font", fuente)
	boton.add_theme_font_size_override("font_size", 24)
	boton.add_theme_color_override("font_color", Color(1, 1, 1))
	boton.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	boton.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	boton.add_theme_stylebox_override("normal", crear_estilo(color))
	boton.add_theme_stylebox_override("hover", crear_estilo(color.lightened(0.25)))
	boton.add_theme_stylebox_override("pressed", crear_estilo(color.darkened(0.25)))
	boton.pressed.connect(func(): AudioManager.reproducir_sfx("ui_click", -2.0, 0.02))
	boton.mouse_entered.connect(func(): AudioManager.reproducir_sfx("ui_hover", -4.0, 0.03))
	if padre == null:
		padre = capa_ui
	padre.add_child(boton)
	return boton


func crear_estilo(color: Color) -> StyleBoxFlat:
	var estilo = StyleBoxFlat.new()
	estilo.bg_color = color
	estilo.set_corner_radius_all(10)
	estilo.set_border_width_all(3)
	estilo.border_color = Color(0.95, 0.8, 0.35)
	return estilo


# =====================================================================
#  2. PANTALLAS: INTRODUCCIÓN, VICTORIA Y DERROTA
# =====================================================================

func mostrar_panel(titulo: String, texto: String, texto_boton: String, color_titulo: Color, accion: Callable, sonido: String = "transicion_escena", encabezado: String = "", detalle: String = "", aviso: String = "", columnas: Array = []) -> void:
	# Panel de pantalla completa (intro / victoria / derrota) construido con CONTENEDORES:
	#   panel_final (Control, pantalla completa)
	#   ├─ velo (ColorRect, oscurece y bloquea clics)
	#   └─ centro (CenterContainer)  -> centra la tarjeta en pantalla
	#      └─ tarjeta (PanelContainer, fondo oscuro + borde dorado)  -> su altura se ajusta al contenido
	#         └─ caja (VBoxContainer): título, línea, historia, [encabezado + instrucciones], aviso, botón
	# "encabezado", "detalle", "aviso" y "columnas" son opcionales: solo la intro los usa (la historia va en "texto").
	#   detalle  = un solo bloque de texto
	#   columnas = lista de columnas; cada columna es una lista de bloques [subtítulo, texto]
	# Si la tarjeta resultara más alta que la pantalla, ajustar_tarjeta() la reduce para que se vea TODO.
	AudioManager.reproducir_sfx(sonido, -3.0, 0.0)
	if panel_final != null:
		panel_final.queue_free()
	panel_final = Control.new()
	capa_ui.add_child(panel_final)
	panel_final.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var con_columnas: bool = not columnas.is_empty()
	var ancho_tarjeta: int = ANCHO_PANEL_ANCHO if con_columnas else ANCHO_PANEL
	var ancho_texto: int = ancho_tarjeta - 80                 # 40 px de margen a cada lado
	var ancho_recuadro: int = ancho_texto - 36                # 2 x 16 de margen + 2 x 2 de borde

	# Velo oscuro que cubre todo (también bloquea los clics de abajo)
	var velo = ColorRect.new()
	velo.color = Color(0.03, 0.02, 0.01, 0.74)
	panel_final.add_child(velo)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Centrado automático (horizontal y vertical)
	var centro = CenterContainer.new()
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_final.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Tarjeta oscura con borde dorado: crece o se encoge según su contenido
	var tarjeta = PanelContainer.new()
	var estilo_tarjeta = StyleBoxFlat.new()
	estilo_tarjeta.bg_color = Color(0.1, 0.07, 0.05)
	estilo_tarjeta.border_color = DORADO
	estilo_tarjeta.set_border_width_all(4)
	estilo_tarjeta.set_corner_radius_all(6)
	estilo_tarjeta.content_margin_left = 40
	estilo_tarjeta.content_margin_right = 40
	estilo_tarjeta.content_margin_top = 20 if con_columnas else 24
	estilo_tarjeta.content_margin_bottom = 22 if con_columnas else 28
	tarjeta.add_theme_stylebox_override("panel", estilo_tarjeta)
	tarjeta.custom_minimum_size = Vector2(ancho_tarjeta, 0)
	centro.add_child(tarjeta)

	var caja = VBoxContainer.new()
	caja.add_theme_constant_override("separation", 10 if con_columnas else 14)
	tarjeta.add_child(caja)

	# Título + línea dorada
	crear_etiqueta_panel(titulo, 42 if con_columnas else 46, color_titulo, HORIZONTAL_ALIGNMENT_CENTER, caja, ancho_texto)
	var linea = ColorRect.new()
	linea.color = Color(DORADO.r, DORADO.g, DORADO.b, 0.6)
	linea.custom_minimum_size = Vector2(0, 2)
	linea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.add_child(linea)

	# Historia / texto principal
	crear_etiqueta_panel(texto, 18 if con_columnas else 19, CREMA, HORIZONTAL_ALIGNMENT_CENTER, caja, ancho_texto)

	# Instrucciones (solo la intro): recuadro propio con borde dorado tenue
	if detalle != "" or con_columnas:
		var recuadro = PanelContainer.new()
		var estilo_recuadro = StyleBoxFlat.new()
		estilo_recuadro.bg_color = Color(0.06, 0.04, 0.03)
		estilo_recuadro.border_color = Color(DORADO.r, DORADO.g, DORADO.b, 0.55)
		estilo_recuadro.set_border_width_all(2)
		estilo_recuadro.set_corner_radius_all(6)
		estilo_recuadro.set_content_margin_all(16)
		recuadro.add_theme_stylebox_override("panel", estilo_recuadro)
		caja.add_child(recuadro)
		var caja_detalle = VBoxContainer.new()
		caja_detalle.add_theme_constant_override("separation", 8)
		recuadro.add_child(caja_detalle)
		if encabezado != "":
			crear_etiqueta_panel(encabezado, 22, DORADO, HORIZONTAL_ALIGNMENT_CENTER, caja_detalle, ancho_recuadro)
		if con_columnas:
			var separacion_columnas: int = 24
			var ancho_columna: int = int((ancho_recuadro - separacion_columnas * (columnas.size() - 1)) / columnas.size())
			var fila = HBoxContainer.new()
			fila.add_theme_constant_override("separation", separacion_columnas)
			caja_detalle.add_child(fila)
			for columna in columnas:
				var caja_columna = VBoxContainer.new()
				caja_columna.add_theme_constant_override("separation", 3)
				fila.add_child(caja_columna)
				for bloque in columna:
					crear_etiqueta_panel(bloque[0], 17, DORADO, HORIZONTAL_ALIGNMENT_LEFT, caja_columna, ancho_columna)
					crear_etiqueta_panel(bloque[1], 15, CREMA, HORIZONTAL_ALIGNMENT_LEFT, caja_columna, ancho_columna)
		else:
			crear_etiqueta_panel(detalle, 16, CREMA, HORIZONTAL_ALIGNMENT_LEFT, caja_detalle, ANCHO_TEXTO_RECUADRO)

	if aviso != "":
		crear_etiqueta_panel(aviso, 19, Color(0.95, 0.5, 0.35), HORIZONTAL_ALIGNMENT_CENTER, caja, ancho_texto)

	# Botón siempre debajo de todo el contenido, centrado
	var boton = crear_boton(texto_boton, Vector2.ZERO, Vector2(300, 56), Color(0.65, 0.4, 0.1), caja)
	boton.custom_minimum_size = Vector2(300, 56)
	boton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	boton.pressed.connect(accion)

	ajustar_tarjeta(tarjeta)


func ajustar_tarjeta(tarjeta: Control) -> void:
	# Espera a que los contenedores calculen el tamaño real. Si la tarjeta es más alta que la
	# pantalla, la reduce (centrada) para que no se corte ninguna línea ni el botón.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(tarjeta):
		return
	var alto_maximo: float = float(ALTO) - 16.0
	var alto_real: float = tarjeta.size.y
	if alto_real > alto_maximo:
		var factor: float = alto_maximo / alto_real
		tarjeta.pivot_offset = tarjeta.size / 2.0
		tarjeta.scale = Vector2(factor, factor)


func crear_etiqueta_panel(texto: String, tamano_fuente: int, color: Color, alineacion: HorizontalAlignment, padre: Node, ancho: int = ANCHO_TEXTO_PANEL) -> Label:
	# Etiqueta para usar DENTRO de un contenedor: el contenedor decide posición y tamaño.
	# El ancho mínimo permite que el ajuste de línea calcule bien cuántas líneas necesita
	# el texto, y así la altura se adapta sin cortar nada.
	var etiqueta = crear_etiqueta(texto, Vector2.ZERO, Vector2(ancho, 0), tamano_fuente, color, alineacion, padre)
	etiqueta.custom_minimum_size = Vector2(ancho, 0)
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return etiqueta


func mostrar_intro() -> void:
	actualizar_estado()
	mostrar_mensaje("Prepárate para la batalla...")
	var historia = "Año 1533. Atahualpa ha muerto y los españoles buscan el tesoro de su rescate. Rumiñahui y su escuadrón deben abrirse paso hacia los Llanganates para ocultarlo."

	# Los números de las habilidades salen de personaje.gd (así nunca quedan desactualizados)
	var hab: Dictionary = ScriptPersonaje.HABILIDADES
	var descripciones = {
		"Q": "onda que daña, empuja y aturde a los enemigos cercanos",
		"E": "más velocidad y daño durante %d s" % int(hab["E"]["duracion"]),
		"R": "fortalece y cura a todo el escuadrón durante %d s" % int(hab["R"]["duracion"]),
	}
	var texto_habilidades = ""
	for id in ["Q", "E", "R"]:
		var d: Dictionary = hab[id]
		texto_habilidades += "%s  %s (%d · %d s): %s\n" % [id, d["nombre"], int(d["costo"]), int(d["recarga"]), descripciones[id]]
	texto_habilidades += "La energía se recupera sola y al golpear."

	var texto_rumi = "Mover: W A S D, flechas o clic en el suelo\n"
	texto_rumi += "Atacar: acércate a un enemigo (el 3.er golpe seguido es más fuerte)\n"
	texto_rumi += "Defender: mantén MAYÚS (recibes un 60 % menos de daño)\n"
	texto_rumi += "Curar: toca las hierbas verdes del suelo"

	var texto_escuadron = "1 2 3: elegir guerrero (0 = todos, Mayús suma)\n"
	texto_escuadron += "F: seguir · G: defender posición · H: reagrupar a todos\n"
	texto_escuadron += "ESPACIO: tú y los 3 guerreros atacan al enemigo más cercano\n"
	texto_escuadron += "Z X C: poderes de tus guerreros (aún bloqueados)"

	var texto_pantalla = "Arriba a la izquierda: orden y vida de cada guerrero\n"
	texto_pantalla += "Arriba, junto al título: enemigos que quedan y su vida\n"
	texto_pantalla += "Abajo en el centro: tu vida y tu energía\n"
	texto_pantalla += "Abajo a la derecha: habilidades Q E R y su recarga\n"
	texto_pantalla += "Aro rojo sobre un enemigo: va a golpear, ¡esquiva o cúbrete!"

	var columnas = [
		[["RUMIÑAHUI", texto_rumi], ["HABILIDADES  (energía · recarga)", texto_habilidades]],
		[["ESCUADRÓN  (no ataca solo)", texto_escuadron], ["LA PANTALLA", texto_pantalla]],
	]
	mostrar_panel("La misión de Rumiñahui", historia, "¡Comenzar!", DORADO, _comenzar, "misterio_revelacion", "CÓMO JUGAR", "", "¡Si Rumiñahui cae, la misión fracasa!", columnas)


func _comenzar() -> void:
	if panel_final != null:
		panel_final.queue_free()
		panel_final = null
	combate_activo = true
	Campana.empezar_escena()
	AudioManager.reproducir_sfx("transicion_inicio", -2.0, 0.0)
	for p in heroes:
		p.en_combate = true
	mostrar_titulo_escena()
	cambiar_paso(0)
	mostrar_mensaje(mensaje_inicio)


func _volver_al_inicio() -> void:
	get_tree().change_scene_to_file("res://main_menu.tscn")


func _reiniciar() -> void:
	AudioManager.reproducir_sfx("transicion_escena", -3.0, 0.0)
	AudioManager.reproducir_musica("exploracion", 2.0)   # el AudioManager sobrevive a la recarga
	get_tree().reload_current_scene()


# =====================================================================
#  3. ENTRADA DEL JUGADOR (clic para caminar)
# =====================================================================

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_volver_al_inicio()
		return
	if not combate_activo:
		return
	# Teclas del escuadrón: 1 2 3 (elegir), 0 (todos), F (seguir), G (defender), H (reagrupar)
	var tecla = event as InputEventKey
	if tecla != null:
		if tecla.pressed and not tecla.echo and tecla.keycode == KEY_SPACE:
			ataque_coordinado()
			get_viewport().set_input_as_handled()
		elif tecla.pressed and not tecla.echo and not tecla.ctrl_pressed and not tecla.alt_pressed and not tecla.meta_pressed:
			if tecla_de_escuadron(tecla):
				get_viewport().set_input_as_handled()
		return
	# Clic: SOLO mueve a Rumiñahui (el clic ya no ataca ni da órdenes de ataque)
	var clic = event as InputEventMouseButton
	if clic != null and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT:
		if clic.position.y >= 620.0 or clic.position.y <= 130.0:
			return          # clic sobre la interfaz (panel inferior o banda del título): no es una orden
		if Rect2(12, 134, 642, 40).has_point(clic.position):
			return
		var punto = get_global_mouse_position()
		heroes[0].ir_a(punto)


func tecla_de_escuadron(tecla: InputEventKey) -> bool:
	# Devuelve true si la tecla era una orden del escuadrón
	if tecla.keycode == KEY_F:
		ordenar(ScriptPersonaje.ORDEN_SEGUIR)
		return true
	if tecla.keycode == KEY_G:
		ordenar(ScriptPersonaje.ORDEN_DEFENDER)
		return true
	if tecla.keycode == KEY_H:
		ordenar(ScriptPersonaje.ORDEN_REAGRUPAR)
		return true
	if tecla.keycode in [KEY_Z, KEY_X, KEY_C]:
		mostrar_mensaje("Ese poder se desbloqueará en las próximas escenas.")
		AudioManager.reproducir_sfx("bloqueo", -10.0, 0.05)
		return true
	var numero = numero_de_tecla(tecla)
	if numero >= 0 and numero < heroes.size():
		seleccionar(numero, tecla.shift_pressed)    # Mayús + número: suma o quita a la selección
		return true
	return false


func numero_de_tecla(tecla: InputEventKey) -> int:
	# Número 0-9 de una tecla (fila superior o teclado numérico); -1 si no es un número
	for codigo in [tecla.keycode, tecla.physical_keycode]:
		if codigo >= KEY_0 and codigo <= KEY_9:
			return codigo - KEY_0
		if codigo >= KEY_KP_0 and codigo <= KEY_KP_9:
			return codigo - KEY_KP_0
	return -1


# =====================================================================
#  3b. CONTROL MANUAL DEL ESCUADRÓN
#  Aquí solo se decide A QUIÉN se le da cada orden y se avisa al jugador;
#  obedecerla (moverse, atacar, defender) lo hace personaje.gd.
# =====================================================================

func escuadron_vivo() -> Array:
	var lista = []
	for i in range(1, heroes.size()):
		if heroes[i].vivo:
			lista.append(heroes[i])
	return lista


func seleccionados() -> Array:
	var lista = []
	for g in escuadron_vivo():
		if g.seleccionado:
			lista.append(g)
	return lista


func seleccionar_todos() -> void:
	for i in range(1, heroes.size()):
		heroes[i].seleccionado = true


func normalizar_seleccion() -> void:
	# Si ya no queda ningún guerrero vivo seleccionado, se seleccionan todos los que viven
	if seleccionados().is_empty():
		seleccionar_todos()


func seleccionar(numero: int, sumar: bool) -> void:
	if numero == 0:
		seleccionar_todos()
		AudioManager.reproducir_sfx("ui_click", -4.0, 0.02)
		mostrar_mensaje("Escuadrón completo seleccionado.")
		return
	var g = heroes[numero]
	if not g.vivo:
		mostrar_mensaje("%s ha caído y ya no puede recibir órdenes." % g.nombre)
		return
	if sumar:
		g.seleccionado = not g.seleccionado
		normalizar_seleccion()
	else:
		for i in range(1, heroes.size()):
			heroes[i].seleccionado = (heroes[i] == g)
	AudioManager.reproducir_sfx("ui_click", -4.0, 0.02)
	mostrar_mensaje("Seleccionados: %s." % nombres(seleccionados()))


func nombres(lista: Array) -> String:
	var partes = PackedStringArray()
	for g in lista:
		partes.append(g.nombre)
	return ", ".join(partes)


func ordenar(nueva: int) -> void:
	# F / G / H. H afecta a TODOS; F y G, a los seleccionados.
	if nueva == ScriptPersonaje.ORDEN_REAGRUPAR:
		seleccionar_todos()
	var receptores = seleccionados()
	if receptores.is_empty():
		mostrar_mensaje("No quedan guerreros que reciban órdenes.")
		return
	if paso == 1 and nueva == ScriptPersonaje.ORDEN_DEFENDER:
		cambiar_paso(2)
	elif paso == 2 and nueva != ScriptPersonaje.ORDEN_DEFENDER:
		cambiar_paso(3)
	var texto = ""
	var color: Color = ScriptPersonaje.DATOS_ORDEN[nueva]["color"]
	if nueva == ScriptPersonaje.ORDEN_SEGUIR:
		texto = "Seguir a Rumiñahui"
	elif nueva == ScriptPersonaje.ORDEN_DEFENDER:
		texto = "Defender posición"
	else:
		texto = "Reagrupar junto a Rumiñahui"
	for g in receptores:
		g.dar_orden(nueva)
		marcar_orden(g, color)
	AudioManager.reproducir_sfx("ui_click", -3.0, 0.02)
	mostrar_mensaje("%s: %s." % [texto, nombres(receptores)])


func ataque_coordinado() -> void:
	# ESPACIO: Rumiñahui y sus 3 guerreros atacan al enemigo más cercano que esté al alcance de mando.
	# Cada uno se acerca (solo ahora), golpea con su propio estilo y luego espera otra orden.
	var rumi = heroes[0]
	if not rumi.vivo:
		return
	if espera_comando > 0.0:
		mostrar_mensaje("El escuadrón recupera el aliento... (%.1f s)" % espera_comando)
		return
	var blanco = enemigo_al_alcance(rumi.position)
	if blanco == null:
		mostrar_mensaje("No hay enemigos al alcance de tu mando. Acércate a uno y pulsa ESPACIO.")
		return
	espera_comando = ESPERA_COMANDO
	var color: Color = ScriptPersonaje.DATOS_ORDEN[ScriptPersonaje.ORDEN_ATACAR]["color"]
	for h in heroes:
		if h.vivo:
			h.atacar_por_comando(blanco)
			marcar_orden(h, color)
	capa_efectos.anillo(blanco.position, 70.0, color, 0.45, 5.0, 20.0)
	AudioManager.reproducir_sfx("ui_click", -3.0, 0.02)
	mostrar_mensaje("¡Al ataque! El escuadrón ataca a %s." % blanco.nombre)


func enemigo_al_alcance(desde: Vector2):
	# El enemigo vivo y visible más cercano dentro del alcance de mando (o null)
	var mejor = null
	var mejor_distancia: float = ALCANCE_COMANDO
	for e in enemigos:
		if e.vivo and e.visible:
			var d: float = desde.distance_to(e.position)
			if d <= mejor_distancia:
				mejor_distancia = d
				mejor = e
	return mejor


func marcar_orden(g, color: Color) -> void:
	# Aro de color bajo el guerrero que acaba de recibir una orden
	capa_efectos.anillo(g.position, 55.0, color, 0.4, 4.0, 14.0)


func enemigo_en_punto(punto: Vector2):
	# Enemigo vivo bajo el cursor (si hay varios solapados, el más cercano al clic)
	var mejor = null
	var mejor_distancia = INF
	for e in enemigos:
		if e.vivo and e.contiene_punto(punto):
			var d = punto.distance_squared_to(e.global_position + Vector2(0, -60))
			if d < mejor_distancia:
				mejor_distancia = d
				mejor = e
	return mejor


func _on_orden_finalizada(personaje, motivo: String) -> void:
	if not combate_activo:
		return
	if motivo == "objetivo":
		# Varios guerreros pueden terminar a la vez (atacaban al mismo enemigo): un solo aviso por fotograma
		if liberados.is_empty():
			call_deferred("avisar_objetivo_eliminado")
		liberados.append(personaje)
	elif motivo == "reagrupado":
		var faltan = false
		for g in escuadron_vivo():
			if g.orden == ScriptPersonaje.ORDEN_REAGRUPAR:
				faltan = true
		if not faltan:
			mostrar_mensaje("¡Escuadrón reagrupado junto a Rumiñahui!")


func avisar_objetivo_eliminado() -> void:
	if combate_activo and not liberados.is_empty():
		var verbo = "retoma" if liberados.size() == 1 else "retoman"
		mostrar_mensaje("Objetivo eliminado. %s %s su orden anterior." % [nombres(liberados), verbo])
	liberados.clear()


# =====================================================================
#  3c. ESCENA 1: aprendizaje, llegada de los soldados y salida
# =====================================================================

func crear_hud_escena() -> void:
	# Poderes del escuadrón: visibles pero bloqueados en esta escena
	var teclas = ["Z", "X", "C"]
	for i in range(3):
		var x := 12.0 + i * 216.0
		var fondo = ColorRect.new()
		fondo.position = Vector2(x, 134)
		fondo.size = Vector2(210, 40)
		fondo.color = Color(0.1, 0.065, 0.04, 0.8)
		fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		capa_ui.add_child(fondo)
		crear_etiqueta("[%s] %s: poder" % [teclas[i], heroes[i + 1].nombre], Vector2(x, 135), Vector2(210, 20), 13, Color(0.6, 0.55, 0.5))
		crear_etiqueta("Bloqueado", Vector2(x, 154), Vector2(210, 18), 12, Color(0.6, 0.55, 0.5))
	etiqueta_objetivo = crear_etiqueta("", Vector2(0, 182), Vector2(ANCHO, 30), 19, DORADO)


func mostrar_titulo_escena() -> void:
	var velo = ColorRect.new()
	velo.color = Color(0.05, 0.03, 0.02, 0.82)
	velo.position = Vector2(0, 230)
	velo.size = Vector2(ANCHO, 170)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(velo)
	crear_etiqueta("EL CAMINO DE LA RESISTENCIA", Vector2(0, 22), Vector2(ANCHO, 50), 40, DORADO, HORIZONTAL_ALIGNMENT_CENTER, velo)
	crear_etiqueta("Atahualpa ha sido ejecutado. Rumiñahui reúne a sus guerreros: Waman, Puma y Kuntur.\nLos españoles siguen buscando el oro del rescate; la resistencia empieza hoy.", Vector2(0, 80), Vector2(ANCHO, 60), 19, CREMA, HORIZONTAL_ALIGNMENT_CENTER, velo)
	var tween = create_tween()
	tween.tween_interval(5.0)
	tween.tween_property(velo, "modulate:a", 0.0, 0.8)
	tween.tween_callback(velo.queue_free)


func cambiar_paso(nuevo: int) -> void:
	paso = nuevo
	reloj_paso = 0.0
	etiqueta_objetivo.text = OBJETIVOS[nuevo]
	if nuevo == 3:
		AudioManager.reproducir_musica("batalla", 2.0)
		entrar_soldado(0)
	elif nuevo == 4:
		AudioManager.reproducir_musica("exploracion", 2.0)


func entrar_soldado(i: int) -> void:
	var e = enemigos[i]
	e.position = Vector2(1225, 510 + i * 65)
	e.visible = true
	e.en_combate = true
	mostrar_mensaje("¡Un soldado español se acerca por el camino!")


func actualizar_escena(delta: float) -> void:
	reloj_paso += delta
	reloj_senal -= delta
	var rumi = heroes[0]
	if paso == 0 or paso == 4:
		var meta: Vector2 = META_INICIAL if paso == 0 else Vector2(1190, 535)
		if reloj_senal <= 0.0:
			reloj_senal = 0.7
			capa_efectos.anillo(meta, 55.0, DORADO, 0.9, 5.0, 8.0)
		if paso == 0 and rumi.position.distance_to(meta) < 60.0:
			cambiar_paso(1)
		elif paso == 4 and rumi.position.x >= 1150.0:
			terminar(true)
	elif paso == 3 and not enemigos[1].visible and (reloj_paso >= 9.0 or not enemigos[0].vivo):
		entrar_soldado(1)


# =====================================================================
#  4. AVISOS DE LOS PERSONAJES (señales)
# =====================================================================

func _on_golpeo(atacante, victima, dano: int, critico: bool) -> void:
	var color_numero = Color(1, 0.4, 0.3)
	if critico:
		color_numero = Color(1, 0.9, 0.2)
	mostrar_numero(victima, "-" + str(dano), color_numero)
	if atacante.tipo == "arcabucero":
		disparar_bala(atacante, victima)
	sonar_golpe(atacante, victima, critico)

	var texto = "%s golpea a %s (-%d)." % [atacante.nombre, victima.nombre, dano]
	if critico:
		texto = "¡Golpe crítico! " + texto
	if atacante.es_jugador and atacante.golpe_final:
		texto = "¡Golpe final! " + texto
		sacudir(3.0, 0.15)
		AudioManager.reproducir_sfx_en("golpe_critico", victima.position, -7.0, 0.02)
	if victima.defendiendo:
		texto += " Se defendió."
	if not victima.vivo:
		texto += " ¡%s cae derrotado!" % victima.nombre
	mostrar_mensaje(texto)


func sonar_golpe(atacante, victima, critico: bool) -> void:
	# Efectos posicionales: se oyen hacia el lado de la pantalla donde ocurre el golpe.
	if atacante.golpe_especial:
		return          # Golpe del Cóndor: su sonido ya se reprodujo al activarlo (_on_habilidad_usada)
	if atacante.tipo == "arcabucero":
		AudioManager.reproducir_sfx_en("disparo_arcabuz", atacante.position, -3.0)
		if victima.defendiendo:
			AudioManager.reproducir_sfx_en("bloqueo", victima.position, -3.0)
		else:
			AudioManager.reproducir_sfx_en("impacto_bala", victima.position, -4.0)
	elif victima.defendiendo:
		AudioManager.reproducir_sfx_en("bloqueo", victima.position, -2.0)
	elif atacante.tipo == "soldado" or atacante.tipo == "rumi":
		AudioManager.reproducir_sfx_en("golpe_acero", victima.position, -3.0)
	elif atacante.arma == "maza":
		AudioManager.reproducir_sfx_en("golpe_maza", victima.position, -3.0)
	else:
		AudioManager.reproducir_sfx_en("golpe_lanza", victima.position, -3.0)
	if critico:
		AudioManager.reproducir_sfx_en("golpe_critico", victima.position, -9.0, 0.02)


func _on_murio(personaje) -> void:
	if personaje.es_heroe:
		AudioManager.reproducir_sfx_en("muerte_aliado", personaje.position, -2.0)
	else:
		AudioManager.reproducir_sfx_en("muerte_enemigo", personaje.position, -2.0)
	actualizar_estado()
	if personaje.es_escuadron():
		normalizar_seleccion()
	if personaje.es_jugador:
		terminar(false)
	elif enemigos_vivos().size() == 0:
		cambiar_paso(4)


func _on_hierba_recogida() -> void:
	AudioManager.reproducir_sfx("hierba_recogida", -2.0, 0.02)
	hierbas_restantes -= 1
	for h in heroes:
		if h.vivo:
			var cantidad = h.curar(30)
			mostrar_numero(h, "+" + str(cantidad), Color(0.4, 1, 0.5))
	mostrar_mensaje("¡Hierba medicinal! Todo el escuadrón recupera vida.")
	actualizar_estado()


# =====================================================================
#  4b. RETROALIMENTACIÓN DE LAS HABILIDADES DE RUMIÑAHUI
# =====================================================================

func _on_habilidad_usada(id: String, cantidad: int) -> void:
	var rumi = heroes[0]
	var datos: Dictionary = ScriptPersonaje.HABILIDADES[id]
	if id == "Q":
		AudioManager.reproducir_sfx_en("especial_q", rumi.position, 0.0, 0.02)
		sacudir(7.0, 0.35)
		mostrar_mensaje("¡Golpe del Cóndor! La onda alcanza a %d enemigo%s." % [cantidad, "" if cantidad == 1 else "s"])
	elif id == "E":
		AudioManager.reproducir_sfx("misterio_revelacion", -7.0, 0.02)
		sacudir(2.5, 0.2)
		mostrar_mensaje("¡Espíritu de los Andes! Más velocidad y daño durante %d segundos." % int(datos["duracion"]))
	elif id == "R":
		AudioManager.reproducir_sfx("tesoro_hallazgo", -6.0, 0.02)
		AudioManager.reproducir_sfx_en("golpe_critico", rumi.position, -6.0)
		sacudir(4.0, 0.3)
		mostrar_mensaje("¡Grito de Guerra! Tus guerreros se fortalecen y recuperan vida.")
	aviso_flotante(rumi, datos["nombre"], COLORES_HABILIDAD[id])
	# Destello del casillero para confirmar que se activó
	var panel = hud_habilidades[id]["panel"]
	panel.modulate = Color(2.0, 1.8, 1.0)
	create_tween().tween_property(panel, "modulate", Color(1, 1, 1), 0.4)


func _on_habilidad_fallida(id: String, motivo: String) -> void:
	# No se pudo usar: recarga, poca energía o sin enemigos al alcance
	mostrar_mensaje(motivo)
	AudioManager.reproducir_sfx("bloqueo", -10.0, 0.05)
	if hud_habilidades.has(id):
		var panel = hud_habilidades[id]["panel"]
		panel.modulate = Color(1.0, 0.35, 0.35)
		create_tween().tween_property(panel, "modulate", Color(1, 1, 1), 0.35)


func _on_sanado(personaje, cantidad: int) -> void:
	if cantidad > 0:
		mostrar_numero(personaje, "+" + str(cantidad), Color(0.4, 1, 0.5))


func aviso_flotante(personaje, texto: String, color: Color) -> void:
	# Nombre de la habilidad que sube sobre el personaje y se desvanece
	var etiqueta = crear_etiqueta(texto, personaje.position + Vector2(-190, -255), Vector2(380, 40), 28, color)
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(etiqueta, "position:y", etiqueta.position.y - 50.0, 1.2)
	tween.tween_property(etiqueta, "modulate:a", 0.0, 0.7).set_delay(0.5)
	tween.chain().tween_callback(etiqueta.queue_free)


func sacudir(fuerza: float, duracion: float) -> void:
	# Pequeño temblor de la escena (la interfaz no se mueve: está en otra capa)
	if tween_sacudida != null and tween_sacudida.is_valid():
		tween_sacudida.kill()
	position = Vector2.ZERO
	tween_sacudida = create_tween()
	var pasos = maxi(2, int(duracion / 0.04))
	for i in range(pasos):
		var f = fuerza * (1.0 - float(i) / float(pasos))
		tween_sacudida.tween_property(self, "position", Vector2(randf_range(-f, f), randf_range(-f, f)), 0.04)
	tween_sacudida.tween_property(self, "position", Vector2.ZERO, 0.04)


# =====================================================================
#  5. AYUDAS
# =====================================================================

func enemigos_vivos() -> Array:
	var lista = []
	for e in enemigos:
		if e.vivo:
			lista.append(e)
	return lista


func actualizar_estado() -> void:
	etiqueta_estado.text = "Enemigos: %d      Hierbas en el campo: %d" % [enemigos_vivos().size(), hierbas_restantes]


func mostrar_mensaje(texto: String) -> void:
	etiqueta_mensaje.text = texto


func mostrar_numero(personaje, texto: String, color: Color) -> void:
	# Número flotante que sube y desaparece
	var numero = crear_etiqueta(texto, personaje.position + Vector2(-60, -130), Vector2(120, 40), 34, color)
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(numero, "position:y", numero.position.y - 60.0, 0.9)
	tween.tween_property(numero, "modulate:a", 0.0, 0.9)
	tween.chain().tween_callback(numero.queue_free)


func disparar_bala(atacante, victima) -> void:
	# Pequeña bala que vuela del arcabuz hasta la víctima
	var bala = ColorRect.new()
	bala.color = Color(1, 0.85, 0.3)
	bala.size = Vector2(12, 6)
	bala.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bala.position = atacante.position + Vector2(64 * atacante.direccion, -76)
	capa_ui.add_child(bala)
	var tween = create_tween()
	tween.tween_property(bala, "position", victima.position + Vector2(0, -60), 0.15)
	tween.tween_callback(bala.queue_free)


func terminar(victoria: bool) -> void:
	if juego_terminado:
		return
	juego_terminado = true
	etiqueta_objetivo.text = ""
	combate_activo = false
	for p in heroes + enemigos:
		p.en_combate = false
		p.defendiendo = false
	AudioManager.reproducir_stinger("victoria" if victoria else "derrota")
	await get_tree().create_timer(1.3).timeout
	if victoria:
		final_victoria()
	else:
		mostrar_mensaje("Rumiñahui ha caído...")
		var texto = "Rumiñahui ha caído en combate.\n\n"
		texto += "El camino hacia los Llanganates queda abierto para los españoles. ¡Inténtalo de nuevo!"
		mostrar_panel("DERROTA", texto, "Reintentar", Color(0.95, 0.35, 0.3), _reiniciar)


func final_victoria() -> void:
	# Narración final de la Escena 1 (la Escena 2 la cambia por la suya)
	mostrar_mensaje("El camino hacia los Llanganates está abierto.")
	var texto = "La primera patrulla española ha caído.\n\n"
	texto += "Pero el camino hacia los Llanganates es largo y peligroso: senderos cubiertos de neblina, precipicios y páramos helados, y detrás, más soldados que no dejarán de buscar el oro del rescate.\n\n"
	texto += "Rumiñahui y sus guerreros avanzan... y recuerdan cómo empezó todo."
	Campana.completar(1)
	mostrar_panel("ESCENA COMPLETADA", texto, "Continuar", DORADO, _ir_a_siguiente_escena, "tesoro_hallazgo")


func _ir_a_siguiente_escena() -> void:
	get_tree().change_scene_to_file("res://scenes/Escena2.tscn")
