extends Node2D
# =====================================================================
#  personaje.gd  -  Un personaje del juego (héroe o enemigo)
#
#  - Se dibuja con formas simples (sin imágenes).
#  - Tiene COLISIONES (Area2D):
#        * "hitbox": el cuerpo, un círculo que recibe los golpes.
#        * "zona":   el alcance de ataque, un círculo que detecta
#                    si tocamos el cuerpo de un rival.
#    Cuando la zona toca el cuerpo de un rival, ¡ataca!
#  - El punto (0, 0) del personaje son sus PIES.
#  - Los guerreros aliados (es_heroe y no es_jugador) NO atacan solos: obedecen
#    las órdenes del jugador (seguir, defender, reagrupar, atacar). Ver
#    "Control manual del escuadrón" más abajo.
#  - Los enemigos piensan solos (ver "IA de los enemigos" más abajo): detectan,
#    eligen objetivo, avisan antes de golpear, se apartan, se retiran y se
#    separan entre sí. Cada tipo de enemigo tiene su propio "perfil".
# =====================================================================

signal golpeo(atacante, victima, dano, critico)   # aviso: "di un golpe"
signal murio(personaje)                           # aviso: "me derrotaron"
signal habilidad_usada(id, cantidad)              # aviso: "Rumiñahui usó una habilidad" (cantidad = afectados)
signal habilidad_fallida(id, motivo)              # aviso: "no pude usarla" (recarga, poca energía, sin enemigos)
signal sanado(personaje, cantidad)                # aviso: "el Grito de Guerra curó a alguien"
signal orden_finalizada(personaje, motivo)        # aviso: "un guerrero terminó su orden solo" (motivo: "objetivo" o "reagrupado")

const RUTA_FUENTE = "res://fuentes/Lora-Bold.ttf"
const LIMITE_IZQ = 50.0
const LIMITE_DER = 1230.0
const LIMITE_ARRIBA = 475.0
const LIMITE_ABAJO = 595.0
const RATIO_Y = 0.55               # el suelo se ve aplastado: las áreas de habilidad son elipses

# --- Habilidades de Rumiñahui (cada una con su energía y su recarga independiente) ---
const HABILIDADES = {
	"Q": {"nombre": "Golpe del Cóndor", "corto": "Cóndor", "costo": 25, "recarga": 7.0, "radio": 210.0, "dano_min": 28, "dano_max": 36},
	"E": {"nombre": "Espíritu de los Andes", "corto": "Espíritu", "costo": 35, "recarga": 16.0, "duracion": 8.0},
	"R": {"nombre": "Grito de Guerra", "corto": "Grito", "costo": 50, "recarga": 24.0, "duracion": 8.0, "curacion": 0.35},
}
# --- Poderes de los guerreros aliados (no gastan la energía de Rumiñahui) ---
#   golpes = segundos tras activarlo en los que el poder hace efecto
const PODERES = {
	"Waman": {"tecla": "Z", "nombre": "Espíritu del Halcón", "recarga": 12.0, "golpes": [0.9], "dura": 1.5, "dano_min": 70, "dano_max": 85, "velocidad": 1.6, "duracion": 6.0},
	"Puma": {"tecla": "X", "nombre": "Espíritu del Puma", "recarga": 14.0, "golpes": [0.65], "dura": 1.3, "radio": 190.0, "dano_min": 45, "dano_max": 55},
	"Kuntur": {"tecla": "C", "nombre": "Furia del Cóndor", "recarga": 18.0, "golpes": [0.4, 1.35], "dura": 1.9, "radio": 260.0, "dano_min": 28, "dano_max": 36, "viento_min": 8, "viento_max": 12},
}
const ORO = Color(1.0, 0.82, 0.25)

# --- Órdenes del escuadrón (las da el jugador desde main.gd con dar_orden()) ---
const ORDEN_SEGUIR = 0             # F: seguir a Rumiñahui en formación
const ORDEN_DEFENDER = 1           # G: mantener la posición con la guardia en alto
const ORDEN_REAGRUPAR = 2          # H: correr junto a Rumiñahui (al llegar pasa a SEGUIR)
const ORDEN_ATACAR = 3             # ESPACIO: ir a por el enemigo y dar UN golpe (después vuelve a la orden anterior)
const LIMITE_COMANDO = 3.0         # segundos máximos para alcanzar al enemigo tras ESPACIO (si no llega, se rinde y no se bloquea)
# Estilo de cada guerrero en el ataque coordinado (ESPACIO). Rumiñahui usa sus números de siempre.
#   retraso   segundos que espera, ya tocando al enemigo, antes de golpear (así no pegan los cuatro a la vez)
#   anim      duración de su animación de ataque
#   mult      multiplicador de daño · critico: probabilidad de golpe crítico
#   empuje    cuánto retrocede el enemigo al recibir el golpe · aturde: segundos que lo deja tambaleando
#   velocidad multiplicador de velocidad al acercarse al enemigo
const ESTILO_ATAQUE = {
	"Rumiñahui": {"retraso": 0.0, "anim": 0.45, "mult": 1.0, "critico": 0.15, "empuje": 110.0},
	"Waman": {"retraso": 0.12, "anim": 0.26, "mult": 1.0, "critico": 0.35, "empuje": 40.0},
	"Puma": {"retraso": 0.40, "anim": 0.6, "mult": 1.5, "critico": 0.1, "empuje": 220.0, "aturde": 0.35},
	"Kuntur": {"retraso": 0.24, "anim": 0.32, "mult": 1.0, "critico": 0.2, "empuje": 70.0, "velocidad": 1.35},
}
const DATOS_ORDEN = {
	ORDEN_SEGUIR: {"texto": "Sigue", "color": Color(0.45, 0.92, 0.6)},
	ORDEN_DEFENDER: {"texto": "Defiende", "color": Color(0.45, 0.7, 1.0)},
	ORDEN_REAGRUPAR: {"texto": "Reagrupa", "color": Color(1.0, 0.8, 0.3)},
	ORDEN_ATACAR: {"texto": "Ataca", "color": Color(1.0, 0.4, 0.3)},
}
const FORMACION = [Vector2(70, -42), Vector2(70, 42), Vector2(135, 0)]   # (hacia atrás, arriba/abajo) respecto a Rumiñahui
const VEL_TROTE = 1.4              # multiplicador de velocidad al seguir si se quedaron lejos
const DISTANCIA_TROTE = 170.0
const VEL_REAGRUPAR = 2.2          # multiplicador de velocidad al reagruparse
const RADIO_ASEDIO = 56.0          # a qué distancia rodean al enemigo (menor que su alcance + el cuerpo rival: llegan a tocarlo)
const ANGULO_ASEDIO = 1.0          # separación (radianes) entre guerreros que atacan al mismo enemigo

# --- IA de los enemigos: cada perfil se comporta distinto ---
#   distancia       true = dispara de lejos · false = pelea cuerpo a cuerpo
#   deteccion       a cuántos píxeles ve a un rival (si hieren a un enemigo, todos se alertan)
#   peso_rumi       cuánto prefiere atacar a Rumiñahui (más alto = más lo persigue)
#   peso_debil      cuánto prefiere rematar a los heridos
#   peso_saturacion cuánto evita al rival que ya tiene a otro enemigo encima (reparte el ataque)
#   preparacion     segundos de aviso (aro rojo) antes de golpear: da tiempo a esquivar o cubrirse
#   pausa           segundos que se aparta/rodea después de golpear
#   retro           cuánto retrocede en esa pausa (0 = nada, 1 = mucho)
#   rodeo           cuánto da vueltas alrededor del rival mientras espera
#   retirada_vida   por debajo de esta fracción de vida se retira un momento
#   reposicion      si lo rodean, se aparta unos instantes
#   guardia         se cubre (como ESPACIO) cuando está herido y espera su turno
const PERFILES = {
	"tanque": {"distancia": false, "deteccion": 600.0, "peso_rumi": 70.0, "peso_debil": 80.0, "peso_saturacion": 70.0,
		"preparacion": 0.34, "pausa": 0.35, "retro": 0.15, "rodeo": 0.15, "retirada_vida": 0.18, "reposicion": false, "guardia": true},
	"flanqueador": {"distancia": false, "deteccion": 650.0, "peso_rumi": 30.0, "peso_debil": 110.0, "peso_saturacion": 60.0,
		"preparacion": 0.28, "pausa": 0.7, "retro": 0.9, "rodeo": 0.55, "retirada_vida": 0.35, "reposicion": true, "guardia": false},
	"arcabucero": {"distancia": true, "deteccion": 720.0, "peso_rumi": 40.0, "peso_debil": 100.0, "peso_saturacion": 55.0,
		"preparacion": 0.55, "pausa": 0.5, "retro": 1.0, "rodeo": 0.5, "retirada_vida": 0.3, "reposicion": true, "guardia": false, "dist_peligro": 150.0},
	"tirador": {"distancia": true, "deteccion": 720.0, "peso_rumi": 10.0, "peso_debil": 120.0, "peso_saturacion": 50.0,
		"preparacion": 0.45, "pausa": 0.4, "retro": 1.0, "rodeo": 0.6, "retirada_vida": 0.3, "reposicion": true, "guardia": false, "dist_peligro": 95.0},
	# Recluta (escena 1): avanza, avisa con tiempo y golpea; sin trucos
	"recluta": {"distancia": false, "deteccion": 2000.0, "peso_rumi": 50.0, "peso_debil": 30.0, "peso_saturacion": 80.0,
		"preparacion": 0.6, "pausa": 0.8, "retro": 0.3, "rodeo": 0.15, "retirada_vida": 0.0, "reposicion": false, "guardia": false},
	# Lancero: pelea desde la punta de la lanza y retrocede si se le meten dentro
	"lancero": {"distancia": false, "punta": true, "deteccion": 660.0, "peso_rumi": 35.0, "peso_debil": 90.0, "peso_saturacion": 60.0,
		"preparacion": 0.38, "pausa": 0.55, "retro": 0.7, "rodeo": 0.25, "retirada_vida": 0.25, "reposicion": false, "guardia": false},
	# Caballero: embiste desde lejos y nunca retrocede
	"caballero": {"distancia": false, "carga": true, "deteccion": 700.0, "peso_rumi": 80.0, "peso_debil": 60.0, "peso_saturacion": 40.0,
		"preparacion": 0.5, "pausa": 0.3, "retro": 0.0, "rodeo": 0.05, "retirada_vida": 0.0, "reposicion": false, "guardia": false},
	# Fraile: no pelea; cura y se mantiene lejos (ver pensar_fraile)
	"fraile": {"distancia": true, "apoyo": true},
}
const MARGEN_CONTACTO = 28.0       # radio del cuerpo (hitbox): la zona de ataque toca al rival a "alcance + 28"
const ENEMIGOS_ALERTA = 8.0        # segundos que todos los enemigos "lo saben todo" tras recibir un golpe
const ESPERA_RETIRADA = 8.0        # segundos mínimos entre una retirada por herida y la siguiente
const ESPERA_REPOSICION = 4.0      # segundos mínimos entre dos reposiciones por verse rodeado
const ESPERA_GUARDIA = 6.0         # segundos mínimos entre dos guardias
const ALIENTO_DISPARADOR = 1.4     # segundos seguidos que un tirador puede retroceder antes de plantarse a disparar
const SEPARACION_ENEMIGA = 70.0    # a esta distancia empiezan a apartarse unos enemigos de otros

const REGEN_ENERGIA = 6.0          # energía por segundo (x1.6 si te defiendes)
const ENERGIA_POR_GOLPE = 7.0      # energía que da cada golpe básico (el 3.º da más)
const ACELERACION = 1500.0         # píxeles/s² al empezar a moverse (movimiento fluido)
const FRENADO = 2200.0             # píxeles/s² al soltar las teclas

