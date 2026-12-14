extends Node2D
# =====================================================================
#  generador_obstaculos.gd  -  Genera las cajas y lanzas de la huida
#
#  Crea un obstáculo cada cierto tiempo (uno a la vez, como el diseño
#  original). Cuando la colisión del obstáculo queda completamente a la
#  izquierda de la colisión de Rumiñahui sin haberlo tocado, emite
#  "obstaculo_superado" para que la escena sume +1 al contador.
#  Usa un Timer (no bucles con await) para que reiniciar la escena sea limpio.
# =====================================================================

signal jugador_danado
signal jugador_atrapado
signal obstaculo_superado

@export var escena_box: PackedScene         # caja café
@export var escena_spike: PackedScene       # pinchos / lanzas
@export var escena_steelbox: PackedScene    # caja gris

@export var posicion_x: float = 1400.0
@export var intervalo_minimo: float = 1.5
@export var intervalo_maximo: float = 3.0
@export var velocidad_obstaculos: float = 350.0
@export var maximo_obstaculos: int = 15     # no se crean más de los que hay que esquivar

## Colisión de Rumiñahui (la asigna huida.gd) para saber cuándo se superó un obstáculo.
var forma_jugador: CollisionShape2D

var obstaculo_actual = null      # obstáculo en pantalla (obstaculo.gd)
var generacion_activa := true
var creados: int = 0
var temporizador: Timer


func _ready() -> void:
	randomize()
	temporizador = Timer.new()
	temporizador.one_shot = true
	temporizador.timeout.connect(_al_vencer_temporizador)
	add_child(temporizador)
	iniciar_generacion()


func iniciar_generacion() -> void:
	generacion_activa = true
	_programar_siguiente()


func _programar_siguiente() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if temporizador == null or not temporizador.is_inside_tree():
		return
	if not generacion_activa or creados >= maximo_obstaculos:
		return
	temporizador.start(randf_range(intervalo_minimo, intervalo_maximo))


func _al_vencer_temporizador() -> void:
	if not generacion_activa:
		return
	# Uno a la vez: si el anterior sigue en pantalla, se espera un poco más.
	if is_instance_valid(obstaculo_actual):
		temporizador.start(0.25)
		return
	crear_obstaculo()


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(obstaculo_actual) or forma_jugador == null:
		return
	if obstaculo_actual.contado or obstaculo_actual.golpeo:
		return
	var rect_jugador: Rect2 = forma_jugador.global_transform * forma_jugador.shape.get_rect()
	if obstaculo_actual.borde_derecho() < rect_jugador.position.x:
		obstaculo_actual.marcar_superado()


func crear_obstaculo() -> void:
	var opciones = [
		escena_box,
		escena_spike,
		escena_steelbox
	]

	var escena_elegida: PackedScene = opciones.pick_random()

	if escena_elegida == null:
		push_error("Falta asignar una escena de obstáculo.")
		return

	obstaculo_actual = escena_elegida.instantiate()
	add_child(obstaculo_actual)

	obstaculo_actual.global_position = Vector2(posicion_x, global_position.y)
	obstaculo_actual.velocidad = velocidad_obstaculos
	creados += 1

	obstaculo_actual.jugador_danado.connect(_al_recibir_dano)
	obstaculo_actual.jugador_atrapado.connect(_al_ser_atrapado)
	obstaculo_actual.superado.connect(_al_superar)
	obstaculo_actual.tree_exited.connect(_programar_siguiente)


func _al_superar() -> void:
	obstaculo_superado.emit()


func _al_recibir_dano() -> void:
	detener_generacion()
	jugador_danado.emit()


func _al_ser_atrapado() -> void:
	detener_generacion()
	jugador_atrapado.emit()


func detener_generacion() -> void:
	generacion_activa = false
	if temporizador != null:
		temporizador.stop()


func congelar_obstaculos() -> void:
	# Detiene el avance de todo lo que haya en pantalla.
	detener_generacion()
	for hijo in get_children():
		if hijo.is_in_group("obstaculos"):
			hijo.detener()
