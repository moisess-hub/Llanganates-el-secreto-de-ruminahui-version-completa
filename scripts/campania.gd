extends Node
# =====================================================================
#  campania.gd  -  Autoload "Campania": ordena las pantallas de los capítulos
#
#  Recorrido de cada capítulo:   portada  ->  narrativa (imagen + texto)  ->  nivel jugable
#  Todas las pantallas se cambian con un FUNDIDO a negro (ir_a).
#
#  Los niveles jugables usan la misma escena de siempre (Main.tscn): main.gd lee
#  Campania.nivel ("demo", "paramo" o "campamento") y arma el escenario que toca.
#  Aquí también viven los textos y los datos de cada nivel (peligros, posiciones).
# =====================================================================

const RUTA_MENU = "res://main_menu.tscn"
const RUTA_HISTORIA = "res://scenes/Historia.tscn"
const RUTA_NIVEL = "res://scenes/Main.tscn"
# Bloque final (escena 10): la huida de Rumiñahui -> victoria -> texto final -> créditos
const RUTA_HUIDA_INTRO = "res://scenes/bloque4/introduccion.tscn"
const RUTA_HUIDA = "res://scenes/bloque4/Huida.tscn"
const RUTA_FINAL = "res://scenes/bloque4/FinalNarrativo.tscn"
const RUTA_CREDITOS = "res://scenes/Creditos.tscn"
const PASO_HUIDA = {"tipo": "escena", "ruta": RUTA_HUIDA_INTRO}

const TEXTO_CAP2 = "Al oriente, donde la cordillera se vuelve filuda y el frío muerde los huesos, se alza la cordillera de los Llanganates. Un laberinto de páramos, lagunas heladas, barrancos profundos y una neblina tan espesa que borra el camino a pocos pasos. Quien entra sin conocer la tierra pierde el rumbo; quien entra con prisa, entrega su vida a la montaña. Para el general Rumiñahui, esas cumbres no son solo un refugio: son la última muralla para impedir que el oro sagrado financie la conquista del norte."

const TEXTO_CAP3 = "No eres un héroe solitario de leyenda. Eres parte de un pequeño escuadrón elegido para abrir camino y custodiar lo que queda. A tu lado marchan quienes sostienen la marcha en medio del desastre: Waman, el Guerrero, que pone el cuerpo frente al acero; Puma, el Yachak, que lee el clima, cura las heridas y llama a la neblina; y Kuntur, el Hondero, que vigila desde la distancia. La misión es clara, pero el costo puede serlo todo: mantener con vida a Rumiñahui y ocultar el secreto antes de que los exploradores españoles cierren el cerco.\n\nJunto al fuego, el escuadrón jura en voz baja custodiar lo que queda y no entregar el secreto mientras quede un guerrero en pie."

const CAPITULOS = {
	2: {
		"numero": "CAPÍTULO 2",
		"titulo": "LA LEYENDA DE LOS LLANGANATES",
		"portada": "res://imagenes/portada_capitulo2.png",
		"imagen": "res://imagenes/panoramica_llanganates.png",
		"encabezado": "Una fortaleza natural",
		"texto": TEXTO_CAP2,
		"nivel": "paramo",
		"niveles": ["paramo", "laberinto", "barranco", "campamento"],
	},
	3: {
		"numero": "CAPÍTULO 3",
		"titulo": "TU ESCUADRÓN Y EL JURAMENTO",
		"portada": "res://imagenes/portada_capitulo3.png",
		"imagen": "res://imagenes/fogata_juramento.png",
		"encabezado": "El juramento junto al fuego",
		"texto": TEXTO_CAP3,
		"nivel": "guerreros",
		"niveles": ["guerreros", "paso", "juramento"],     # Escena 7 · Los guerreros elegidos  ->  Escena 8 · La prueba del escuadrón
	},
}