# --- Datos del personaje (main.gd los rellena con configurar()) ---
var nombre: String = "Guerrero"
var tipo: String = "inca"          # "rumi", "inca", "soldado" o "arcabucero"
var arma: String = "lanza"         # "lanza" o "maza" (solo para incas)
var color_ropa: Color = Color(0.8, 0.2, 0.2)
var vida_max: int = 80
var vida: int = 80
var dano_min: int = 12
var dano_max: int = 20
var es_heroe: bool = true
var velocidad: float = 100.0       # píxeles por segundo
var alcance: float = 58.0          # radio de la zona de ataque
var enfriamiento: float = 1.2      # segundos entre un golpe y otro

# --- Estado del combate ---
var vivo: bool = true
var defendiendo: bool = false
var es_jugador: bool = false       # true solo para Rumiñahui (lo controlas tú)
var en_combate: bool = false       # false mientras se ve la introducción o el final
var enfriamiento_restante: float = 0.0
var energia_max: float = 100.0     # solo Rumiñahui la usa
var energia: float = 70.0
var recargas: Dictionary = {"Q": 0.0, "E": 0.0, "R": 0.0}   # segundos que faltan para volver a usar cada habilidad
var espiritu_restante: float = 0.0 # Espíritu de los Andes activo (más velocidad y daño)
var fortaleza_restante: float = 0.0 # Grito de Guerra activo (más daño, recibe menos daño)
var aturdido_restante: float = 0.0 # tras el Golpe del Cóndor los enemigos se tambalean
var empuje: Vector2 = Vector2.ZERO # empujón que se va apagando solo
var velocidad_actual: Vector2 = Vector2.ZERO   # movimiento suavizado del jugador
var combo: int = 0                 # golpes seguidos de Rumiñahui (el 3.º es el golpe final)
var combo_tiempo: float = 0.0
var golpe_final: bool = false      # true solo durante el aviso del 3.er golpe (lo usa main.gd)
var efectos: Node2D = null         # sistema de efectos visuales (lo asigna main.gd)
var aliados: Array = []            # su equipo
var rivales: Array = []            # el equipo contrario
var destino: Vector2 = Vector2.ZERO
var tiene_destino: bool = false    # ¿el jugador hizo clic para caminar?
var moviendose: bool = false
var golpe_especial: bool = false   # true solo mientras dura el Golpe del Cóndor (el audio ya sonó al activarlo)
var distancia_paso: float = 0.0    # píxeles recorridos desde el último sonido de paso

# --- Control manual del escuadrón (solo guerreros aliados; Rumiñahui no las usa) ---
var orden: int = ORDEN_SEGUIR      # orden actual
var orden_base: int = ORDEN_SEGUIR # orden a la que vuelve tras cumplir un ataque (SEGUIR o DEFENDER)
var objetivo_orden = null          # enemigo asignado (solo con ORDEN_ATACAR)
var atacando_comando: bool = false # true desde que se pulsa ESPACIO hasta que da su golpe (o se rinde)
var tiempo_comando: float = 0.0    # segundos que le quedan para alcanzar al enemigo
var espera_golpe: float = 0.0      # retraso propio (ya tocando al enemigo) antes de golpear
var punto_defensa: Vector2 = Vector2.ZERO   # puesto que defiende con ORDEN_DEFENDER
var seleccionado: bool = true      # ¿recibe las órdenes que da el jugador?
var numero_escuadron: int = 0      # 1, 2 o 3: la tecla que lo selecciona
var indice_formacion: int = 0      # su sitio en la formación al seguir a Rumiñahui
var lado_formacion: int = -1       # -1 = detrás si Rumiñahui mira a la derecha

# --- IA de los enemigos (solo la usan los enemigos) ---
var perfil: String = "tanque"      # "tanque", "flanqueador", "arcabucero" o "tirador" (lo pone main.gd)
var blanco_ia = null               # rival que persigue ahora
var ia_victima = null              # rival al que apunta el golpe que está preparando
var ia_detectado: bool = true      # false = no ve a nadie y avanza con cautela
var ia_reeval: float = 0.0         # segundos hasta volver a elegir objetivo
var ia_pausa: float = 0.0          # tras golpear: tiempo apartándose antes de volver
var ia_preparando: float = 0.0     # tiempo que falta para soltar el golpe (aviso rojo)
var ia_preparacion_total: float = 0.3
var ia_retirada: float = 0.0       # tiempo que le queda de retirada
var ia_retirada_espera: float = 0.0
var ia_reposicion_espera: float = 0.0
var ia_guardia: float = 0.0        # tiempo que le queda con la guardia en alto
var ia_guardia_espera: float = 0.0
var ia_alerta: float = 0.0         # mientras sea > 0, ve a todo el mundo
var ia_orbita: int = 1             # hacia qué lado da vueltas (1 o -1)
var ia_orbita_cambio: float = 2.0
var ia_orbita_bloqueo: float = 0.0
var ia_aliento: float = ALIENTO_DISPARADOR   # lo que le queda de retroceder (solo tiradores)

# --- Embestida del Caballero ---
var ia_carga: float = 0.0          # tiempo que le queda embistiendo
var ia_carga_aviso: bool = false
var ia_carga_espera: float = 2.0
var ia_carga_dir: Vector2 = Vector2.LEFT
var ia_carga_tocados: Array = []

# --- Poder especial del guerrero ---
signal poder_impacto(personaje, cantidad, dano)
var poder_recarga: float = 0.0
var poder_t: float = -1.0          # segundos desde que se activó (-1 = sin poder en curso)
var poder_paso: int = 0
var poder_blanco = null
var poder_presas: Array = []
var veloz_restante: float = 0.0    # Waman: velocidad extra

# --- Colisiones ---
var hitbox: Area2D
var zona: Area2D

# --- Cosas visuales ---
var direccion: int = 1             # 1 = mira a la derecha, -1 = mira a la izquierda
var tiempo: float = 0.0
var fase: float = 0.0
var respiro: float = 0.0           # movimiento de "respiración" o de caminar
var golpe: float = 0.0             # 1 justo al atacar, baja a 0 (animación de golpe)
var fuente: Font

# --- Animaciones con sprites (Rumiñahui, Puma y Kuntur; los demás se dibujan por código) ---
const CARPETA_SPRITES = {"Rumiñahui": "ruminahui", "Puma": "puma", "Kuntur": "kuntur", "Waman": "waman",
	"Soldado": "soldado", "Mosquetero": "mosquetero", "Lancero": "lancero", "Caballero": "caballero", "Fraile": "fraile"}
var cura_espera: float = 4.0       # solo el Fraile
var cuadros: Dictionary = {}       # nombre de la animación -> lista de imágenes
var accion: String = ""            # "atacar", "especial" o "herido"
var accion_resto: float = 0.0
var accion_dura: float = 1.0
var tiempo_caido: float = 0.0
var rapidez: float = 0.0           # píxeles por segundo, para elegir caminar o correr
var posicion_previa: Vector2 = Vector2.ZERO


func configurar(n: String, t: String, color: Color, v: int, dmin: int, dmax: int, heroe: bool, vel: float, alc: float, enf: float) -> void:
	nombre = n
	tipo = t
	color_ropa = color
	vida_max = v
	vida = v
	dano_min = dmin
	dano_max = dmax
	es_heroe = heroe
	velocidad = vel
	alcance = alc
	enfriamiento = enf
	if heroe:
		direccion = 1
	else:
		direccion = -1


func _ready() -> void:
	fase = randf() * TAU
	fuente = ThemeDB.fallback_font
	if ResourceLoader.exists(RUTA_FUENTE):
		fuente = load(RUTA_FUENTE) as Font
	crear_colisiones()
	cargar_cuadros()
	posicion_previa = position
	if not es_heroe:
		# Cada enemigo empieza con una espera distinta: no atacan todos a la vez
		enfriamiento_restante = randf_range(0.4, 1.4)
		ia_orbita = 1 if randf() < 0.5 else -1
		ia_reeval = randf_range(0.0, 0.5)


func crear_colisiones() -> void:
	# Capa 1 = cuerpos de los héroes. Capa 2 = cuerpos de los enemigos.
	# El "mask" dice qué capa puede ver cada zona.

	# 1) Cuerpo (recibe golpes)
	hitbox = Area2D.new()
	hitbox.position = Vector2(0, -50)
	hitbox.monitoring = false
	if es_heroe:
		hitbox.collision_layer = 1
	else:
		hitbox.collision_layer = 2
	hitbox.collision_mask = 0
	hitbox.add_child(crear_forma(28.0))
	add_child(hitbox)

	# 2) Zona de ataque (detecta los cuerpos del equipo rival)
	zona = Area2D.new()
	zona.position = Vector2(0, -50)
	zona.monitorable = false
	zona.collision_layer = 0
	if es_heroe:
		zona.collision_mask = 2
	else:
		zona.collision_mask = 1
	zona.add_child(crear_forma(alcance))
	add_child(zona)


func crear_forma(radio: float) -> CollisionShape2D:
	var forma = CollisionShape2D.new()
	var circulo = CircleShape2D.new()
	circulo.radius = radio
	forma.shape = circulo
	return forma


# ---------------------------------------------------------------------
#  Movimiento y ataque (se ejecuta 60 veces por segundo)
# ---------------------------------------------------------------------

func cargar_cuadros() -> void:
	if not CARPETA_SPRITES.has(nombre):
		return
	for anim in ["quieto", "caminar", "correr", "saltar", "atacar", "especial", "herido", "derrota"]:
		var lista: Array = []
		var i := 0
		while ResourceLoader.exists("res://sprites/%s_%s_%d.png" % [CARPETA_SPRITES[nombre], anim, i]):
			lista.append(load("res://sprites/%s_%s_%d.png" % [CARPETA_SPRITES[nombre], anim, i]))
			i += 1
		if not lista.is_empty():
			cuadros[anim] = lista


func animar(nueva: String, dura: float) -> void:
	accion = nueva
	accion_dura = dura
	accion_resto = dura


func dibujar_sprite() -> void:
	var anim := "quieto"
	var i := int(tiempo * 5.0 + fase)
	if not vivo:
		anim = "derrota"
		i = int(tiempo_caido * 4.0)
	elif accion_resto > 0.0 and cuadros.has(accion):
		anim = accion
		i = int((1.0 - accion_resto / accion_dura) * cuadros[anim].size())
	elif moviendose:
		anim = "correr" if rapidez > 130.0 else "caminar"
		i = int(tiempo * 10.0)
	if not cuadros.has(anim):
		anim = "caminar" if anim == "correr" and cuadros.has("caminar") else "quieto"
	var total: int = cuadros[anim].size()
	if anim == "derrota" or anim == accion:
		i = mini(i, total - 1)     # estas animaciones no se repiten
	else:
		i = i % total
	# Los pies quedan en el punto (0, 0); al mirar a la izquierda se voltea la imagen
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(direccion, 1.0))
	draw_texture(cuadros[anim][i], Vector2(-160, -190))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _process(delta: float) -> void:
	tiempo += delta
	accion_resto = maxf(0.0, accion_resto - delta)
	if not vivo:
		tiempo_caido += delta
	golpe = maxf(0.0, golpe - delta * 4.0)
	if moviendose:
		respiro = -absf(sin(tiempo * 12.0)) * 4.0     # rebote al caminar
	else:
		respiro = sin(tiempo * 2.5 + fase) * 1.5      # respiración
	queue_redraw()


