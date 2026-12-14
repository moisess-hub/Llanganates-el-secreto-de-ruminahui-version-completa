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
const ScriptFondo = preload("res://scripts/fondo.gd")
const ScriptPersonaje = preload("res://scripts/personaje.gd")
const ScriptHierba = preload("res://scripts/hierba.gd")
const ScriptEfectos = preload("res://scripts/efectos.gd")
const ScriptUiAndina = preload("res://scripts/ui_andina.gd")
const ScriptPausa = preload("res://scripts/pausa.gd")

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
var nivel: String = "demo"                     # "demo", "paramo" o "campamento" (lo decide Campania)
var datos_nivel: Dictionary = {}               # textos, posiciones y peligros del nivel (ver campania.gd)
var fondo_nodo: Node2D = null
var capa_pausa: CanvasLayer = null
const ScriptEscenasCap2 = preload("res://scripts/escenas_cap2.gd")
const ScriptEscena7 = preload("res://scripts/escena7/guerreros.gd")
const ScriptEscena8 = preload("res://scripts/escena8/paso.gd")
var guion: Node = null                         # guion de las Escenas 7 y 8 (null en los demás niveles)
const SOMBRA_NIEBLA = """shader_type canvas_item;
uniform vec2 foco = vec2(640.0, 535.0);
uniform float radio = 2000.0;
uniform float densidad = 0.12;
void fragment() {
	vec2 p = UV * vec2(1280.0, 720.0);
	float n = sin(p.x * 0.012 + TIME * 0.7) * sin(p.y * 0.035 - TIME * 0.4);
	float a = densidad + n * 0.08 + smoothstep(radio * 0.55, radio, length((p - foco) * vec2(1.0, 1.4))) * 0.55;
	COLOR = vec4(0.79, 0.83, 0.85, clamp(a, 0.0, 0.92) * smoothstep(180.0, 420.0, p.y));
}
"""
var decorado_cap2: Node2D = null
var niebla: ShaderMaterial = null
var emboscada: Array = []          # enemigos que aún no aparecen
var reloj_viento: float = 0.0
var recarga_furia: float = 0.0
var etiqueta_furia: Label = null
var recarga_halcon: float = 0.0
var etiqueta_halcon: Label = null
const ScriptEscena9 = preload("res://scripts/escena9/juramento.gd")
var salida_abierta: bool = false               # en el páramo: se abre al derrotar a los exploradores
var peligro_t: Dictionary = {}                 # segundos acumulados en terreno que quema o hiere

const COLORES_HABILIDAD = {
	"Q": Color(1.0, 0.9, 0.4),
	"E": Color(1.0, 0.8, 0.25),
	"R": Color(1.0, 0.55, 0.25),
}


func _ready() -> void:
	if ResourceLoader.exists(RUTA_FUENTE):
		fuente = load(RUTA_FUENTE) as Font
	nivel = Campania.nivel
	datos_nivel = Campania.datos_nivel()
	crear_fondo()
	crear_hierbas()
	crear_personajes()
	preparar_escena_cap2()
	preparar_guion()
	crear_audio()
	crear_interfaz()
	crear_pausa()
	mostrar_intro()


# =====================================================================
#  1. CREACIÓN DE LA ESCENA
# =====================================================================

func crear_fondo() -> void:
	var fondo = ScriptFondo.new()
	fondo.name = "Fondo"
	fondo.tema = datos_nivel.get("tema", nivel)
	fondo.datos = datos_nivel
	fondo_nodo = fondo
	add_child(fondo)