# Datos de cada nivel jugable. "demo" es la demo original, sin cambios.
# barrancos: Rect2 (hieren y frenan) · lagunas: [centro, rx, ry] (frenan) · fuegos: centros (queman, radio 34)
const NIVELES = {
	"demo": {
		"titulo_intro": "La misión de Rumiñahui",
		"historia": "Año 1533. Atahualpa ha muerto y los españoles buscan el tesoro de su rescate. Rumiñahui y su escuadrón deben abrirse paso hacia los Llanganates para ocultarlo.",
		"objetivo": "",
		"heroes_pos": [Vector2(150, 520), Vector2(360, 480), Vector2(270, 570), Vector2(470, 545)],
		"enemigos_pos": [Vector2(850, 500), Vector2(1080, 560), Vector2(770, 555), Vector2(1150, 475)],
		"enemigos_nombre": ["Soldado", "Arcabucero", "Guardia español", "Tirador"],
		"hierbas": [Vector2(360, 590), Vector2(640, 485), Vector2(800, 585)],
	},
	"paramo": {
		"tema": "paramo", "escena": 4,
		"fondo": "res://imagenes/fondo_escena4.jpg",
		"titulo_intro": "Escena 4 · La entrada al páramo",
		"historia": "Montañas altas, pajonales, rocas y un viento helado: el escuadrón llega a los Llanganates. Rumiñahui sabe que pueden ser su última defensa.",
		"objetivo": "derrota a los españoles y cruza la salida iluminada.",
		"mensaje_inicio": "Avanza entre las montañas. Exploradores españoles buscan vuestro rastro.",
		"heroes_pos": [Vector2(120, 535), Vector2(75, 495), Vector2(65, 565), Vector2(180, 500)],
		# nombre, tipo, perfil, vida, daño mín, daño máx, velocidad, alcance, enfriamiento, posición, x de Rumiñahui que lo hace aparecer
		"enemigos": [
			["Explorador", "soldado", "flanqueador", 100, 8, 12, 90.0, 58.0, 1.4, Vector2(620, 520), 260],
			["Explorador", "soldado", "tanque", 110, 9, 13, 80.0, 58.0, 1.5, Vector2(760, 570), 260],
			["Rastreador", "arcabucero", "tirador", 85, 9, 13, 62.0, 160.0, 2.2, Vector2(1080, 500), 650],],
		"rocas": [Rect2(420, 470, 70, 45), Rect2(780, 555, 80, 45)],
		"hierbas": [Vector2(340, 585), Vector2(560, 488), Vector2(900, 590)],
		"salida": Vector2(1195, 535),
		"victoria": "El rastro queda borrado. Delante, el camino se cubre de una neblina cada vez más espesa.",
		"derrota": "Rumiñahui ha caído en los Llanganates. ¡Inténtalo de nuevo!",
	},
	"laberinto": {
		"tema": "paramo", "escena": 5,
		"fondo": "res://imagenes/fondo_escena5.jpg",
		"titulo_intro": "Escena 5 · El laberinto de neblina",
		"historia": "La neblina oculta caminos y enemigos. Quien no conoce la montaña se pierde entre piedras húmedas y lagunas.",
		"objetivo": "derrota a los españoles y cruza la salida iluminada.",
		"mensaje_inicio": "Busca la salida entre las rocas. Cuidado con las emboscadas.",
		"heroes_pos": [Vector2(120, 535), Vector2(75, 495), Vector2(65, 565), Vector2(180, 500)],
		# nombre, tipo, perfil, vida, daño mín, daño máx, velocidad, alcance, enfriamiento, posición, x de Rumiñahui que lo hace aparecer
		"enemigos": [
			["Explorador", "soldado", "flanqueador", 90, 8, 12, 92.0, 58.0, 1.4, Vector2(620, 500), 330],
			["Explorador ágil", "soldado", "flanqueador", 85, 8, 11, 98.0, 58.0, 1.3, Vector2(870, 575), 640],
			["Rastreador", "arcabucero", "tirador", 80, 9, 13, 62.0, 160.0, 2.3, Vector2(1100, 505), 840],],
		"rocas": [Rect2(300, 470, 50, 80), Rect2(500, 520, 50, 80), Rect2(680, 515, 130, 40), Rect2(920, 470, 50, 75)],
		"hierbas": [Vector2(420, 488), Vector2(610, 590), Vector2(880, 488)],
		"lagunas": [[Vector2(420, 578), 45.0, 16.0], [Vector2(745, 492), 55.0, 16.0], [Vector2(1040, 580), 60.0, 16.0]],
		"niebla_radio": 310.0,
		"salida": Vector2(1195, 535),
		"victoria": "Tras la neblina aparece un paso estrecho entre las montañas. El escuadrón lo atraviesa.",
		"derrota": "Rumiñahui ha caído en los Llanganates. ¡Inténtalo de nuevo!",
	},
	"barranco": {
		"tema": "paramo", "escena": 6,
		"fondo": "res://imagenes/fondo_escena6.jpg",
		"titulo_intro": "Escena 6 · El barranco de los perdidos",
		"historia": "Un camino angosto bordea un barranco profundo. Los españoles siguieron las huellas y preparan una emboscada.",
		"objetivo": "derrota a los españoles y cruza la salida iluminada.",
		"mensaje_inicio": "No pises el barranco. Haz clic en el Mosquetero: sin un aliado encima, su parapeto lo protege.",
		"heroes_pos": [Vector2(120, 535), Vector2(75, 495), Vector2(65, 565), Vector2(180, 500)],
		# nombre, tipo, perfil, vida, daño mín, daño máx, velocidad, alcance, enfriamiento, posición, x de Rumiñahui que lo hace aparecer
		"enemigos": [
			["Soldado", "soldado", "tanque", 125, 10, 15, 80.0, 58.0, 1.45, Vector2(700, 500), 300],
			["Soldado", "soldado", "flanqueador", 105, 9, 13, 92.0, 58.0, 1.3, Vector2(780, 545), 300],
			["Mosquetero", "arcabucero", "arcabucero", 95, 14, 20, 56.0, 175.0, 2.5, Vector2(1000, 490), 300],],
		"rocas": [Rect2(400, 470, 60, 45), Rect2(850, 525, 50, 40)],
		"hierbas": [Vector2(280, 488), Vector2(620, 540), Vector2(960, 488)],
		"barrancos": [Rect2(250, 567, 800, 34)],
		"viento": true, "desbloquea_furia": true,
		"salida": Vector2(930, 480),     # el puente
		"victoria": "La emboscada ha fracasado. Un cóndor cruza las montañas mientras el escuadrón continúa su camino.",
		"derrota": "Rumiñahui ha caído en los Llanganates. ¡Inténtalo de nuevo!",
	},
	"guerreros": {
		"numero": 7,
		"tema": "demo",
		"titulo_intro": "Escena 7 · Los guerreros elegidos",
		"historia": "Rumiñahui comprende que no puede proteger el secreto solo. Su escuadrón (Waman, Puma y Kuntur) es la fuerza que mantiene viva la resistencia.",
		"objetivo": "protege al escuadrón y derrota a los españoles. Tus guerreros no actúan solos: dales órdenes.",
		"mensaje_inicio": "Rumiñahui presenta a su escuadrón. Cuando lleguen los españoles, coordínalo con 1 2 3 · F G H · clic.",
		"heroes_pos": [Vector2(430, 535), Vector2(545, 495), Vector2(340, 490), Vector2(365, 585)],
		# nombre, tipo, perfil, vida, daño mín, daño máx, velocidad, alcance, enfriamiento, posición, x de Rumiñahui que lo hace aparecer
		# (aquí la x es 99999: no aparecen por avance; la escena 7 los hace entrar a los 14 s, ver scripts/escena7/guerreros.gd)
		"enemigos": [
			["Soldado", "soldado", "tanque", 125, 9, 13, 80.0, 58.0, 1.45, Vector2(1130, 505), 99999],
			["Soldado", "soldado", "flanqueador", 105, 8, 12, 90.0, 58.0, 1.35, Vector2(1160, 575), 99999],
			["Lancero", "soldado", "flanqueador", 115, 10, 14, 95.0, 74.0, 1.5, Vector2(1190, 535), 99999],],
		"hierbas": [Vector2(260, 590), Vector2(650, 490), Vector2(800, 590)],
		"victoria": "Los españoles se retiran. Rumiñahui recuerda a sus compañeros que deben mantenerse unidos para proteger el oro.",
		"derrota": "Rumiñahui ha caído y el escuadrón queda sin su general. ¡Inténtalo de nuevo!",
	},
	"paso": {
		"numero": 8,
		"tema": "demo",
		"titulo_intro": "Escena 8 · La prueba del escuadrón",
		"historia": "Un antiguo paso de montaña, entre ruinas cubiertas de vegetación, es la única vía hacia la última posición. Los españoles lo han cerrado.",
		"objetivo": "derrota al grupo español y abre el camino. Usa F (seguir), G (defender) y clic (atacar).",
		"mensaje_inicio": "El paso está bloqueado. Escucha las indicaciones y dirige al escuadrón.",
		"heroes_pos": [Vector2(220, 535), Vector2(150, 495), Vector2(150, 575), Vector2(90, 535)],
		# nombre, tipo, perfil, vida, daño mín, daño máx, velocidad, alcance, enfriamiento, posición, x (no se usa: los hace entrar el guion)
		"enemigos": [
			["Soldado", "soldado", "tanque", 110, 7, 11, 76.0, 58.0, 1.6, Vector2(820, 505), 99999],
			["Soldado", "soldado", "flanqueador", 90, 7, 10, 86.0, 58.0, 1.5, Vector2(840, 575), 99999],
			["Mosquetero", "arcabucero", "arcabucero", 80, 10, 15, 54.0, 175.0, 2.8, Vector2(1000, 495), 99999],
			["Fraile", "soldado", "fraile", 75, 0, 0, 45.0, 58.0, 2.0, Vector2(1070, 555), 99999],],
		"hierbas": [Vector2(300, 590), Vector2(600, 488), Vector2(760, 590)],
		"victoria": "El paso queda abierto. El escuadrón ha demostrado que puede luchar unido y se prepara para defender su última posición.",
		"derrota": "Rumiñahui ha caído ante la barrera del paso. ¡Inténtalo de nuevo!",
	},
	"juramento": {
		"numero": 9,
		"tema": "demo",
		"titulo_intro": "Escena 9 · El juramento de Rumiñahui",
		"historia": "Antes de cruzar la montaña, Rumiñahui y sus guerreros harán un juramento sobre el oro sagrado.",
		"objetivo": "defiende el antiguo paso y derrota a los españoles.",
		"mensaje_inicio": "El escuadrón jura proteger el oro sagrado.",
		"heroes_pos": [Vector2(140, 535), Vector2(75, 495), Vector2(65, 575), Vector2(55, 535)],
		# nombre, tipo, perfil, vida, daño mín, daño máx, velocidad, alcance, enfriamiento, posición, x (no se usa: los hace entrar el guion)
		"enemigos": [
			["Soldado", "soldado", "tanque", 90, 6, 10, 80.0, 58.0, 1.6, Vector2(930, 500), 99999],
			["Soldado", "soldado", "flanqueador", 80, 6, 10, 90.0, 58.0, 1.5, Vector2(960, 575), 99999],
			["Lancero", "soldado", "flanqueador", 75, 7, 11, 92.0, 74.0, 1.6, Vector2(1060, 520), 99999],
			["Lancero", "soldado", "tanque", 75, 7, 11, 84.0, 74.0, 1.7, Vector2(1100, 580), 99999],
			["Caballero", "soldado", "tanque", 160, 10, 15, 100.0, 80.0, 1.9, Vector2(1180, 535), 99999],],
		"hierbas": [Vector2(330, 590), Vector2(610, 488), Vector2(780, 590)],
		"desbloquea_halcon": true,
		"victoria": "El paso resiste, pero al otro lado de la montaña los españoles preparan un ataque mayor.",
		"derrota": "Rumiñahui ha caído y el juramento queda sin cumplir. ¡Inténtalo de nuevo!",
	},
	"campamento": {
		"numero": 7,
		"titulo_intro": "Capítulo 2 · Final: El campamento atacado",
		"historia": "Cae la tarde y el humo de los arcabuces llena el campamento. Los españoles llegaron antes de lo previsto y atacan por los dos lados.",
		"objetivo": "derrota a todos los atacantes. ¡Las fogatas queman!",
		"mensaje_inicio": "¡Emboscada en el campamento! Atacan por ambos lados. Las fogatas queman: no pelees sobre ellas.",
		"heroes_pos": [Vector2(640, 535), Vector2(525, 490), Vector2(575, 590), Vector2(765, 572)],
		"enemigos_pos": [Vector2(250, 505), Vector2(1130, 555), Vector2(1010, 520), Vector2(140, 580)],
		"enemigos_nombre": ["Soldado", "Arcabucero", "Guardia español", "Tirador"],
		"hierbas": [Vector2(470, 590), Vector2(820, 488), Vector2(1010, 590)],
		"fuegos": [Vector2(385, 545), Vector2(895, 540)],
		"victoria": "Los atacantes se retiran entre el humo. El campamento está maltrecho pero en pie, y el escuadrón ha demostrado que puede sostener la marcha en medio del desastre.",
		"derrota": "Rumiñahui ha caído y el campamento arde. Sin él, el escuadrón se dispersa. ¡Inténtalo de nuevo!",
	},
}