func _physics_process(delta: float) -> void:
	rapidez = position.distance_to(posicion_previa) / maxf(delta, 0.001)
	posicion_previa = position
	moviendose = false
	if not en_combate:
		return
	actualizar_poder(delta)
	if not vivo:
		return

	enfriamiento_restante = maxf(0.0, enfriamiento_restante - delta)
	actualizar_estados(delta)
	aplicar_empuje(delta)
	if aturdido_restante > 0.0:
		ia_preparando = 0.0         # un aturdimiento interrumpe el golpe que preparaba
		ia_guardia = 0.0
		ia_carga = 0.0
		ia_carga_aviso = false
		if not es_heroe:
			defendiendo = false
		return                      # aturdido: no se mueve ni ataca

	if nombre == "Fraile":
		curar_companeros(delta)

	var en_contacto = objetivos_en_contacto()

	if es_jugador:
		defendiendo = Input.is_key_pressed(KEY_SHIFT)     # mantén Mayús para defenderte (ESPACIO ahora es atacar)
		mover_jugador(delta)
		separarse_de_aliados(delta)
		# Rumiñahui NO golpea solo: solo ataca cuando el jugador pulsa ESPACIO
		avanzar_ataque_comando(delta, en_contacto)
	elif es_escuadron():
		mover_escuadron(delta, en_contacto)
		separarse_de_aliados(delta)
		# Los guerreros SOLO golpean tras ESPACIO, y una sola vez por orden
		if orden == ORDEN_ATACAR:
			avanzar_ataque_comando(delta, en_contacto)
	else:
		pensar_enemigo(delta, en_contacto)    # IA del enemigo (movimiento + decidir cuándo golpear)
		separarse_de_aliados(delta)


# ---------------------------------------------------------------------
#  Ataque coordinado (ESPACIO). main.gd elige al enemigo y llama a atacar_por_comando().
#  Cada uno se acerca (si hace falta), espera su pequeño retraso y da UN golpe.
#  Después espera una nueva orden del jugador.
# ---------------------------------------------------------------------

func atacar_por_comando(blanco) -> void:
	if es_escuadron():
		dar_orden(ORDEN_ATACAR, blanco)          # pone la orden (y recuerda la anterior para volver a ella)
	objetivo_orden = blanco
	atacando_comando = true
	tiempo_comando = LIMITE_COMANDO
	var estilo: Dictionary = ESTILO_ATAQUE.get(nombre, {})
	espera_golpe = float(estilo.get("retraso", 0.0))
	tiene_destino = false


func cancelar_ataque_comando() -> void:
	atacando_comando = false
	objetivo_orden = null
	if es_escuadron() and orden == ORDEN_ATACAR:
		orden = orden_base                       # vuelve a seguir o defender
		defendiendo = (orden == ORDEN_DEFENDER)
		orden_finalizada.emit(self, "ataque")


func teclas_de_movimiento() -> bool:
	return Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_S) \
		or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_DOWN)


func avanzar_ataque_comando(delta: float, en_contacto: Array) -> void:
	if not atacando_comando:
		return
	if not objetivo_valido():
		cancelar_ataque_comando()
		return
	tiempo_comando -= delta
	if es_jugador and teclas_de_movimiento():
		cancelar_ataque_comando()                # si el jugador se mueve, él manda
		return
	if en_contacto.has(objetivo_orden):
		# Impacto real: el enemigo está dentro de la zona de ataque
		mirar_hacia(objetivo_orden)
		espera_golpe -= delta
		if espera_golpe <= 0.0 and enfriamiento_restante <= 0.0 and not defendiendo:
			atacar(objetivo_orden)
			cancelar_ataque_comando()
			return
	elif es_jugador:
		var mult: float = 1.45 if espiritu_restante > 0.0 else 1.0
		ir_hacia(objetivo_orden.position, mult, delta)   # los guerreros se acercan en mover_escuadron
	if tiempo_comando <= 0.0:
		cancelar_ataque_comando()                # no pudo llegar a tiempo: no se queda bloqueado


func curar_companeros(delta: float) -> void:
	# El Fraile cura cada 4,5 s a todos los compañeros heridos que tenga cerca (él incluido)
	cura_espera -= delta
	if cura_espera > 0.0:
		return
	var curados := 0
	for e in aliados:
		if e.vivo and e.vida < e.vida_max and position.distance_to(e.position) <= 240.0:
			e.curar(16)
			curados += 1
			if efectos != null:
				efectos.anillo(e.position, 55.0, Color(0.5, 1.0, 0.55), 0.6, 4.0, 10.0)
				efectos.chispas(e.position + Vector2(0, -60), Color(0.6, 1.0, 0.6), 8, 90.0, 0.8, -160.0)
	if curados == 0:
		return
	cura_espera = 4.5
	animar("especial", 0.9)
	if efectos != null:
		efectos.anillo(position, 240.0, Color(0.9, 1.0, 0.6), 0.8, 4.0, 20.0)


func pensar_fraile(delta: float) -> void:
	# Huye de los guerreros; si no hay peligro, va hacia sus heridos o se pone detrás de un compañero
	defendiendo = false
	var amenazas: Array = rivales_a_menos_de(230.0)
	if not amenazas.is_empty():
		var huida: Vector2 = direccion_retirada(amenazas)
		if acorralado():
			huida = Vector2(0.0, 1.0 if position.y < (LIMITE_ARRIBA + LIMITE_ABAJO) * 0.5 else -1.0)
		moverse_ia(huida, 1.0, delta, false)
		return
	var meta = null
	var peor := INF
	for e in aliados:
		if e != self and e.vivo:
			var puntaje: float = float(e.vida) / float(e.vida_max) + position.distance_to(e.position) / 3000.0
			if puntaje < peor:
				peor = puntaje
				meta = e
	if meta == null:
		return
	var enemigo = mas_cercano(rivales)
	var lado_seguro: float = 1.0
	if enemigo != null and enemigo.position.x > meta.position.x:
		lado_seguro = -1.0
	var punto: Vector2 = limitar_punto(meta.position + Vector2(110.0 * lado_seguro, 0.0))
	if position.distance_to(punto) > 30.0:
		moverse_ia((punto - position).normalized(), 1.0, delta, false)


func actualizar_estados(delta: float) -> void:
	# Temporizadores de efectos, combo, recargas y energía
	espiritu_restante = maxf(0.0, espiritu_restante - delta)
	fortaleza_restante = maxf(0.0, fortaleza_restante - delta)
	aturdido_restante = maxf(0.0, aturdido_restante - delta)
	if combo > 0:
		combo_tiempo -= delta
		if combo_tiempo <= 0.0:
			combo = 0
	if not es_jugador:
		return
	for id in recargas:
		var antes: float = recargas[id]
		recargas[id] = maxf(0.0, antes - delta)
		if antes > 0.0 and recargas[id] <= 0.0:
			AudioManager.reproducir_sfx("habilidad_lista", -6.0)
	var regen = REGEN_ENERGIA * (1.6 if defendiendo else 1.0)
	energia = minf(energia_max, energia + regen * delta)


func aplicar_empuje(delta: float) -> void:
	if empuje.length() > 1.0:
		position += empuje * delta
		limitar_posicion()
		empuje = empuje.move_toward(Vector2.ZERO, 900.0 * delta)


func empujar(fuerza: Vector2) -> void:
	empuje = fuerza


func aturdir(segundos: float) -> void:
	aturdido_restante = maxf(aturdido_restante, segundos)


func multiplicador_dano() -> float:
	var m = 1.0
	if espiritu_restante > 0.0:
		m *= 1.5
	if fortaleza_restante > 0.0:
		m *= 1.3
	return m


func objetivos_en_contacto() -> Array:
	# Pregunta a la colisión: ¿qué cuerpos rivales está tocando mi zona?
	var lista = []
	for area in zona.get_overlapping_areas():
		var otro = area.get_parent()
		if otro.vivo and not lista.has(otro):
			lista.append(otro)
	return lista


func mover_jugador(delta: float) -> void:
	var dir = Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0

	var vel = velocidad
	if espiritu_restante > 0.0:
		vel *= 1.45                # Espíritu de los Andes: más rápido
	if defendiendo:
		vel *= 0.4                 # defendiendo te mueves más lento

	# Velocidad que queremos alcanzar (teclado o clic en el suelo)
	var deseada = Vector2.ZERO
	if dir != Vector2.ZERO:
		tiene_destino = false
		deseada = dir.normalized() * vel
	elif tiene_destino:
		var falta = destino - position
		if falta.length() < 6.0:
			tiene_destino = false
		else:
			# frena suavemente al llegar al punto del clic
			deseada = falta.normalized() * vel * clampf(falta.length() / 60.0, 0.25, 1.0)

	# Aceleración y frenado graduales: el movimiento es fluido, sin arranques bruscos
	var cambio = ACELERACION if deseada != Vector2.ZERO else FRENADO
	velocidad_actual = velocidad_actual.move_toward(deseada, cambio * delta)
	if velocidad_actual.length() > 4.0:
		mover(velocidad_actual.normalized(), velocidad_actual.length() * delta)


# ---------------------------------------------------------------------
#  Habilidades especiales de Rumiñahui (teclas Q, E y R)
# ---------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	# Se detecta el momento exacto en que se pulsa la tecla (no se pierde ninguna pulsación)
	if not es_jugador or not vivo or not en_combate:
		return
	var tecla = event as InputEventKey
	if tecla == null or not tecla.pressed or tecla.echo:
		return
	if tecla.keycode == KEY_Q:
		usar_habilidad("Q")
	elif tecla.keycode == KEY_E:
		usar_habilidad("E")
	elif tecla.keycode == KEY_R:
		usar_habilidad("R")


func usar_habilidad(id: String) -> void:
	var datos: Dictionary = HABILIDADES[id]
	if recargas[id] > 0.0:
		habilidad_fallida.emit(id, "%s en recarga (%.1f s)." % [datos["nombre"], recargas[id]])
		return
	if energia < datos["costo"]:
		habilidad_fallida.emit(id, "Energía insuficiente para %s (cuesta %d)." % [datos["nombre"], datos["costo"]])
		return
	var cantidad := -1
	if id == "Q":
		cantidad = golpe_del_condor()
	elif id == "E":
		cantidad = espiritu_de_los_andes()
	elif id == "R":
		cantidad = grito_de_guerra()
	if cantidad < 0:
		return                      # no se pudo activar: no se gasta energía ni recarga
	energia -= datos["costo"]
	recargas[id] = datos["recarga"]
	animar("especial", 0.8)
	habilidad_usada.emit(id, cantidad)


func en_elipse(punto: Vector2, radio: float) -> bool:
	# ¿Está el punto dentro del área de la habilidad? (elipse, igual que el anillo dibujado)
	var d = punto - position
	var nx = d.x / radio
	var ny = d.y / (radio * RATIO_Y)
	return nx * nx + ny * ny <= 1.0


func golpe_del_condor() -> int:
	# Q: onda expansiva que daña a TODOS los enemigos cercanos, los empuja y los aturde un instante
	var datos: Dictionary = HABILIDADES["Q"]
	var radio: float = datos["radio"]
	var objetivos = []
	for r in rivales:
		if r.vivo and en_elipse(r.position, radio + 20.0):
			objetivos.append(r)
	if objetivos.is_empty():
		habilidad_fallida.emit("Q", "Golpe del Cóndor: no hay enemigos al alcance.")
		return -1

	var cercano = mas_cercano(objetivos)
	direccion = 1 if cercano.position.x >= position.x else -1
	golpe = 1.0
	if efectos != null:
		efectos.anillo(position, radio, Color(1.0, 0.88, 0.35), 0.6, 8.0, 20.0)
		efectos.anillo(position, radio * 0.6, Color(1, 1, 1), 0.4, 5.0, 10.0)
		efectos.alas(position, radio * 0.75, Color(1.0, 0.85, 0.3), 0.65)
		efectos.chispas(position + Vector2(0, -6), Color(0.85, 0.72, 0.5), 18, 280.0, 0.6)

	golpe_especial = true
	for r in objetivos:
		var dano = int(randi_range(datos["dano_min"], datos["dano_max"]) * multiplicador_dano())
		var real = r.recibir_dano(dano)
		golpeo.emit(self, r, real, false)
		if efectos != null:
			efectos.chispas(r.position + Vector2(0, -60), Color(1.0, 0.9, 0.4), 12, 260.0)
		if r.vivo:
			var lejos = r.position - position
			if lejos.length() < 1.0:
				lejos = Vector2(direccion, 0)
			r.empujar(lejos.normalized() * 460.0)
			r.aturdir(0.7)
	golpe_especial = false
	return objetivos.size()