func crear_hierbas() -> void:
	capa_hierbas = Node2D.new()
	capa_hierbas.name = "Hierbas"
	add_child(capa_hierbas)
	var lugares = datos_nivel["hierbas"]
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
	heroes.append(nuevo_personaje("Rumiñahui", "rumi", Color(0.45, 0.15, 0.55), 160, 20, 28, true, datos_nivel["heroes_pos"][0], 200.0, 66.0, 1.0))
	# Los guerreros ayudan, pero Rumiñahui es quien más daño hace: ellos pegan algo menos
	heroes.append(nuevo_personaje("Waman", "inca", Color(0.75, 0.18, 0.15), 85, 9, 14, true, datos_nivel["heroes_pos"][1], 105.0, 58.0, 1.3))
	heroes.append(nuevo_personaje("Puma", "inca", Color(0.15, 0.45, 0.62), 85, 9, 14, true, datos_nivel["heroes_pos"][2], 105.0, 58.0, 1.3))
	heroes.append(nuevo_personaje("Kuntur", "inca", Color(0.85, 0.5, 0.12), 85, 9, 14, true, datos_nivel["heroes_pos"][3], 105.0, 58.0, 1.3))
	heroes[2].arma = "maza"                  # Puma pelea con una maza
	# Cada compañero se ve distinto (solo cambia el dibujo, no el combate):
	#   Waman = Guerrero (lanza y escudo) · Puma = Yachak (bastón ceremonial) · Kuntur = Hondero (honda y ropa de explorador)
	heroes[1].atuendo = "guerrero"
	heroes[2].atuendo = "yachak"
	heroes[3].atuendo = "hondero"
	heroes[0].es_jugador = true              # Rumiñahui lo controlas tú
	for i in range(1, heroes.size()):          # los 3 guerreros reciben órdenes: tecla 1, 2 o 3
		heroes[i].numero_escuadron = i
		heroes[i].indice_formacion = i - 1
		heroes[i].punto_defensa = heroes[i].position
		heroes[i].orden_finalizada.connect(_on_orden_finalizada)
	heroes[0].habilidad_usada.connect(_on_habilidad_usada)
	heroes[0].habilidad_fallida.connect(_on_habilidad_fallida)
	heroes[0].sanado.connect(_on_sanado)

	# Cuatro enemigos, cada uno con su propio perfil de IA (ver PERFILES en personaje.gd):
	#   Soldado         -> "tanque": aguanta y golpea fuerte; se cubre cuando está herido.
	#   Guardia español -> "flanqueador": rápido, golpea y se aparta; busca a los guerreros heridos.
	#   Arcabucero      -> "arcabucero": dispara fuerte de lejos y mantiene la distancia.
	#   Tirador         -> "tirador": dispara más seguido pero más flojo; remata a los débiles.
	if datos_nivel.has("enemigos"):
		for d in datos_nivel["enemigos"]:
			var e = nuevo_personaje(d[0], d[1], Color(0.55, 0.12, 0.12), d[3], d[4], d[5], false, Vector2(2000, d[9].y), d[6], d[7], d[8])
			e.perfil = d[2]
			e.visible = false
			enemigos.append(e)
			emboscada.append([e, d[9], d[10]])
	else:
		enemigos.append(nuevo_personaje(datos_nivel["enemigos_nombre"][0], "soldado", Color(0.55, 0.12, 0.12), 240, 15, 23, false, datos_nivel["enemigos_pos"][0], 80.0, 58.0, 1.45))
		enemigos.append(nuevo_personaje(datos_nivel["enemigos_nombre"][1], "arcabucero", Color(0.2, 0.25, 0.4), 150, 19, 27, false, datos_nivel["enemigos_pos"][1], 58.0, 175.0, 2.4))
		enemigos.append(nuevo_personaje(datos_nivel["enemigos_nombre"][2], "soldado", Color(0.62, 0.16, 0.12), 190, 12, 19, false, datos_nivel["enemigos_pos"][2], 98.0, 58.0, 1.2))
		enemigos.append(nuevo_personaje(datos_nivel["enemigos_nombre"][3], "arcabucero", Color(0.24, 0.29, 0.43), 130, 14, 21, false, datos_nivel["enemigos_pos"][3], 64.0, 160.0, 1.8))
		enemigos[0].perfil = "tanque"
		enemigos[1].perfil = "arcabucero"
		enemigos[2].perfil = "flanqueador"
		enemigos[3].perfil = "tirador"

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
	AudioManager.reproducir_musica("exploracion")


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
	var ayuda = crear_etiqueta("1-3 elegir · F seguir · G defender · H reagrupar · clic: atacar", Vector2(x0, 87), Vector2(430, 22), 12, CREMA, HORIZONTAL_ALIGNMENT_LEFT)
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
	var ayuda = crear_etiqueta("WASD o clic: mover · ESPACIO: defender · Q E R: habilidades", Vector2(x0, 692), Vector2(ancho + 12.0, 22), 12, CREMA, HORIZONTAL_ALIGNMENT_LEFT)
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
	var separacion = 8.0 if n <= 4 else 4.0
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
	var historia: String = datos_nivel["historia"]
	if datos_nivel["objetivo"] != "":
		historia += "\nObjetivo: " + datos_nivel["objetivo"]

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
	texto_rumi += "Defender: mantén ESPACIO (recibes un 60 % menos de daño)\n"
	texto_rumi += "Curar: toca las hierbas verdes del suelo"

	var texto_escuadron = "1 2 3: elegir guerrero (0 = todos, Mayús suma)\n"
	texto_escuadron += "F: seguir · G: defender posición · H: reagrupar a todos\n"
	texto_escuadron += "Clic en un enemigo: los elegidos lo atacan"

	var texto_pantalla = "Arriba a la izquierda: orden y vida de cada guerrero\n"
	texto_pantalla += "Arriba, junto al título: enemigos que quedan y su vida\n"
	texto_pantalla += "Abajo en el centro: tu vida y tu energía\n"
	texto_pantalla += "Abajo a la derecha: habilidades Q E R y su recarga\n"
	texto_pantalla += "Aro rojo sobre un enemigo: va a golpear, ¡esquiva o cúbrete!"

	var columnas = [
		[["RUMIÑAHUI", texto_rumi], ["HABILIDADES  (energía · recarga)", texto_habilidades]],
		[["ESCUADRÓN  (no ataca solo)", texto_escuadron], ["LA PANTALLA", texto_pantalla]],
	]
	mostrar_panel(datos_nivel["titulo_intro"], historia, "¡Comenzar!", DORADO, _comenzar, "misterio_revelacion", "CÓMO JUGAR", "", "¡Si Rumiñahui muere, la partida termina!  ·  ESC: pausa y guía", columnas)