var nivel: String = "demo"          # nivel que cargará Main.tscn
var cola: Array = []                # pantallas que faltan del recorrido
var paso: Dictionary = {}           # pantalla actual: {"tipo": "portada"/"narrativa"/"nivel", "cap": 2 o 3}
var ocupado: bool = false
var velo: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Capa negra por encima de todo para los fundidos entre pantallas
	var capa = CanvasLayer.new()
	capa.layer = 100
	add_child(capa)
	velo = ColorRect.new()
	velo.color = Color(0.03, 0.02, 0.02, 0.0)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(velo)


func datos_nivel() -> Dictionary:
	return NIVELES.get(nivel, NIVELES["demo"])


func pasos_de(cap: int) -> Array:
	var lista: Array = [{"tipo": "portada", "cap": cap}, {"tipo": "narrativa", "cap": cap}]
	for n in CAPITULOS[cap].get("niveles", [CAPITULOS[cap]["nivel"]]):
		lista.append({"tipo": "nivel", "cap": cap, "nivel": n})
	return lista


func jugar_demo() -> void:
	nivel = "demo"
	cola.clear()
	paso = {}
	ir_a(RUTA_NIVEL)


func iniciar_capitulo(cap: int) -> void:
	cola = pasos_de(cap)
	if cap == 3:
		cola.append(PASO_HUIDA)      # tras el juramento llega la huida final
	siguiente()