func espiritu_de_los_andes() -> int:
	# E: más velocidad y más daño durante unos segundos
	espiritu_restante = HABILIDADES["E"]["duracion"]
	golpe = 0.6
	if efectos != null:
		efectos.anillo(position, 120.0, Color(1.0, 0.82, 0.25), 0.55, 6.0, 15.0)
		efectos.chispas(position + Vector2(0, -60), Color(1.0, 0.9, 0.4), 16, 230.0, 0.7, -120.0)
	return 0


func grito_de_guerra() -> int:
	# R: fortalece a todo el escuadrón (más daño, menos daño recibido) y recupera parte de su vida
	var datos: Dictionary = HABILIDADES["R"]
	var afectados = 0
	for h in aliados:
		if h.vivo:
			h.fortaleza_restante = datos["duracion"]
			var cura = h.curar(int(ceil(h.vida_max * float(datos["curacion"]))))
			sanado.emit(h, cura)
			afectados += 1
			if efectos != null:
				efectos.anillo(h.position, 62.0, Color(1.0, 0.6, 0.2), 0.7, 5.0, 10.0)
	golpe = 1.0
	if efectos != null:
		efectos.anillo(position, 560.0, Color(1.0, 0.75, 0.25), 0.85, 8.0, 20.0)
		efectos.anillo(position, 360.0, Color(1.0, 0.45, 0.2), 0.7, 5.0, 10.0)
	return afectados


func ir_a(punto: Vector2) -> void:
	# Lo llama main.gd cuando haces clic en el suelo
	destino = Vector2(clampf(punto.x, LIMITE_IZQ, LIMITE_DER), clampf(punto.y, LIMITE_ARRIBA, LIMITE_ABAJO))
	tiene_destino = true


# ---------------------------------------------------------------------
#  IA de los enemigos
#  Cada fotograma, pensar_enemigo() decide en este orden:
#    1. ¿A quién ataco? (detección + elegir_blanco)
#    2. ¿Estoy preparando un golpe? Me quedo quieto y lo suelto al terminar el aviso.
#    3. ¿Estoy en peligro? (herido o rodeado) -> retirada / reposición / guardia
#    4. ¿Puedo golpear ya? -> empiezo el aviso (aro rojo) antes del golpe
#    5. Si no, me muevo: acercarme, rodear, apartarme o mantener la distancia.
#  El perfil (PERFILES) cambia los números; "distancia" cambia el estilo de pelea.
# ---------------------------------------------------------------------

func pensar_enemigo(delta: float, en_contacto: Array) -> void:
	var p: Dictionary = PERFILES.get(perfil, PERFILES["tanque"])
	if p.has("apoyo"):
		pensar_fraile(delta)
		return
	var a_distancia: bool = p["distancia"]
	ia_carga_espera = maxf(0.0, ia_carga_espera - delta)
	if ia_carga > 0.0:
		avanzar_carga(delta)
		return

	# Relojes internos
	ia_pausa = maxf(0.0, ia_pausa - delta)
	ia_alerta = maxf(0.0, ia_alerta - delta)
	ia_retirada = maxf(0.0, ia_retirada - delta)
	ia_retirada_espera = maxf(0.0, ia_retirada_espera - delta)
	ia_reposicion_espera = maxf(0.0, ia_reposicion_espera - delta)
	ia_guardia = maxf(0.0, ia_guardia - delta)
	ia_guardia_espera = maxf(0.0, ia_guardia_espera - delta)
	ia_orbita_bloqueo = maxf(0.0, ia_orbita_bloqueo - delta)
	ia_reeval -= delta
	ia_orbita_cambio -= delta
	if ia_orbita_cambio <= 0.0:
		ia_orbita = -ia_orbita
		ia_orbita_cambio = randf_range(1.5, 3.0)
	defendiendo = ia_guardia > 0.0

	# 1) Objetivo: se vuelve a elegir cada cierto tiempo (o si el actual cayó)
	if ia_reeval <= 0.0 or not blanco_ia_valido():
		blanco_ia = elegir_blanco(p)
		ia_reeval = randf_range(0.7, 1.2)
	if blanco_ia == null:
		return
	var al_blanco: Vector2 = blanco_ia.position - position
	var dist: float = al_blanco.length()
	var atras: Vector2 = -al_blanco.normalized()
	var lado: Vector2 = Vector2(-atras.y, atras.x) * float(ia_orbita)
	var cerca: Array = rivales_a_menos_de(100.0)
	var fraccion: float = float(vida) / float(vida_max)
	var rango: float = alcance + MARGEN_CONTACTO     # distancia a la que su zona toca el cuerpo del rival

	# 2) Golpe en preparación: se queda quieto (así el jugador puede esquivarlo o cubrirse)
	if ia_preparando > 0.0:
		ia_preparando -= delta
		if not ia_carga_aviso:
			mirar_hacia(blanco_ia)
		if ia_preparando <= 0.0:
			if ia_carga_aviso:
				ia_carga_aviso = false
				ia_carga = 0.8
				ia_carga_espera = 6.0
				ia_carga_tocados = []
			else:
				soltar_golpe(p, en_contacto)
		return

	# 3) Peligro
	if ia_retirada <= 0.0:
		if fraccion <= float(p["retirada_vida"]) and ia_retirada_espera <= 0.0 and not cerca.is_empty():
			# Muy herido: se retira unos segundos hacia sus compañeros
			ia_retirada = randf_range(2.0, 3.0)
			ia_retirada_espera = ia_retirada + ESPERA_RETIRADA
		elif bool(p["reposicion"]) and cerca.size() >= 2 and ia_reposicion_espera <= 0.0:
			# Rodeado por varios rivales: se aparta un momento para no recibir golpes de todos
			ia_retirada = randf_range(0.8, 1.2)
			ia_reposicion_espera = ia_retirada + ESPERA_REPOSICION
	if ia_retirada > 0.0:
		var amenazas: Array = cerca
		if amenazas.is_empty():
			amenazas = [blanco_ia]
		moverse_ia(direccion_retirada(amenazas), 1.05, delta, false)
		# Si no tiene por dónde huir y lo tocan, se defiende a golpes
		if acorralado() and enfriamiento_restante <= 0.0 and not en_contacto.is_empty():
			atacar(elegir_victima(en_contacto))
			ia_pausa = float(p["pausa"])
		return
	if bool(p["guardia"]) and ia_guardia <= 0.0 and ia_guardia_espera <= 0.0 and fraccion <= 0.6 \
			and not cerca.is_empty() and enfriamiento_restante > 0.5:
		# Herido y esperando su turno de golpear: levanta la guardia un momento
		ia_guardia = 1.3
		ia_guardia_espera = ia_guardia + ESPERA_GUARDIA
		defendiendo = true
	if ia_guardia > 0.0:
		mirar_hacia(blanco_ia)
		return

	# 4) ¿Golpear? (la zona debe tocar a un rival, el enfriamiento debe haber pasado y no debe estar en su pausa)
	var peligro: float = float(p.get("dist_peligro", 0.0))
	var muy_cerca: bool = a_distancia and dist < peligro and ia_aliento > 0.2   # prefiere retroceder antes que disparar a quemarropa
	if p.has("carga") and ia_carga_espera <= 0.0 and dist > 140.0 and dist < 480.0:
		# Aviso de embestida: la dirección queda fijada, se puede esquivar apartándose
		ia_carga_aviso = true
		ia_carga_dir = al_blanco.normalized()
		ia_preparacion_total = 0.65
		ia_preparando = 0.65
		mirar_hacia(blanco_ia)
		return
	if enfriamiento_restante <= 0.0 and ia_pausa <= 0.0 and not defendiendo and not en_contacto.is_empty() and not muy_cerca:
		var v = elegir_victima(en_contacto)
		if v != null:
			ia_victima = v
			ia_preparacion_total = float(p["preparacion"]) + (0.12 if v.defendiendo else 0.0)
			ia_preparando = ia_preparacion_total
			mirar_hacia(v)
			return

	# 5) Movimiento
	var velocidad_busqueda: float = 1.0 if ia_detectado else 0.55       # sin ver a nadie avanza con cautela
	if not a_distancia:
		# --- Cuerpo a cuerpo ---
		var ideal: float = rango - 14.0
		if p.has("punta") and dist < rango - 40.0 and ia_aliento > 0.2:
			ia_aliento = maxf(0.0, ia_aliento - delta)
			moverse_ia(atras, 0.9, delta)                  # recupera la distancia de su lanza
			return
		if p.has("punta"):
			ia_aliento = minf(ALIENTO_DISPARADOR, ia_aliento + delta * 0.5)
		if ia_pausa > 0.0:
			# Acaba de golpear: retrocede un poco y rodea (así no recibe golpes seguidos)
			moverse_ia(atras * float(p["retro"]) + lado * 0.7, 0.8, delta)
		elif dist > rango - 8.0:
			var meta: Vector2 = punto_ataque(ideal)
			moverse_ia((meta - position).normalized(), velocidad_busqueda, delta)
		else:
			# Ya a distancia de golpe: rodea despacio sin salir de su alcance
			var ajuste: Vector2 = -atras * clampf((dist - ideal) / 20.0, -1.0, 1.0)
			moverse_ia(ajuste + lado * float(p["rodeo"]), 0.5, delta)
	else:
		# --- A distancia (arcabuceros) ---
		var demasiado_cerca: bool = dist < peligro
		if (demasiado_cerca or ia_pausa > 0.0) and ia_aliento > 0.0 and dist < rango * 0.85:
			# Se aleja para mantener la distancia, pero solo un rato: si lo acosan, se planta y dispara
			ia_aliento = maxf(0.0, ia_aliento - delta)
			moverse_ia(atras * float(p["retro"]) + lado * 0.4, 1.0, delta)
		else:
			if not demasiado_cerca:
				ia_aliento = minf(ALIENTO_DISPARADOR, ia_aliento + delta * 0.5)
			if dist > rango - 10.0:
				moverse_ia(-atras, velocidad_busqueda, delta)           # acercarse hasta tener alcance
			else:
				moverse_ia(lado * float(p["rodeo"]), 0.4, delta)        # se mueve de lado: no es un blanco quieto


func soltar_golpe(p: Dictionary, en_contacto: Array) -> void:
	# Termina el aviso: golpea si el objetivo sigue a su alcance; si se apartó, falla y se recupera antes
	var v = ia_victima
	if v != null and is_instance_valid(v) and v.vivo and en_contacto.has(v):
		atacar(v)
		ia_pausa = float(p["pausa"]) * randf_range(0.8, 1.25)
	else:
		enfriamiento_restante = 0.5
		ia_pausa = 0.3
	ia_victima = null


func avanzar_carga(delta: float) -> void:
	ia_carga = maxf(0.0, ia_carga - delta)
	mover(ia_carga_dir, velocidad * 4.5 * delta)
	if efectos != null and Engine.get_physics_frames() % 4 == 0:
		efectos.chispas(position, Color(0.75, 0.65, 0.5), 4, 90.0, 0.4)
	for h in rivales:
		if h.vivo and not ia_carga_tocados.has(h) and position.distance_to(h.position) < 62.0:
			ia_carga_tocados.append(h)
			var base_min := dano_min
			var base_max := dano_max
			dano_min = int(base_min * 1.5)
			dano_max = int(base_max * 1.5)
			atacar(h)                      # mismo sistema de daño (defensa incluida)
			dano_min = base_min
			dano_max = base_max
			h.empujar(ia_carga_dir * 420.0)


# ---------------------------------------------------------------------
#  Poderes especiales de los guerreros aliados (Z, X, C desde main.gd)
# ---------------------------------------------------------------------