func _comenzar() -> void:
	if panel_final != null:
		panel_final.queue_free()
		panel_final = null
	combate_activo = true
	AudioManager.reproducir_sfx("transicion_inicio", -2.0, 0.0)
	AudioManager.reproducir_musica("batalla", 2.5)     # fundido cruzado desde el tema de exploración
	for p in heroes + enemigos:
		p.en_combate = p.visible
	if datos_nivel.has("escena") or datos_nivel.has("numero"):
		Campana.empezar_escena()
	if guion != null:
		guion.empezar()
	mostrar_mensaje(datos_nivel.get("mensaje_inicio", "¡A la batalla! Rumiñahui es la flecha amarilla. Órdenes: F, G, H o clic en un enemigo. Aro rojo = golpe inminente."))


func _reiniciar() -> void:
	AudioManager.reproducir_sfx("transicion_escena", -3.0, 0.0)
	AudioManager.reproducir_musica("exploracion", 2.0)   # el AudioManager sobrevive a la recarga
	Campania.reiniciar_nivel()      # recarga el mismo nivel con un fundido


# =====================================================================
#  3. ENTRADA DEL JUGADOR (clic para caminar)
# =====================================================================

func _unhandled_input(event: InputEvent) -> void:
	if not combate_activo:
		return
	# Teclas del escuadrón: 1 2 3 (elegir), 0 (todos), F (seguir), G (defender), H (reagrupar)
	var tecla = event as InputEventKey
	if tecla != null:
		if tecla.pressed and not tecla.echo and not tecla.ctrl_pressed and not tecla.alt_pressed and not tecla.meta_pressed:
			if tecla_de_escuadron(tecla):
				get_viewport().set_input_as_handled()
		return
	# Clic: sobre un enemigo = orden de ataque · sobre el suelo = Rumiñahui camina
	var clic = event as InputEventMouseButton
	if clic != null and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT:
		if clic.position.y >= 620.0 or clic.position.y <= 130.0:
			return          # clic sobre la interfaz (panel inferior o banda del título): no es una orden
		var punto = get_global_mouse_position()
		var blanco = enemigo_en_punto(punto)
		if blanco != null:
			ordenar_ataque(blanco)
		else:
			heroes[0].ir_a(punto)


