extends Sprite2D

@export var distancia: float = 600.0
@export var duracion: float = 90.0

var posicion_inicial: Vector2
var tween: Tween

func _ready():
	posicion_inicial = position
	iniciar_movimiento()

func iniciar_movimiento():
	tween = create_tween()
	tween.set_loops()

	tween.tween_property(
		self,
		"position:x",
		posicion_inicial.x - distancia,
		duracion
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		self,
		"position:x",
		posicion_inicial.x,
		duracion
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# Detiene el desplazamiento del fondo (derrota o victoria).
func detener():
	if tween != null and tween.is_valid():
		tween.kill()