func activar_poder(blanco = null) -> String:
	# Devuelve "" si se activó, o el motivo por el que no se pudo
	var d: Dictionary = PODERES[nombre]
	if not vivo or not en_combate:
		return "%s no puede usar su poder ahora." % nombre
	if poder_recarga > 0.0:
		return "%s en recarga (%.1f s)." % [d["nombre"], poder_recarga]
	poder_presas = enemigos_en_area(float(d["radio"])) if d.has("radio") else []
	if d.has("radio") and poder_presas.is_empty():
		return "%s: no hay enemigos al alcance de %s." % [d["nombre"], nombre]
	if nombre == "Waman":
		poder_blanco = blanco if blanco != null and blanco.vivo else mas_cercano(rivales)
		if poder_blanco == null:
			return "No quedan enemigos."
		veloz_restante = d["duracion"]
	else:
		poder_blanco = mas_cercano(poder_presas)
	mirar_hacia(poder_blanco)
	poder_recarga = d["recarga"]
	poder_t = 0.0
	poder_paso = 0
	golpe = 1.0
	animar("saltar", 0.7)
	if efectos != null:
		efectos.anillo(position, 110.0, ORO, 0.6, 6.0, 12.0)
		efectos.chispas(position + Vector2(0, -60), ORO, 24, 220.0, 0.8, -140.0)
		var sobre: Vector2 = position + Vector2(0, -200)
		if nombre == "Waman":
			efectos.espiritu("halcon", [[0.0, position + Vector2(0, -90)], [0.4, sobre + Vector2(-direccion * 120.0, -90)],
				[0.9, [poder_blanco, Vector2(0, -60)]], [1.5, [poder_blanco, Vector2(direccion * 300.0, -280)]]], 1.25)
		elif nombre == "Kuntur":
			var centro := Vector2.ZERO
			for r in poder_presas:
				centro += r.position / float(poder_presas.size())
			efectos.espiritu("condor", [[0.0, position + Vector2(0, -90)], [0.4, sobre], [0.9, sobre + Vector2(-direccion * 90.0, -90)],
				[1.35, centro + Vector2(0, -60)], [1.9, centro + Vector2(direccion * 380.0, -300)]], 1.7)
	return ""


func enemigos_en_area(radio: float) -> Array:
	var lista = []
	for r in rivales:
		if r.vivo and en_elipse(r.position, radio):
			lista.append(r)
	return lista


func actualizar_poder(delta: float) -> void:
	poder_recarga = maxf(0.0, poder_recarga - delta)
	veloz_restante = maxf(0.0, veloz_restante - delta)
	if poder_t < 0.0:
		return
	var d: Dictionary = PODERES[nombre]
	poder_t += delta
	if poder_paso < d["golpes"].size() and poder_t >= d["golpes"][poder_paso]:
		poder_paso += 1
		impacto_poder(d)
	if poder_t >= d["dura"]:
		poder_t = -1.0


func impacto_poder(d: Dictionary) -> void:
	var viento: bool = nombre == "Kuntur" and poder_paso == 1
	var objetivos: Array = poder_presas
	if nombre == "Waman":
		if not poder_blanco.vivo:
			poder_blanco = mas_cercano(rivales)
		objetivos = [] if poder_blanco == null else [poder_blanco]
	var cantidad := 0
	var total := 0
	golpe_especial = true
	for r in objetivos:
		if not r.vivo:
			continue
		var dano := int(randi_range(d["viento_min" if viento else "dano_min"], d["viento_max" if viento else "dano_max"]) * multiplicador_dano())
		var real: int = r.recibir_dano(dano)
		golpeo.emit(self, r, real, false)
		cantidad += 1
		total += real
		if r.vivo:
			var lejos: Vector2 = (r.position - position).normalized()
			if lejos == Vector2.ZERO:
				lejos = Vector2(direccion, 0)
			r.empujar(lejos * (560.0 if viento else 260.0))
			r.aturdir(0.6)
		if efectos != null:
			efectos.chispas(r.position + Vector2(0, -60), ORO, 18, 300.0, 0.6)
			efectos.anillo(r.position, 75.0, ORO, 0.45, 6.0, 10.0)
			if nombre == "Puma":
				efectos.zarpazo(r.position + Vector2(0, -62), ORO)
			else:
				efectos.plumas(r.position + Vector2(0, -80), ORO, 14)
	golpe_especial = false
	if efectos != null:
		if viento:
			efectos.viento(position + Vector2(0, -40), float(d["radio"]) + 80.0)
			efectos.anillo(position, float(d["radio"]), Color(0.85, 1.0, 1.0), 0.6, 7.0, 20.0)
			efectos.plumas(position + Vector2(0, -90), ORO, 24)
		elif nombre == "Puma":
			efectos.anillo(position, float(d["radio"]), ORO, 0.55, 9.0, 20.0)
		elif nombre == "Waman" and cantidad > 0:
			efectos.viento(objetivos[0].position + Vector2(0, -50), 130.0)
	poder_impacto.emit(self, cantidad, total)


func dibujar_puma() -> void:
	# Enorme puma de energía detrás del guerrero: aparece, se agazapa y salta hacia delante
	var aparece: float = clampf(poder_t / 0.35, 0.0, 1.0)
	var salto: float = clampf((poder_t - 0.4) / 0.35, 0.0, 1.0)
	var alfa: float = aparece * clampf((1.3 - poder_t) / 0.35, 0.0, 1.0)
	var pos := Vector2(direccion * lerpf(-60.0, 130.0, salto), -95.0 - sin(salto * PI) * 70.0)
	var tam: float = lerpf(0.5, 1.45, aparece) + 0.25 * salto
	for capa in [[1.14, 0.25], [1.0, 0.8]]:
		var c := Color(ORO.r, ORO.g, ORO.b, alfa * capa[1])
		var luz := Color(1.0, 0.97, 0.75, alfa * capa[1])
		draw_set_transform(pos, 0.0, Vector2(direccion, 1.0) * tam * capa[0])
		draw_polyline(PackedVector2Array([Vector2(-55, -5), Vector2(-90, -15), Vector2(-102, -45), Vector2(-88, -68)]), c, 11.0)
		draw_colored_polygon(PackedVector2Array([Vector2(-62, -18), Vector2(-20, -34), Vector2(34, -38), Vector2(56, -10), Vector2(30, 18), Vector2(-25, 14), Vector2(-58, 22)]), c)
		draw_circle(Vector2(58, -34), 27.0, c)
		for x in [40.0, 66.0]:
			draw_colored_polygon(PackedVector2Array([Vector2(x, -54), Vector2(x + 6, -76), Vector2(x + 16, -52)]), c)
		draw_colored_polygon(PackedVector2Array([Vector2(68, -26), Vector2(94, -30), Vector2(78, -18)]), c)
		draw_colored_polygon(PackedVector2Array([Vector2(68, -16), Vector2(90, -2), Vector2(62, -8)]), c)
		for pata in [[Vector2(-45, 8), Vector2(-62, 56)], [Vector2(25, 6), Vector2(62 + 22 * salto, 46 - 44 * salto)], [Vector2(40, -4), Vector2(92 + 22 * salto, 20 - 44 * salto)]]:
			draw_line(pata[0], pata[1], c, 17.0)
			for i in range(3):
				draw_line(pata[1], pata[1] + Vector2(15, -6 + i * 7), luz, 3.0)
		draw_circle(Vector2(67, -40), 5.0, luz)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func blanco_ia_valido() -> bool:
	return blanco_ia != null and is_instance_valid(blanco_ia) and blanco_ia.vivo


func elegir_blanco(p: Dictionary):
	# Detección + selección estratégica entre Rumiñahui y los guerreros aliados.
	# Puntaje bajo = mejor objetivo. Suma: distancia, menos bonus por herido, menos bonus
	# por ser Rumiñahui (protagonista), más castigo si se cubre o si ya lo atacan otros enemigos.
	var radio_deteccion: float = float(p["deteccion"])
	if ia_alerta > 0.0:
		radio_deteccion = INF
	var mejor = null
	var mejor_puntaje: float = INF
	for h in rivales:
		if not h.vivo:
			continue
		var d: float = position.distance_to(h.position)
		if d > radio_deteccion:
			continue
		var puntaje: float = d
		puntaje -= (1.0 - float(h.vida) / float(h.vida_max)) * float(p["peso_debil"])
		if h.es_jugador:
			puntaje -= float(p["peso_rumi"])
		if h.defendiendo:
			puntaje += 45.0                    # cubierto: no vale la pena golpearlo ahora
		var otros: int = 0
		for e in aliados:
			if e != self and e.vivo and e.blanco_ia == h:
				otros += 1
		puntaje += float(otros) * float(p["peso_saturacion"])
		if h == blanco_ia:
			puntaje -= 35.0                    # no cambiar de idea a cada rato
		if puntaje < mejor_puntaje:
			mejor_puntaje = puntaje
			mejor = h
	ia_detectado = mejor != null
	if mejor == null:
		mejor = mas_cercano(rivales)           # no ve a nadie: avanza con cautela hacia el más cercano
	return mejor


func elegir_victima(lista: Array):
	# De los rivales que toca su zona: su objetivo si está ahí, si no el más herido
	if lista.has(blanco_ia):
		return blanco_ia
	var mejor = null
	var menor: int = 1000000
	for h in lista:
		if h.vivo and h.vida < menor:
			menor = h.vida
			mejor = h
	return mejor


func rivales_a_menos_de(distancia: float) -> Array:
	var lista = []
	for h in rivales:
		if h.vivo and position.distance_to(h.position) < distancia:
			lista.append(h)
	return lista


func es_a_distancia() -> bool:
	return bool(PERFILES.get(perfil, PERFILES["tanque"])["distancia"])


func acorralado() -> bool:
	return position.x >= LIMITE_DER - 35.0 or position.x <= LIMITE_IZQ + 35.0


func punto_seguro() -> Vector2:
	# Adonde se retira: junto al compañero enemigo más cercano que esté sano; si no hay, al borde derecho
	var mejor = null
	var menor: float = INF
	for e in aliados:
		if e != self and e.vivo and e.ia_retirada <= 0.0 and float(e.vida) / float(e.vida_max) > 0.4:
			var d: float = position.distance_squared_to(e.position)
			if d < menor:
				menor = d
				mejor = e
	if mejor != null:
		return mejor.position + Vector2(50.0, 0.0)
	return Vector2(LIMITE_DER, position.y)


func direccion_retirada(amenazas: Array) -> Vector2:
	# Se aleja de quienes lo amenazan, inclinándose hacia su punto seguro
	var lejos := Vector2.ZERO
	for h in amenazas:
		var d: Vector2 = position - h.position
		if d.length() < 1.0:
			d = Vector2(1.0, 0.0)
		lejos += d.normalized()
	var dir := Vector2(1.0, 0.0)
	if lejos.length() > 0.01:
		dir = lejos.normalized()
	var seguro: Vector2 = punto_seguro() - position
	if seguro.length() > 20.0:
		dir = (dir + seguro.normalized() * 0.6).normalized()
	return dir


func punto_ataque(ideal: float) -> Vector2:
	# Cuando varios enemigos cuerpo a cuerpo van por el mismo rival, cada uno elige un punto distinto
	# a su alrededor (en abanico): así no se amontonan ni se tapan el paso.
	var grupo = []
	var centro := Vector2.ZERO
	for e in aliados:
		if e.vivo and e.blanco_ia == blanco_ia and not e.es_a_distancia():
			grupo.append(e)
			centro += e.position
	if not grupo.has(self) or grupo.size() < 2:
		var hacia: Vector2 = position - blanco_ia.position
		if hacia.length() < 1.0:
			hacia = Vector2(1.0, 0.0)
		return limitar_punto(blanco_ia.position + hacia.normalized() * ideal)
	centro /= float(grupo.size())
	var vector: Vector2 = centro - blanco_ia.position
	var base: float = vector.angle() if vector.length() > 1.0 else 0.0
	var lista = []
	for e in grupo:
		lista.append([angle_difference(base, (e.position - blanco_ia.position).angle()), e])
	lista.sort_custom(func(a, b): return a[0] < b[0])
	var k: int = 0
	for i in range(lista.size()):
		if lista[i][1] == self:
			k = i
	var ang: float = base + (float(k) - float(lista.size() - 1) * 0.5) * 0.95
	return limitar_punto(blanco_ia.position + Vector2.from_angle(ang) * ideal)