func tecla_de_escuadron(tecla: InputEventKey) -> bool:
	# Devuelve true si la tecla era una orden del escuadrón
	if tecla.keycode == KEY_T and etiqueta_furia != null:
		furia_del_condor()
		return true
	if tecla.keycode == KEY_V and etiqueta_halcon != null:
		espiritu_del_halcon()
		return true
	if tecla.keycode == KEY_F:
		ordenar(ScriptPersonaje.ORDEN_SEGUIR)
		return true
	if tecla.keycode == KEY_G:
		ordenar(ScriptPersonaje.ORDEN_DEFENDER)
		return true
	if tecla.keycode == KEY_H:
		ordenar(ScriptPersonaje.ORDEN_REAGRUPAR)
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
	if guion != null:
		guion.orden_dada(nueva, receptores)
	AudioManager.reproducir_sfx("ui_click", -3.0, 0.02)
	mostrar_mensaje("%s: %s." % [texto, nombres(receptores)])


func ordenar_ataque(blanco) -> void:
	var receptores = seleccionados()
	if receptores.is_empty():
		mostrar_mensaje("No quedan guerreros que reciban órdenes.")
		return
	var color: Color = ScriptPersonaje.DATOS_ORDEN[ScriptPersonaje.ORDEN_ATACAR]["color"]
	for g in receptores:
		g.dar_orden(ScriptPersonaje.ORDEN_ATACAR, blanco)
		marcar_orden(g, color)
	if guion != null:
		guion.orden_dada(ScriptPersonaje.ORDEN_ATACAR, receptores, blanco)
	capa_efectos.anillo(blanco.position, 70.0, color, 0.45, 5.0, 20.0)
	AudioManager.reproducir_sfx("ui_click", -3.0, 0.02)
	mostrar_mensaje("Atacar a %s: %s." % [blanco.nombre, nombres(receptores)])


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
	elif atacante.tipo == "soldado":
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
		if guion != null:
			guion.cierre()          # Escena 7: diálogo final de Rumiñahui y luego terminar(true)
		elif datos_nivel.has("salida"):
			abrir_salida()
		else:
			terminar(true)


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
	combate_activo = false
	for p in heroes + enemigos:
		p.en_combate = false
		p.defendiendo = false
	AudioManager.reproducir_stinger("victoria" if victoria else "derrota")
	await get_tree().create_timer(1.3).timeout
	if nivel != "demo":
		terminar_capitulo(victoria)
		return
	if victoria:
		mostrar_mensaje("¡Los españoles han sido derrotados!")
		var texto = "Los soldados españoles huyen entre la neblina.\n\n"
		texto += "Rumiñahui y su escuadrón continúan hacia lo más profundo de los Llanganates, donde el tesoro de Atahualpa quedará oculto para siempre.\n\n"
		texto += "(Fin de la demo)"
		mostrar_panel("¡VICTORIA!", texto, "Jugar de nuevo", DORADO, _reiniciar, "tesoro_hallazgo")
	else:
		mostrar_mensaje("Rumiñahui ha caído...")
		var texto = "Rumiñahui ha caído en combate.\n\n"
		texto += "El camino hacia los Llanganates queda abierto para los españoles. ¡Inténtalo de nuevo!"
		mostrar_panel("DERROTA", texto, "Reintentar", Color(0.95, 0.35, 0.3), _reiniciar)


# =====================================================================
#  CAPÍTULOS 2 y 3: pausa, terreno peligroso, salida y final de nivel
# =====================================================================

func crear_pausa() -> void:
	# Menú de pausa con la guía (ESC o P). Ver scripts/pausa.gd
	capa_pausa = ScriptPausa.new()
	capa_pausa.name = "MenuPausa"
	capa_pausa.main = self
	capa_pausa.fuente = fuente
	add_child(capa_pausa)


