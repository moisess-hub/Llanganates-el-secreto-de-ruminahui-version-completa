extends Area2D
# =====================================================================
#  obstaculo.gd  -  Obstáculo del runner de la huida (Bloque 4)
#
#  Tipos (mismas escenas del proyecto preliminar):
#    BOX      -> caja café   (box.tscn)
#    STEELBOX -> caja gris   (steelbox.tscn)
#    SPIKE    -> pinchos / lanzas (spike.tscn)
#
#  Capas de colisión (Proyecto > Ajustes > Nombres de capas > Física 2D):
#    capa 1 "mundo"      -> suelo
#    capa 2 "jugador"    -> Rumiñahui
#    capa 3 "obstaculos" -> este Area2D
#  El obstáculo está en la capa 3 y vigila (máscara) la capa 2: solo
#  detecta a Rumiñahui, nunca al suelo ni a otros obstáculos.
# =====================================================================

signal jugador_danado        # chocó con los pinchos / lanzas
signal jugador_atrapado      # chocó con una caja (café o gris)
signal superado              # Rumiñahui lo dejó atrás sin tocarlo

enum Tipo {
	SPIKE,
	BOX,
	STEELBOX
}

const CAPA_JUGADOR := 2          # bit de la capa 2
const CAPA_OBSTACULOS := 4       # bit de la capa 3

@export var tipo: Tipo = Tipo.BOX
@export var velocidad: float = 350.0
@export var animacion_rota: String = "romper"

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var forma: CollisionShape2D = $CollisionShape2D
@onready var zona_interaccion: Area2D = get_node_or_null("ZonaInteraccion")

var jugador_en_rango := false
var destruido := false
var golpeo := false              # ya tocó al jugador
var contado := false             # ya se sumó al contador
var detenido := false            # el nivel terminó (victoria o derrota)


func _ready() -> void:
	add_to_group("obstaculos")

	collision_layer = CAPA_OBSTACULOS
	collision_mask = CAPA_JUGADOR
	monitoring = true
	monitorable = false

	if zona_interaccion != null:
		zona_interaccion.collision_layer = 0
		zona_interaccion.collision_mask = CAPA_JUGADOR
		zona_interaccion.body_entered.connect(_al_entrar_en_rango)
		zona_interaccion.body_exited.connect(_al_salir_del_rango)

	body_entered.connect(_al_chocar)

	sprite.play("default")


func _physics_process(delta: float) -> void:
	if destruido or detenido:
		return

	global_position.x -= velocidad * delta

	# Se elimina cuando la forma de colisión (no la raíz) sale por la izquierda.
	if borde_derecho() < -200.0:
		queue_free()


func _process(_delta: float) -> void:
	if destruido or detenido:
		return

	# La caja café también puede romperse con la acción "Interactuar" (tecla E).
	if tipo == Tipo.BOX and jugador_en_rango and InputMap.has_action("Interactuar"):
		if Input.is_action_just_pressed("Interactuar"):
			romper()


func rectangulo_global() -> Rect2:
	# Rectángulo real de la colisión en coordenadas del mundo.
	if forma == null or forma.shape == null:
		return Rect2(global_position, Vector2.ZERO)
	return forma.global_transform * forma.shape.get_rect()


func borde_derecho() -> float:
	return rectangulo_global().end.x


func marcar_superado() -> void:
	if contado or golpeo:
		return
	contado = true
	superado.emit()


func detener() -> void:
	# Congela el obstáculo cuando termina el nivel.
	detenido = true
	set_deferred("monitoring", false)
	if sprite != null:
		sprite.pause()


func _al_entrar_en_rango(body: Node2D) -> void:
	if body.is_in_group("jugador"):
		jugador_en_rango = true


func _al_salir_del_rango(body: Node2D) -> void:
	if body.is_in_group("jugador"):
		jugador_en_rango = false


func _al_chocar(body: Node2D) -> void:
	if destruido or detenido or golpeo or contado:
		return
	if not body.is_in_group("jugador"):
		return

	golpeo = true

	match tipo:
		Tipo.SPIKE:
			jugador_danado.emit()
		Tipo.BOX, Tipo.STEELBOX:
			jugador_atrapado.emit()


func romper() -> void:
	if destruido or tipo != Tipo.BOX:
		return

	destruido = true
	AudioManager.reproducir_sfx("golpe_maza", -2.0)

	forma.set_deferred("disabled", true)
	if zona_interaccion != null:
		zona_interaccion.get_node("CollisionShape2D").set_deferred("disabled", true)
		zona_interaccion.set_deferred("monitoring", false)
	set_deferred("monitoring", false)

	# Romperla también cuenta como obstáculo superado sin chocar.
	marcar_superado()

	if sprite.sprite_frames.has_animation(animacion_rota):
		sprite.play(animacion_rota)
		await sprite.animation_finished

	queue_free()