func limitar_punto(punto: Vector2) -> Vector2:
	return Vector2(clampf(punto.x, LIMITE_IZQ, LIMITE_DER), clampf(punto.y, LIMITE_ARRIBA, LIMITE_ABAJO))


func separacion_enemiga() -> Vector2:
	# Empuja suavemente para alejarse de los compañeros demasiado cerca (evita amontonarse)
	var suma := Vector2.ZERO
	for e in aliados:
		if e == self or not e.vivo:
			continue
		var d: Vector2 = position - e.position
		var largo: float = d.length()
		if largo < SEPARACION_ENEMIGA:
			if largo < 0.5:
				d = Vector2(randf() - 0.5, randf() - 0.5)
				largo = maxf(d.length(), 0.01)
			suma += d / largo * (1.0 - largo / SEPARACION_ENEMIGA)
	return suma


func corregir_bordes(dir: Vector2) -> Vector2:
	# No empuja contra los bordes del campo: si choca, anula ese movimiento y cambia de lado al rodear
	var bloqueado := false
	if (position.x <= LIMITE_IZQ + 2.0 and dir.x < 0.0) or (position.x >= LIMITE_DER - 2.0 and dir.x > 0.0):
		dir.x = 0.0
		bloqueado = true
	if (position.y <= LIMITE_ARRIBA + 2.0 and dir.y < 0.0) or (position.y >= LIMITE_ABAJO - 2.0 and dir.y > 0.0):
		dir.y = 0.0
		bloqueado = true
	if bloqueado and ia_orbita_bloqueo <= 0.0:
		ia_orbita = -ia_orbita
		ia_orbita_bloqueo = 0.6
	return dir


func moverse_ia(dir: Vector2, mult: float, delta: float, mirando: bool = true) -> void:
	# Mueve al enemigo: dirección deseada + separación de sus compañeros. Con mirando=true sigue
	# mirando a su objetivo aunque camine hacia atrás.
	dir = corregir_bordes(dir.limit_length(1.0))
	dir += separacion_enemiga() * 1.2
	dir = dir.limit_length(1.0)
	if dir.length() < 0.05:
		return
	mover(dir.normalized(), velocidad * mult * delta)
	if mirando and blanco_ia != null:
		mirar_hacia(blanco_ia)


# ---------------------------------------------------------------------
#  Control manual del escuadrón (guerreros aliados)
#  main.gd da las órdenes con dar_orden(); aquí se obedecen.
#  Reutiliza mover(), atacar(), objetivos_en_contacto() y separarse_de_aliados().
# ---------------------------------------------------------------------

func es_escuadron() -> bool:
	return es_heroe and not es_jugador


func dar_orden(nueva: int, blanco = null) -> void:
	if nueva == ORDEN_REAGRUPAR and vivo:
		animar("saltar", 0.45)     # saltito al recibir la orden (solo visual)
	if nueva != ORDEN_ATACAR:
		atacando_comando = false   # una orden nueva cancela el ataque pendiente
	# Cambia la orden. Con ORDEN_ATACAR hay que indicar el enemigo.
	if nueva == ORDEN_ATACAR:
		if orden != ORDEN_ATACAR:
			orden_base = ORDEN_DEFENDER if orden == ORDEN_DEFENDER else ORDEN_SEGUIR
		objetivo_orden = blanco
	else:
		orden_base = ORDEN_DEFENDER if nueva == ORDEN_DEFENDER else ORDEN_SEGUIR
		objetivo_orden = null
	if nueva == ORDEN_DEFENDER:
		punto_defensa = position             # defiende el sitio donde estaba al recibir la orden
	orden = nueva
	defendiendo = (nueva == ORDEN_DEFENDER)   # al defender levanta la guardia (misma mecánica que ESPACIO)
	tiene_destino = false


func objetivo_valido() -> bool:
	return objetivo_orden != null and is_instance_valid(objetivo_orden) and objetivo_orden.vivo


func buscar_jugador():
	for h in aliados:
		if h.es_jugador:
			return h
	return null


func mover_escuadron(delta: float, en_contacto: Array) -> void:
	# Si el enemigo asignado ya cayó, la orden de ataque termina y vuelve a la orden anterior
	if orden == ORDEN_ATACAR and not objetivo_valido():
		atacando_comando = false
		objetivo_orden = null
		orden = orden_base
		defendiendo = (orden == ORDEN_DEFENDER)
		orden_finalizada.emit(self, "objetivo")

	var rumi = buscar_jugador()
	if orden == ORDEN_SEGUIR and rumi != null:
		actualizar_lado_formacion(rumi)
		var meta = punto_formacion(rumi)
		var mult = VEL_TROTE if position.distance_to(meta) > DISTANCIA_TROTE else 1.0
		if not ir_hacia(meta, mult, delta):
			mirar_enemigo_cercano()           # en su sitio: vigila al enemigo, pero NO ataca
	elif orden == ORDEN_DEFENDER:
		if not ir_hacia(punto_defensa, 1.0, delta):   # si algo lo desplaza, regresa a su puesto
			mirar_enemigo_cercano()
	elif orden == ORDEN_REAGRUPAR and rumi != null:
		actualizar_lado_formacion(rumi)
		var meta_r = punto_formacion(rumi)
		if position.distance_to(meta_r) <= 12.0:
			orden = ORDEN_SEGUIR              # ya está junto a Rumiñahui: sigue en formación
			orden_base = ORDEN_SEGUIR
			orden_finalizada.emit(self, "reagrupado")
		else:
			ir_hacia(meta_r, VEL_REAGRUPAR, delta)
	elif orden == ORDEN_ATACAR:
		if en_contacto.has(objetivo_orden):
			mirar_hacia(objetivo_orden)       # ya lo toca: se queda y golpea (lo hace _physics_process)
		else:
			var estilo: Dictionary = ESTILO_ATAQUE.get(nombre, {})
			ir_hacia(punto_asedio(objetivo_orden), float(estilo.get("velocidad", 1.0)), delta)


func ir_hacia(meta: Vector2, mult: float, delta: float) -> bool:
	# Camina hacia la meta sin pasarse. Devuelve false si ya está en ella.
	var falta = meta - position
	var dist = falta.length()
	if dist < 5.0:
		return false
	if veloz_restante > 0.0:
		mult *= float(PODERES["Waman"]["velocidad"])
	mover(falta / dist, minf(dist, velocidad * mult * delta))
	return true


func mirar_hacia(otro) -> void:
	if otro.position.x > position.x + 4.0:
		direccion = 1
	elif otro.position.x < position.x - 4.0:
		direccion = -1


func mirar_enemigo_cercano() -> void:
	var e = mas_cercano(rivales)
	if e != null:
		mirar_hacia(e)


func actualizar_lado_formacion(rumi) -> void:
	# El escuadrón se coloca detrás de Rumiñahui según hacia dónde camina (no cambia de lado cuando él se detiene)
	if rumi.velocidad_actual.length() > 40.0:
		lado_formacion = -rumi.direccion


func punto_formacion(rumi) -> Vector2:
	# Sitio propio de cada guerrero en la formación (cuña detrás de Rumiñahui). Nunca coincide con el de otro.
	var desfase: Vector2 = FORMACION[indice_formacion % FORMACION.size()]
	# Si detrás de Rumiñahui no cabe la formación entera (borde del mapa), TODO el escuadrón pasa al otro lado
	var lado = lado_formacion
	var x_lejano = rumi.position.x + lado * 135.0
	if x_lejano < LIMITE_IZQ or x_lejano > LIMITE_DER:
		lado = -lado
	var x = rumi.position.x + lado * desfase.x
	var cy = clampf(rumi.position.y, LIMITE_ARRIBA + 42.0, LIMITE_ABAJO - 42.0)
	return Vector2(clampf(x, LIMITE_IZQ, LIMITE_DER), cy + desfase.y)


func punto_asedio(blanco) -> Vector2:
	# Cuando varios guerreros atacan al mismo enemigo, cada uno elige un punto distinto de su alrededor
	# (repartidos en abanico), así no se apilan en el mismo sitio ni se bloquean el paso.
	var atacantes = []
	var centro = Vector2.ZERO
	for h in aliados:
		if h.es_escuadron() and h.vivo and h.orden == ORDEN_ATACAR and h.objetivo_orden == blanco:
			atacantes.append(h)
			centro += h.position
	if not atacantes.has(self):
		return blanco.position
	centro /= float(atacantes.size())
	var hacia = centro - blanco.position
	var base = hacia.angle() if hacia.length() > 1.0 else PI
	# Se ordenan según el lado desde el que vienen, para que no se crucen entre ellos
	var lista = []
	for h in atacantes:
		lista.append([angle_difference(base, (h.position - blanco.position).angle()), h])
	lista.sort_custom(func(a, b): return a[0] < b[0])
	var k = 0
	for i in range(lista.size()):
		if lista[i][1] == self:
			k = i
	var ang = base + (float(k) - (lista.size() - 1) * 0.5) * ANGULO_ASEDIO
	var punto = blanco.position + Vector2.from_angle(ang) * RADIO_ASEDIO
	return Vector2(clampf(punto.x, LIMITE_IZQ, LIMITE_DER), clampf(punto.y, LIMITE_ARRIBA, LIMITE_ABAJO))


func atacantes_sobre_mi() -> int:
	# Cuántos guerreros aliados tienen ordenado atacarme (para dibujar la marca de objetivo)
	var n = 0
	for r in rivales:
		if r.vivo and r.es_escuadron() and r.orden == ORDEN_ATACAR and r.objetivo_orden == self:
			n += 1
	return n


func contiene_punto(punto: Vector2) -> bool:
	# ¿Hizo clic el jugador sobre este personaje? (rectángulo que cubre el cuerpo dibujado)
	return Rect2(global_position.x - 36.0, global_position.y - 150.0, 72.0, 160.0).has_point(punto)


func mover(hacia: Vector2, distancia: float) -> void:
	position += hacia * distancia
	distancia_paso += distancia
	if distancia_paso >= (46.0 if es_jugador else 70.0):
		distancia_paso = 0.0
		AudioManager.paso(global_position, tipo, es_jugador)
	limitar_posicion()
	moviendose = true
	if hacia.x > 0.1:
		direccion = 1
	elif hacia.x < -0.1:
		direccion = -1


func limitar_posicion() -> void:
	position.x = clampf(position.x, LIMITE_IZQ, LIMITE_DER)
	position.y = clampf(position.y, LIMITE_ARRIBA, LIMITE_ABAJO)


func separarse_de_aliados(delta: float) -> void:
	# Para que los compañeros no se encimen
	# (el escuadrón se separa con más margen y más fuerza, para no amontonarse al seguir, defender o atacar)
	var radio = 58.0 if es_escuadron() else (64.0 if not es_heroe else 50.0)
	var fuerza = 140.0 if es_escuadron() else (120.0 if not es_heroe else 70.0)
	for otro in aliados:
		if otro == self or not otro.vivo:
			continue
		var d = position - otro.position
		if d.length() < radio:
			if d.length() < 0.5:
				d = Vector2(randf() - 0.5, randf() - 0.5)
			position += d.normalized() * fuerza * delta
			limitar_posicion()