func _physics_process(delta: float) -> void:
	if not combate_activo or juego_terminado:
		return
	aplicar_terreno(delta)
	actualizar_escena_cap2(delta)
	# Páramo: al derrotar a los exploradores se abre la salida; hay que cruzarla
	if salida_abierta and heroes[0].vivo and heroes[0].position.distance_to(datos_nivel["salida"]) < 60.0:
		terminar(true)


func aplicar_terreno(delta: float) -> void:
	# Lagunas heladas: frenan. Barrancos: frenan y hieren (5 por segundo). Fogatas: queman (6 por segundo).
	# Afecta a todos (aliados y enemigos). La demo original no tiene ninguno de estos peligros.
	var barrancos: Array = datos_nivel.get("barrancos", [])
	var lagunas: Array = datos_nivel.get("lagunas", [])
	var fuegos: Array = datos_nivel.get("fuegos", [])
	if barrancos.is_empty() and lagunas.is_empty() and fuegos.is_empty():
		return
	for p in heroes + enemigos:
		if not p.vivo:
			continue
		var factor = 1.0
		var dano = 0
		for r in barrancos:
			if r.has_point(p.position):
				factor = minf(factor, 0.7)
				dano = 5
		for l in lagunas:
			var d: Vector2 = p.position - l[0]
			var nx = d.x / float(l[1])
			var ny = d.y / float(l[2])
			if nx * nx + ny * ny <= 1.0:
				factor = minf(factor, 0.55)
		for f in fuegos:
			if p.position.distance_to(f) <= 34.0:
				dano = 6
		p.factor_terreno = factor
		if dano > 0:
			peligro_t[p] = float(peligro_t.get(p, 0.0)) + delta
			if peligro_t[p] >= 1.0:
				peligro_t[p] = 0.0
				var real = p.recibir_dano(dano)
				mostrar_numero(p, "-" + str(real), Color(1.0, 0.6, 0.2))
				if p == heroes[0]:
					mostrar_mensaje("¡Terreno peligroso! Rumiñahui pierde vida: sal de la zona.")
		else:
			peligro_t[p] = 0.0


func abrir_salida() -> void:
	salida_abierta = true
	if fondo_nodo != null:
		fondo_nodo.salida_abierta = true
	AudioManager.reproducir_sfx("tesoro_hallazgo", -3.0, 0.0)
	mostrar_mensaje("¡Camino despejado! Cruza la salida iluminada, a la derecha.")
	if nivel == "paramo":
		mostrar_mensaje("La neblina se espesa... Cruza la salida iluminada.")
		create_tween().tween_method(func(v): niebla.set_shader_parameter("densidad", v), 0.12, 0.6, 3.0)
	elif nivel == "barranco":
		decorado_cap2.condor = true


func terminar_capitulo(victoria: bool) -> void:
	if victoria:
		mostrar_mensaje("¡Nivel superado!")
		var texto: String = datos_nivel["victoria"]
		if guion != null:
			texto = guion.texto_victoria(texto)
		var numero: int = datos_nivel.get("escena", datos_nivel.get("numero", 0))
		if numero > 0:
			Campana.completar(numero)
		if datos_nivel.get("desbloquea_furia", false):
			Campana.desbloquear_furia()
			texto += "\n\n¡Kuntur desbloquea la FURIA DEL CÓNDOR! Úsala con la tecla T."
		if datos_nivel.get("desbloquea_halcon", false):
			Campana.desbloquear_halcon()
			texto += "\n\n¡Waman desbloquea el ESPÍRITU DEL HALCÓN! Úsalo con la tecla V."
		var etiqueta_boton = "Continuar"
		if not Campania.hay_siguiente():
			texto += "\n\n(Fin de los capítulos jugables disponibles)"
			etiqueta_boton = "Volver al menú"
		mostrar_panel("¡VICTORIA!", texto, etiqueta_boton, DORADO, _continuar, "tesoro_hallazgo")
	else:
		mostrar_mensaje("Rumiñahui ha caído... la partida termina.")
		mostrar_panel("DERROTA", datos_nivel["derrota"], "Reintentar", Color(0.95, 0.35, 0.3), _reiniciar)


func _continuar() -> void:
	Campania.siguiente()      # siguiente pantalla del capítulo (o menú si no queda ninguna)