func iniciar_campania() -> void:
	cola = pasos_de(2) + pasos_de(3)
	cola.append(PASO_HUIDA)          # escena final: la huida de Rumiñahui
	siguiente()


func hay_siguiente() -> bool:
	return not cola.is_empty()


func siguiente() -> void:
	# Avanza a la siguiente pantalla del recorrido; al terminar, vuelve al menú
	if cola.is_empty():
		volver_menu()
		return
	paso = cola.pop_front()
	if paso["tipo"] == "nivel":
		nivel = paso["nivel"]
		ir_a(RUTA_NIVEL)
	elif paso["tipo"] == "escena":
		ir_a(paso["ruta"])
	else:
		ir_a(RUTA_HISTORIA)


func reiniciar_nivel() -> void:
	ir_a(RUTA_NIVEL)


func volver_menu() -> void:
	nivel = "demo"
	cola.clear()
	paso = {}
	ir_a(RUTA_MENU)


func ir_a(ruta: String) -> void:
	# Fundido a negro -> cambio de escena -> fundido de vuelta
	if ocupado:
		return
	ocupado = true
	get_tree().paused = false
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	var salida = create_tween()
	salida.tween_property(velo, "color:a", 1.0, 0.45)
	await salida.finished
	get_tree().change_scene_to_file(ruta)
	await get_tree().process_frame
	await get_tree().process_frame
	var entrada = create_tween()
	entrada.tween_property(velo, "color:a", 0.0, 0.6)
	await entrada.finished
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ocupado = false


func cargar_imagen(ruta: String) -> Texture2D:
	# Carga una imagen del proyecto. Si no se pudo importar aún, la lee directo del archivo.
	if ResourceLoader.exists(ruta):
		var recurso = load(ruta)
		if recurso is Texture2D:
			return recurso
	if FileAccess.file_exists(ruta):
		var imagen = Image.load_from_file(ruta)
		if imagen != null and not imagen.is_empty():
			return ImageTexture.create_from_image(imagen)
	return null