func mas_cercano(lista: Array):
	var mejor = null
	var mejor_distancia = INF
	for otro in lista:
		if otro.vivo:
			var d = position.distance_squared_to(otro.position)
			if d < mejor_distancia:
				mejor_distancia = d
				mejor = otro
	return mejor


func atacar(victima) -> void:
	enfriamiento_restante = enfriamiento * (0.8 if espiritu_restante > 0.0 else 1.0)
	golpe = 1.0
	var estilo: Dictionary = ESTILO_ATAQUE.get(nombre, {}) if es_heroe else {}   # solo los héroes tienen estilo propio
	animar("atacar", float(estilo.get("anim", 0.4)))
	if victima.position.x > position.x:
		direccion = 1
	else:
		direccion = -1
	var dano = randi_range(dano_min, dano_max)
	var critico = randf() < float(estilo.get("critico", 0.15))   # probabilidad de golpe crítico (15 % por defecto)
	if critico:
		dano = int(dano * 1.5)
	dano = int(dano * multiplicador_dano() * float(estilo.get("mult", 1.0)))

	# Combo de Rumiñahui: el 3.er golpe seguido es un golpe final más fuerte
	golpe_final = false
	if es_jugador:
		combo += 1
		combo_tiempo = 2.2
		energia = minf(energia_max, energia + ENERGIA_POR_GOLPE)
		if combo >= 3:
			combo = 0
			golpe_final = true
			dano = int(dano * 1.35)
			energia = minf(energia_max, energia + ENERGIA_POR_GOLPE)

	var real = victima.recibir_dano(dano)
	# El enemigo reacciona al golpe: retrocede y, con el golpe de Puma, se tambalea
	if victima.vivo:
		if estilo.has("empuje"):
			victima.empujar(Vector2(float(direccion) * float(estilo["empuje"]), 0.0))
		if estilo.has("aturde"):
			victima.aturdir(float(estilo["aturde"]))
	if efectos != null:
		var punto = victima.position + Vector2(0, -62)
		if es_jugador:
			efectos.arco(position + Vector2(direccion * 30.0, -70.0), direccion, Color(1.0, 0.85, 0.3))
			efectos.chispas(punto, Color(1.0, 0.85, 0.3), 14 if golpe_final else 7, 260.0)
			if golpe_final:
				efectos.anillo(victima.position, 80.0, Color(1.0, 0.8, 0.3), 0.4, 6.0, 10.0)
		elif es_heroe:
			efectos.chispas(punto, Color(1.0, 0.75, 0.5), 5, 190.0)
			if nombre == "Waman":
				efectos.chispas(punto, Color(0.5, 0.9, 1.0), 6, 260.0)           # golpe preciso
			elif nombre == "Puma":
				efectos.anillo(victima.position, 65.0, Color(1.0, 0.6, 0.3), 0.35, 6.0, 10.0)   # golpe potente
			elif nombre == "Kuntur":
				efectos.arco(position + Vector2(direccion * 30.0, -70.0), direccion, Color(0.75, 0.95, 0.6), 0.16)   # tajo ágil
		else:
			efectos.chispas(punto, Color(0.85, 0.9, 1.0), 5, 190.0)
	golpeo.emit(self, victima, real, critico)
	golpe_final = false


func recibir_dano(cantidad: int) -> int:
	if fortaleza_restante > 0.0:
		cantidad = maxi(1, int(cantidad * 0.7))   # Grito de Guerra: recibe 30 % menos de daño
	if defendiendo:
		cantidad = maxi(1, int(cantidad * 0.4))   # defender reduce el daño 60 %
	vida = maxi(0, vida - cantidad)
	if not es_heroe:
		for e in aliados:           # si hieren a un enemigo, todos se ponen en alerta
			if e.vivo:
				e.ia_alerta = ENEMIGOS_ALERTA
	if accion_resto <= 0.0:
		animar("herido", 0.3)
	# Destello rojo al recibir un golpe
	modulate = Color(1, 0.35, 0.35, 1)
	var tween = create_tween()
	if vida <= 0:
		vivo = false
		defendiendo = false
		hitbox.set_deferred("monitorable", false)   # ya no se le puede golpear
		var espera := 0.0 if cuadros.is_empty() else 1.2   # deja ver la animación de derrota
		tween.tween_property(self, "modulate", Color(1, 0.35, 0.35, 0.0), 0.8).set_delay(espera)
		murio.emit(self)
	else:
		tween.tween_property(self, "modulate", Color(1, 1, 1, 1), 0.35)
	return cantidad


func curar(cantidad: int) -> int:
	var antes = vida
	vida = mini(vida + cantidad, vida_max)
	# Destello verde al curarse
	modulate = Color(0.5, 1, 0.6, 1)
	var tween = create_tween()
	tween.tween_property(self, "modulate", Color(1, 1, 1, 1), 0.5)
	return vida - antes


# ---------------------------------------------------------------------
#  Dibujo
# ---------------------------------------------------------------------

func _draw() -> void:
	# Sombra en el suelo
	var sombra = PackedVector2Array()
	for i in range(20):
		var ang = TAU * float(i) / 20.0
		sombra.append(Vector2(cos(ang) * 30.0, sin(ang) * 8.0))
	draw_colored_polygon(sombra, Color(0, 0, 0, 0.3))

	dibujar_efectos_atras()

	if not cuadros.is_empty():
		dibujar_sprite()
	elif tipo == "rumi":
		dibujar_inca(true)
	elif tipo == "inca":
		dibujar_inca(false)
	elif tipo == "soldado":
		dibujar_espanol(false)
	else:
		dibujar_espanol(true)

	dibujar_efectos_frente()
	dibujar_barra_y_nombre()


# --- Efectos de estado: auras, escudo y banderas de ánimo ---