# =====================================================================
#  ESCENAS 4, 5 y 6 + FURIA DEL CÓNDOR (Kuntur)
# =====================================================================

func preparar_escena_cap2() -> void:
	if Campana.furia_condor and nivel != "demo":
		etiqueta_furia = Label.new()
		etiqueta_furia.position = Vector2(440, 132)
		etiqueta_furia.size = Vector2(400, 24)
		etiqueta_furia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		etiqueta_furia.add_theme_color_override("font_color", DORADO)
		etiqueta_furia.add_theme_color_override("font_outline_color", Color.BLACK)
		etiqueta_furia.add_theme_constant_override("outline_size", 5)
		etiqueta_furia.text = "T · Furia del Cóndor (Kuntur): lista"
		var capa = CanvasLayer.new()
		add_child(capa)
		capa.add_child(etiqueta_furia)
	if Campana.halcon and nivel != "demo":
		crear_etiqueta_halcon()
	if not datos_nivel.has("escena"):
		return
	decorado_cap2 = ScriptEscenasCap2.new()
	decorado_cap2.rocas = datos_nivel["rocas"]
	decorado_cap2.paso_estrecho = nivel == "laberinto"
	add_child(decorado_cap2)
	move_child(decorado_cap2, capa_personajes.get_index())
	for p in heroes + enemigos:
		p.rocas = datos_nivel["rocas"]
	var velo = ColorRect.new()
	velo.size = Vector2(1280, 720)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	niebla = ShaderMaterial.new()
	niebla.shader = Shader.new()
	niebla.shader.code = SOMBRA_NIEBLA
	niebla.set_shader_parameter("radio", datos_nivel.get("niebla_radio", 2000.0))
	niebla.set_shader_parameter("densidad", 0.12)
	velo.material = niebla
	add_child(velo)


func preparar_guion() -> void:
	# Escenas 7 y 8: añade el guion del nivel.
	# Se coloca ANTES de los personajes para que el decorado quede detrás de ellos.
	if nivel == "guerreros":
		guion = ScriptEscena7.new()
	elif nivel == "paso":
		guion = ScriptEscena8.new()
	elif nivel == "juramento":
		guion = ScriptEscena9.new()
	else:
		return
	guion.main = self
	add_child(guion)
	move_child(guion, capa_personajes.get_index())


func actualizar_escena_cap2(delta: float) -> void:
	if etiqueta_furia != null:
		recarga_furia = maxf(0.0, recarga_furia - delta)
		var estado: String = "lista" if recarga_furia <= 0.0 else "%d s" % int(ceil(recarga_furia))
		if not heroes[3].vivo:
			estado = "Kuntur ha caído"
		etiqueta_furia.text = "T · Furia del Cóndor (Kuntur): " + estado
	if etiqueta_halcon != null:
		recarga_halcon = maxf(0.0, recarga_halcon - delta)
		var estado_h: String = "lista" if recarga_halcon <= 0.0 else "%d s" % int(ceil(recarga_halcon))
		if not heroes[1].vivo:
			estado_h = "Waman ha caído"
		etiqueta_halcon.text = "V · Espíritu del Halcón (Waman): " + estado_h
	if niebla == null:
		return
	niebla.set_shader_parameter("foco", heroes[0].position + Vector2(0, -50))
	for dato in emboscada.duplicate():
		if heroes[0].position.x >= dato[2]:
			var e = dato[0]
			e.position = dato[1]
			e.visible = true
			e.modulate.a = 0.0          # sale poco a poco de la neblina
			create_tween().tween_property(e, "modulate:a", 1.0, 1.2)
			e.en_combate = true
			emboscada.erase(dato)
			mostrar_mensaje("¡%s español sale de la neblina!" % e.nombre)
	# Escena 6: el Mosquetero solo pierde su parapeto si un aliado lo está atacando de cerca
	if nivel == "barranco":
		for e in enemigos:
			if e.nombre != "Mosquetero" or not e.vivo:
				continue
			var cubierto: bool = true
			for h in heroes:
				if h.vivo and h.es_escuadron() and h.orden == ScriptPersonaje.ORDEN_ATACAR and h.objetivo_orden == e and h.position.distance_to(e.position) < 130.0:
					cubierto = false
			e.parapetado = cubierto
	# Ráfagas de viento que empujan hacia el barranco (cada 9 s)
	if datos_nivel.get("viento", false):
		reloj_viento += delta
		if reloj_viento >= 9.0:
			reloj_viento = 0.0
			mostrar_mensaje("¡Ráfaga de viento! Aléjate del borde.")
			for p in heroes + enemigos:
				if p.vivo and p.visible:
					p.empujar(Vector2(0, 110))


