extends Node2D

@onready var animacion: AnimatedSprite2D = $AnimacionSuelo

func _ready():
	animacion.play("normal")

func recibir_dano():
	animacion.play("baja")
	await animacion.animation_finished
	animacion.play("normal")

# Congela la animación del suelo cuando el nivel se detiene.
func detener():
	animacion.pause()