func dibujar_efectos_atras() -> void:
	if nombre == "Puma" and vivo and poder_t >= 0.0:
		dibujar_puma()
	if veloz_restante > 0.0 and vivo:
		for i in range(5):        # estelas de viento de Waman
			var yv := -20.0 - i * 24.0
			var xv := -direccion * (30.0 + fmod(tiempo * 140.0 + i * 31.0, 50.0))
			draw_line(Vector2(xv, yv), Vector2(xv - direccion * 28.0, yv), Color(1.0, 0.9, 0.5, 0.75), 3.0)
	# Suelo: halo dorado que marca a Rumiñahui y anillo naranja del Grito de Guerra
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, RATIO_Y))
	if es_jugador and vivo:
		var pulso = 0.5 + 0.5 * sin(tiempo * 3.0)
		draw_circle(Vector2.ZERO, 48.0 + pulso * 4.0, Color(0.98, 0.82, 0.3, 0.10 + 0.05 * pulso))
		draw_arc(Vector2.ZERO, 48.0 + pulso * 4.0, 0.0, TAU, 40, Color(0.98, 0.82, 0.3, 0.55), 2.0)
	if fortaleza_restante > 0.0:
		var p = 0.5 + 0.5 * sin(tiempo * 7.0)
		draw_arc(Vector2.ZERO, 56.0 + p * 5.0, 0.0, TAU, 40, Color(1.0, 0.5, 0.2, 0.55 + 0.3 * p), 3.0)
	# Escuadrón: anillo celeste bajo los guerreros seleccionados (reciben las órdenes)
	if es_escuadron() and vivo and seleccionado:
		var ps = 0.5 + 0.5 * sin(tiempo * 5.0)
		draw_circle(Vector2.ZERO, 40.0, Color(0.55, 0.95, 1.0, 0.10 + 0.05 * ps))
		draw_arc(Vector2.ZERO, 40.0 + ps * 2.0, 0.0, TAU, 40, Color(0.55, 0.95, 1.0, 0.95), 3.0)
	# Enemigo señalado como objetivo: retícula roja que gira bajo sus pies
	if not es_heroe and vivo and atacantes_sobre_mi() > 0:
		var pm = 0.5 + 0.5 * sin(tiempo * 8.0)
		var rm = 50.0 + pm * 4.0
		draw_circle(Vector2.ZERO, rm, Color(1.0, 0.25, 0.2, 0.12))
		draw_arc(Vector2.ZERO, rm, 0.0, TAU, 40, Color(1.0, 0.3, 0.25, 0.95), 3.0)
		for i in range(4):
			var am = tiempo * 1.6 + i * PI / 2.0
			var dir_m = Vector2(cos(am), sin(am))
			draw_line(dir_m * (rm - 9.0), dir_m * (rm + 9.0), Color(1.0, 0.3, 0.25), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Línea punteada desde el guerrero hasta el enemigo que tiene ordenado atacar
	if es_escuadron() and vivo and orden == ORDEN_ATACAR and objetivo_valido():
		draw_dashed_line(Vector2.ZERO, objetivo_orden.position - position, Color(1.0, 0.35, 0.25, 0.6), 2.0, 8.0)
	# Espíritu de los Andes: aura dorada con chispas que suben
	if espiritu_restante > 0.0:
		var ap = 0.5 + 0.5 * sin(tiempo * 8.0)
		draw_circle(Vector2(0, -62), 68.0 + ap * 6.0, Color(0.98, 0.82, 0.3, 0.14 + 0.06 * ap))
		for i in range(7):
			var altura = fmod(tiempo * 70.0 + i * 21.0, 140.0)
			var x = sin(tiempo * 2.4 + i * 1.7) * 34.0
			draw_circle(Vector2(x, -altura), 3.0, Color(1.0, 0.9, 0.4, 1.0 - altura / 140.0))


func dibujar_efectos_frente() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Burbuja azul al defenderse
	if defendiendo:
		var pb = 0.5 + 0.5 * sin(tiempo * 10.0)
		draw_circle(Vector2(0, -62), 64.0, Color(0.3, 0.6, 1.0, 0.14 + 0.06 * pb))
		draw_arc(Vector2(0, -62), 64.0, 0.0, TAU, 40, Color(0.5, 0.75, 1.0, 0.85), 3.0)
	# Enemigo preparando un golpe: aro rojo que crece (y línea de puntería si dispara de lejos)
	if not es_heroe and vivo and ia_preparando > 0.0:
		var avance_aviso = 1.0 - clampf(ia_preparando / maxf(ia_preparacion_total, 0.01), 0.0, 1.0)
		draw_arc(Vector2(0, -62), 36.0 + avance_aviso * 26.0, 0.0, TAU, 32, Color(1.0, 0.25, 0.2, 0.55 + 0.4 * avance_aviso), 3.0)
		if es_a_distancia() and ia_victima != null and is_instance_valid(ia_victima):
			draw_dashed_line(Vector2(0, -70), ia_victima.position - position + Vector2(0, -60), Color(1.0, 0.3, 0.2, 0.7), 2.0, 8.0)
	# Flechas naranjas que suben: el Grito de Guerra está fortaleciendo a este guerrero
	if fortaleza_restante > 0.0:
		var avance = fmod(tiempo * 45.0, 40.0)
		for lado in [-1.0, 1.0]:
			var base = Vector2(lado * 40.0, -50.0 - avance)
			var puntas = PackedVector2Array([base + Vector2(-7, 7), base, base + Vector2(7, 7)])
			draw_polyline(puntas, Color(1.0, 0.6, 0.2, 1.0 - avance / 40.0), 3.0)


# --- Ayudas: dibujan teniendo en cuenta hacia dónde mira el personaje ---

func d_rect(x: float, y: float, w: float, h: float, color: Color) -> void:
	if direccion == 1:
		draw_rect(Rect2(x, y, w, h), color)
	else:
		draw_rect(Rect2(-x - w, y, w, h), color)


func d_circ(x: float, y: float, r: float, color: Color) -> void:
	draw_circle(Vector2(x * direccion, y), r, color)


func d_linea(x1: float, y1: float, x2: float, y2: float, color: Color, grosor: float) -> void:
	draw_line(Vector2(x1 * direccion, y1), Vector2(x2 * direccion, y2), color, grosor)


func d_poli(puntos: Array, color: Color) -> void:
	var lista = PackedVector2Array()
	for p in puntos:
		lista.append(Vector2(p.x * direccion, p.y))
	draw_colored_polygon(lista, color)


# --- Guerrero inca y Rumiñahui ---

func dibujar_inca(es_rumi: bool) -> void:
	var piel = Color(0.74, 0.5, 0.33)
	var oscuro = Color(0.12, 0.08, 0.06)
	var oro = Color(0.96, 0.78, 0.2)
	var madera = Color(0.45, 0.3, 0.15)
	var escala = 1.0
	if es_rumi:
		escala = 1.12   # Rumiñahui es un poco más grande

	var avance = sin(golpe * PI) * 18.0 * direccion   # el cuerpo se lanza hacia adelante al golpear
	var inclinacion = 0.0
	var paso = 0.0
	if es_rumi:
		# Rumiñahui se inclina hacia adelante al correr y al golpear, y mueve las piernas al caminar
		var ritmo = clampf(velocidad_actual.length() / maxf(velocidad, 1.0), 0.0, 1.3)
		inclinacion = (0.07 * ritmo + 0.16 * sin(golpe * PI)) * direccion
		if moviendose:
			paso = sin(tiempo * 12.0) * 5.0
	draw_set_transform(Vector2(avance, respiro), inclinacion, Vector2(escala, escala))

	# Piernas y sandalias
	d_rect(-11 + paso, -38, 9, 34, piel)
	d_rect(2 - paso, -38, 9, 34, piel)
	d_rect(-13 + paso, -6, 12, 6, oscuro)
	d_rect(1 - paso, -6, 12, 6, oscuro)

	# Brazo de atrás
	d_rect(-26, -86, 9, 30, piel)

	# Túnica (uncu) con borde y dibujos dorados
	d_rect(-17, -88, 34, 52, color_ropa)
	d_rect(-17, -44, 34, 8, oro)
	d_rect(-8, -80, 7, 7, oro)
	d_rect(1, -80, 7, 7, oro)
	d_rect(-3.5, -70, 7, 7, oro)

	# Escudo redondo
	if es_rumi:
		d_circ(-26, -62, 15, oro)
		d_circ(-26, -62, 9, color_ropa)
		d_circ(-26, -62, 3, oro)
	else:
		d_circ(-26, -62, 12, madera)
		d_circ(-26, -62, 7, color_ropa)

	# Brazo de adelante
	d_rect(17, -86, 9, 30, piel)

	# Cabeza: pelo, cara, ojo y cinta (llautu)
	d_circ(0, -104, 15, oscuro)
	d_circ(0, -99, 12.5, piel)
	d_circ(5, -100, 1.8, oscuro)
	d_rect(-14, -110, 28, 5, Color(0.85, 0.2, 0.15))

	# Adornos de Rumiñahui: diadema de oro, borla roja y orejeras
	if es_rumi:
		d_rect(-14, -111, 28, 6, oro)
		d_poli([Vector2(-4, -111), Vector2(0, -134), Vector2(5, -111)], Color(0.85, 0.15, 0.15))
		d_circ(-13, -98, 3.5, oro)
		d_circ(13, -98, 3.5, oro)

	# Arma
	if arma == "maza":
		d_linea(27, -20, 27, -100, madera, 5)
		d_circ(27, -104, 9, Color(0.5, 0.5, 0.55))
		d_circ(27, -104, 4, Color(0.72, 0.72, 0.78))
	else:
		var punta = Color(0.82, 0.84, 0.88)
		if es_rumi:
			punta = oro
		d_linea(27, -10, 27, -124, madera, 4)
		d_poli([Vector2(23, -124), Vector2(31, -124), Vector2(27, -142)], punta)
	d_circ(27, -58, 4.5, piel)   # mano


# --- Soldado y arcabucero español ---

func dibujar_espanol(es_arcabucero: bool) -> void:
	var piel = Color(0.92, 0.74, 0.6)
	var acero = Color(0.62, 0.66, 0.72)
	var acero_osc = Color(0.38, 0.41, 0.47)
	var brillo = Color(0.88, 0.91, 0.95)
	var oscuro = Color(0.12, 0.08, 0.06)
	var cuero = Color(0.35, 0.2, 0.1)
	var calzas = Color(0.6, 0.12, 0.12)
	if es_arcabucero:
		calzas = Color(0.75, 0.6, 0.15)

	var avance = sin(golpe * PI) * 18.0 * direccion
	draw_set_transform(Vector2(avance, respiro), 0.0, Vector2(1, 1))

	# Calzas y botas
	d_rect(-11, -38, 9, 32, calzas)
	d_rect(2, -38, 9, 32, calzas)
	d_rect(-13, -10, 12, 10, cuero)
	d_rect(1, -10, 12, 10, cuero)

	# Brazos de metal
	d_rect(-26, -86, 9, 30, acero_osc)
	d_rect(17, -86, 9, 30, acero_osc)

	# Jubón (ropa) y coraza
	d_rect(-17, -88, 34, 52, color_ropa)
	d_poli([Vector2(-15, -86), Vector2(15, -86), Vector2(13, -50), Vector2(0, -42), Vector2(-13, -50)], acero)
	d_rect(-3, -84, 5, 32, brillo)

	# Cabeza: cuello de lechuguilla, cara, barba y ojo
	d_rect(-11, -90, 22, 5, Color(0.95, 0.95, 0.9))
	d_circ(0, -100, 12, piel)
	d_poli([Vector2(-10, -98), Vector2(10, -98), Vector2(8, -86), Vector2(0, -81), Vector2(-8, -86)], Color(0.25, 0.14, 0.08))
	d_circ(5, -102, 1.8, oscuro)

	# Casco (morrión)
	d_poli([Vector2(-14, -104), Vector2(-13, -114), Vector2(-8, -121), Vector2(0, -124), Vector2(8, -121), Vector2(13, -114), Vector2(14, -104)], acero)
	d_poli([Vector2(-12, -116), Vector2(-5, -128), Vector2(0, -133), Vector2(5, -128), Vector2(12, -116), Vector2(0, -120)], brillo)
	d_rect(-19, -106, 38, 4, acero_osc)

	# Arma
	if es_arcabucero:
		d_linea(-8, -60, 58, -74, cuero, 7)
		d_linea(20, -67, 64, -76, Color(0.2, 0.2, 0.22), 4)
		d_circ(24, -67, 4.5, piel)
	else:
		d_linea(27, -62, 27, -128, brillo, 4)
		d_rect(21, -64, 12, 4, Color(0.9, 0.75, 0.2))
		d_rect(25.5, -58, 3, 10, cuero)
		d_circ(27, -56, 4.5, piel)


# --- Barra de vida, nombre y flecha ---

func dibujar_barra_y_nombre() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))   # quitamos los movimientos del cuerpo

	var ancho = 84.0
	var x0 = -ancho / 2.0
	var y0 = -170.0
	var alto = 12.0

	# Fondo de la barra
	draw_rect(Rect2(x0 - 2, y0 - 2, ancho + 4, alto + 4), Color(0, 0, 0, 0.85))
	draw_rect(Rect2(x0, y0, ancho, alto), Color(0.3, 0.05, 0.05))

	# Vida actual
	var proporcion = clampf(float(vida) / float(vida_max), 0.0, 1.0)
	var color_barra = Color(0.85, 0.2, 0.2)
	if es_heroe:
		color_barra = Color(0.25, 0.8, 0.3)
		if proporcion < 0.35:
			color_barra = Color(0.95, 0.75, 0.15)
	draw_rect(Rect2(x0, y0, ancho * proporcion, alto), color_barra)

	# Barra de energía (solo Rumiñahui), justo debajo de la de vida
	if es_jugador:
		var ye = y0 + alto + 4.0
		draw_rect(Rect2(x0 - 2, ye - 1, ancho + 4, 8), Color(0, 0, 0, 0.85))
		draw_rect(Rect2(x0, ye, ancho, 6), Color(0.05, 0.1, 0.25))
		draw_rect(Rect2(x0, ye, ancho * clampf(energia / energia_max, 0.0, 1.0), 6), Color(0.3, 0.65, 1.0))

	# Números de vida y nombre
	var texto_vida = "%d/%d" % [vida, vida_max]
	draw_string_outline(fuente, Vector2(x0, y0 + 10), texto_vida, HORIZONTAL_ALIGNMENT_CENTER, ancho, 11, 3, Color(0, 0, 0))
	draw_string(fuente, Vector2(x0, y0 + 10), texto_vida, HORIZONTAL_ALIGNMENT_CENTER, ancho, 11, Color(1, 1, 1))
	draw_string_outline(fuente, Vector2(-70, y0 - 8), nombre, HORIZONTAL_ALIGNMENT_CENTER, 140, 16, 5, Color(0, 0, 0))
	draw_string(fuente, Vector2(-70, y0 - 8), nombre, HORIZONTAL_ALIGNMENT_CENTER, 140, 16, Color(1, 0.95, 0.8))

	# Enemigos: aviso de lo que están haciendo (para que el jugador lea la pelea)
	if not es_heroe and vivo:
		var aviso = ""
		var color_aviso = Color(1, 1, 1)
		if ia_preparando > 0.0:
			aviso = "¡Embiste!" if ia_carga_aviso else "¡Va a golpear!"
			color_aviso = Color(1.0, 0.45, 0.35)
		elif ia_retirada > 0.0:
			aviso = "Se retira"
			color_aviso = Color(1.0, 0.8, 0.3)
		elif ia_guardia > 0.0:
			aviso = "Se cubre"
			color_aviso = Color(0.55, 0.75, 1.0)
		if aviso != "":
			draw_string_outline(fuente, Vector2(-70, y0 - 30), aviso, HORIZONTAL_ALIGNMENT_CENTER, 140, 14, 4, Color(0, 0, 0))
			draw_string(fuente, Vector2(-70, y0 - 30), aviso, HORIZONTAL_ALIGNMENT_CENTER, 140, 14, color_aviso)

	# Escuadrón: etiqueta con su número y su orden actual, sobre el nombre
	if es_escuadron() and vivo:
		var datos_orden: Dictionary = DATOS_ORDEN[orden]
		var color_orden: Color = datos_orden["color"]
		var ancho_e = 100.0
		var rect = Rect2(-ancho_e / 2.0, y0 - 56.0, ancho_e, 22.0)
		var texto_orden = "%d  %s" % [numero_escuadron, datos_orden["texto"]]
		draw_rect(rect, Color(0, 0, 0, 0.78))
		var borde = Color(0.55, 0.95, 1.0) if seleccionado else Color(color_orden.r, color_orden.g, color_orden.b, 0.7)
		draw_rect(rect, borde, false, 2.0)
		draw_rect(Rect2(rect.position.x, rect.position.y, 5.0, rect.size.y), color_orden)
		draw_string(fuente, Vector2(rect.position.x + 5.0, rect.position.y + 16.0), texto_orden, HORIZONTAL_ALIGNMENT_CENTER, ancho_e - 5.0, 14, color_orden)

	# Escudito azul si se está defendiendo
	if defendiendo:
		var escudo = PackedVector2Array([
			Vector2(x0 - 26, y0 - 3),
			Vector2(x0 - 8, y0 - 3),
			Vector2(x0 - 8, y0 + 7),
			Vector2(x0 - 17, y0 + 17),
			Vector2(x0 - 26, y0 + 7),
		])
		draw_colored_polygon(escudo, Color(0.3, 0.6, 1.0))

	# Flecha amarilla sobre el personaje que controlas tú
	if es_jugador and vivo:
		var salto = sin(tiempo * 6.0) * 4.0
		var flecha = PackedVector2Array([
			Vector2(-11, -214 + salto),
			Vector2(11, -214 + salto),
			Vector2(0, -196 + salto),
		])
		draw_colored_polygon(flecha, Color(1, 0.9, 0.2))