func crear_etiqueta_halcon() -> void:
	var capa = CanvasLayer.new()
	add_child(capa)
	var x: float = 440.0
	if etiqueta_furia != null:          # las dos a la vez: una al lado de la otra
		etiqueta_furia.position.x = 225.0
		x = 655.0
	etiqueta_halcon = crear_etiqueta("V · Espíritu del Halcón (Waman): lista", Vector2(x, 132), Vector2(400, 24), 15, Color(0.45, 0.95, 1.0), HORIZONTAL_ALIGNMENT_CENTER, capa)


func espiritu_del_halcon() -> void:
	# V: Waman se lanza sobre un enemigo (su objetivo o el más cercano) y queda potenciado 8 s
	var waman = heroes[1]
	if not waman.vivo or not waman.en_combate or recarga_halcon > 0.0:
		mostrar_mensaje("El Espíritu del Halcón no está disponible.")
		return
	var blanco = null
	if waman.objetivo_valido() and waman.objetivo_orden.visible:
		blanco = waman.objetivo_orden
	else:
		var activos: Array = enemigos_vivos().filter(func(e): return e.visible and e.en_combate)
		blanco = waman.mas_cercano(activos)
	if blanco == null:
		mostrar_mensaje("No hay enemigos a la vista.")
		return
	recarga_halcon = 22.0
	waman.halcon_restante = 8.0
	var lado: float = -1.0 if waman.position.x <= blanco.position.x else 1.0
	capa_efectos.alas(waman.position, 90.0, Color(0.4, 0.95, 1.0), 0.5)
	waman.position = blanco.position + Vector2(lado * 56.0, 0.0)
	waman.limitar_posicion()
	waman.dar_orden(ScriptPersonaje.ORDEN_ATACAR, blanco)
	waman.mirar_hacia(blanco)
	waman.animar("atacar", 0.6)
	capa_efectos.alas(blanco.position, 120.0, Color(0.4, 0.95, 1.0), 0.7)
	capa_efectos.anillo(blanco.position, 90.0, Color(0.4, 0.95, 1.0), 0.6, 6.0, 12.0)
	AudioManager.reproducir_sfx("especial_q", -3.0, 0.02)
	sacudir(5.0, 0.3)
	mostrar_mensaje("¡ESPÍRITU DEL HALCÓN! Waman cae sobre %s." % blanco.nombre)
	blanco.aturdir(1.2)
	var real = blanco.recibir_dano(35)
	mostrar_numero(blanco, "-" + str(real), Color(0.5, 0.95, 1.0))


func furia_del_condor() -> void:
	if not heroes[3].vivo or recarga_furia > 0.0:
		mostrar_mensaje("La Furia del Cóndor no está disponible.")
		return
	var blancos: Array = enemigos_vivos().filter(func(e): return e.visible)
	if blancos.is_empty():
		mostrar_mensaje("No hay enemigos a la vista.")
		return
	recarga_furia = 20.0
	heroes[3].animar("especial", 0.9)
	AudioManager.reproducir_sfx("especial_q", -2.0, 0.02)
	sacudir(6.0, 0.35)
	mostrar_mensaje("¡FURIA DEL CÓNDOR! Kuntur lanza una lluvia de piedras.")
	for e in blancos:
		capa_efectos.anillo(e.position, 75.0, Color(1.0, 0.75, 0.2), 0.6, 6.0, 12.0)
		e.aturdir(1.2)
		var real = e.recibir_dano(35)
		mostrar_numero(e, "-" + str(real), DORADO)
