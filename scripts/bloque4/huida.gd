extends Node2D
# =====================================================================
#  huida.gd  -  Escena jugable de la huida (Bloque 4)
#
#  Rumiñahui corre (posición fija) y salta los obstáculos que llegan:
#  caja café (box), caja gris (steelbox) y pinchos / lanzas (spike).
#
#  * Cada obstáculo superado sin tocarlo suma +1 al contador (0/15 -> 15/15).
#  * Si choca con cualquiera de los tres: se detiene el nivel y aparece
#    "¡Te han atrapado!" con el botón Reintentar.
#  * Con 15/15: se detiene la generación, pantalla de victoria y después
#    la escena final narrativa (FinalNarrativo.tscn) -> créditos.
#
#  Audio (AudioManager del proyecto preliminar):
#    música "batalla" durante la huida · "paso_tierra" al saltar/aterrizar ·
#    "habilidad_lista" al sumar · "golpe_lanza"/"golpe_maza" + "derrota" al chocar ·
#    "victoria" + "tesoro_hallazgo" al completar 15/15.
# =====================================================================

const OBJETIVO := 15
const RUTA_HUIDA := "res://scenes/bloque4/Huida.tscn"
const RUTA_FINAL := "res://scenes/bloque4/FinalNarrativo.tscn"
const ESPERA_VICTORIA := 4.0        # segundos antes de pasar solo a la escena final

const CAPA_MUNDO := 1               # capa 1 "mundo"
const CAPA_JUGADOR := 2             # capa 2 "jugador"

@onready var espanoles: AnimatedSprite2D = $Españoles
@onready var fondo = $Fondo
@onready var suelo = $Suelo
@onready var jugador = $Personajes/RuminahuiHuida
@onready var generador = $GeneradorObstaculos
@onready var hud = $HudHuida

var esquivados: int = 0
var terminado := false
var cambiando := false


func _ready() -> void:
	espanoles.play("default")

	# --- Capas y máscaras de colisión ---
	# Suelo: capa "mundo". Rumiñahui: capa "jugador", choca solo con el mundo.
	# Los obstáculos (Area2D) están en la capa "obstaculos" y vigilan al jugador.
	suelo.collision_layer = CAPA_MUNDO
	suelo.collision_mask = 0
	jugador.collision_layer = CAPA_JUGADOR
	jugador.collision_mask = CAPA_MUNDO
	if not jugador.is_in_group("jugador"):
		jugador.add_to_group("jugador")

	# --- Señales ---
	generador.forma_jugador = jugador.get_node("CollisionShape2D")
	generador.obstaculo_superado.connect(_al_superar_obstaculo)
	generador.jugador_danado.connect(_al_chocar.bind("golpe_lanza"))
	generador.jugador_atrapado.connect(_al_chocar.bind("golpe_maza"))
	generador.maximo_obstaculos = OBJETIVO

	jugador.salto.connect(func(): AudioManager.reproducir_sfx("paso_tierra", 2.0, 0.12))
	jugador.aterrizo.connect(func(): AudioManager.reproducir_sfx("paso_tierra", -1.0, 0.08))

	hud.reintentar.connect(_reintentar)
	hud.continuar.connect(_ir_a_final)
	hud.actualizar_contador(0, OBJETIVO)

	# --- Música (al reintentar se restaura desde aquí) ---
	AudioManager.reproducir_musica("batalla", 1.0)
	AudioManager.reproducir_sfx("transicion_inicio", -4.0, 0.0)


# ---------------------------------------------------------------------
#  Contador
# ---------------------------------------------------------------------

func _al_superar_obstaculo() -> void:
	if terminado:
		return
	esquivados = mini(esquivados + 1, OBJETIVO)
	hud.actualizar_contador(esquivados, OBJETIVO)
	AudioManager.reproducir_sfx("habilidad_lista", -3.0, 0.03)
	if esquivados >= OBJETIVO:
		_victoria()


# ---------------------------------------------------------------------
#  Derrota
# ---------------------------------------------------------------------

func _al_chocar(sonido: String) -> void:
	if terminado:
		return
	terminado = true

	_detener_nivel()
	AudioManager.reproducir_sfx(sonido, 0.0, 0.03)
	AudioManager.reproducir_sfx("golpe_critico", -3.0, 0.0)
	jugador.reproducir_derrota()

	# Los españoles alcanzan a Rumiñahui.
	var alcance = create_tween()
	alcance.tween_property(espanoles, "position:x", jugador.global_position.x - 40.0, 0.9)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	AudioManager.reproducir_stinger("derrota", "exploracion")
	await get_tree().create_timer(0.35).timeout
	hud.mostrar_derrota()


func _reintentar() -> void:
	# Reinicia la escena desde cero: contador 0/15, obstáculos nuevos y música "batalla".
	if cambiando:
		return
	cambiando = true
	Campania.ir_a(RUTA_HUIDA)


# ---------------------------------------------------------------------
#  Victoria
# ---------------------------------------------------------------------

func _victoria() -> void:
	terminado = true
	generador.detener_generacion()
	jugador.detener_control()

	# Deja pasar el último obstáculo y luego frena el escenario.
	await get_tree().create_timer(0.6).timeout
	_detener_nivel()

	# Los españoles quedan atrás.
	espanoles.play("default")
	var retirada = create_tween()
	retirada.tween_property(espanoles, "position:x", -400.0, 1.6)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	AudioManager.reproducir_sfx("tesoro_hallazgo", -2.0, 0.0)
	AudioManager.reproducir_stinger("victoria", "exploracion")
	hud.mostrar_victoria()

	# Avance automático (Timer propio: se libera con la escena si el jugador pulsa Continuar antes).
	var espera := Timer.new()
	espera.one_shot = true
	espera.wait_time = ESPERA_VICTORIA
	espera.timeout.connect(_ir_a_final)
	add_child(espera)
	espera.start()


func _ir_a_final() -> void:
	if cambiando:
		return
	cambiando = true
	AudioManager.reproducir_sfx("transicion_escena", -2.0, 0.0)
	Campania.ir_a(RUTA_FINAL)


# ---------------------------------------------------------------------
#  Detener el avance del nivel
# ---------------------------------------------------------------------

func _detener_nivel() -> void:
	generador.congelar_obstaculos()
	fondo.detener()
	suelo.detener()
	espanoles.pause()
