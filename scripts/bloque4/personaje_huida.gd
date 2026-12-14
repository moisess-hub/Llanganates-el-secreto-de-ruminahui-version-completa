extends CharacterBody2D

signal recibio_dano
signal salto        # para el sonido de salto (huida.gd)
signal aterrizo     # para el sonido al tocar el suelo
## Rumiñahui para el runner lateral del Bloque 4.
## El personaje permanece en una posición horizontal fija; el escenario se mueve hacia la izquierda.
## Requiere un AnimatedSprite2D llamado "Sprite" con las animaciones configuradas en SpriteFrames.

@export_group("Movimiento")
@export var fuerza_salto: float = 520.0
@export var gravedad: float = 1400.0
@export var permitir_control: bool = true

@onready var sprite: AnimatedSprite2D = $Sprite

var solicitud_salto: bool = false
var derrotado: bool = false
var herido_reproduciendose: bool = false
var en_el_aire: bool = false

func _ready() -> void:
	if sprite.sprite_frames == null:
		push_error("Rumiñahui: asigna un recurso SpriteFrames al nodo Sprite.")
		return

	# Comprueba que existan las animaciones que utiliza el script.
	for nombre in ["quieto", "caminar", "correr", "saltar", "herido", "derrota"]:
		if not sprite.sprite_frames.has_animation(nombre):
			push_error("Rumiñahui: falta la animación '%s' en SpriteFrames." % nombre)

	sprite.animation_finished.connect(_al_terminar_animacion)
	if permitir_control:
		_reproducir("correr")
	else:
		_reproducir("quieto")

func _physics_process(delta: float) -> void:
	if derrotado:
		velocity = Vector2.ZERO
		return

	if not is_on_floor():
		velocity.y += gravedad * delta
	else:
		velocity.y = 0.0

	if solicitud_salto:
		solicitud_salto = false
		if permitir_control and is_on_floor():
			velocity.y = -fuerza_salto
			herido_reproduciendose = false
			_reproducir("saltar")
			salto.emit()

	# Rumiñahui no avanza horizontalmente: el escenario se desplaza hacia él.
	velocity.x = 0.0
	move_and_slide()

	if not is_on_floor():
		en_el_aire = true
	elif en_el_aire:
		en_el_aire = false
		aterrizo.emit()

	# Al aterrizar vuelve a correr. En el aire conserva la animación de salto.
	if is_on_floor() and not herido_reproduciendose:
		if permitir_control:
			_reproducir("correr")
		else:
			_reproducir("quieto")

func _unhandled_input(event: InputEvent) -> void:
	if not permitir_control or derrotado:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_W or event.keycode == KEY_UP:
			if is_on_floor():
				solicitud_salto = true
				get_viewport().set_input_as_handled()

func _reproducir(nombre: String) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if not sprite.sprite_frames.has_animation(nombre):
		return
	if sprite.animation != nombre or not sprite.is_playing():
		sprite.play(nombre)

func recibir_golpe() -> void:
	if derrotado or herido_reproduciendose:
		return
	herido_reproduciendose = true
	_reproducir("herido")

func detener_control() -> void:
	# Victoria: deja de responder al teclado y se queda quieto al aterrizar.
	permitir_control = false
	solicitud_salto = false

func reproducir_derrota() -> void:
	if derrotado:
		return
	derrotado = true
	velocity = Vector2.ZERO
	herido_reproduciendose = false
	_reproducir("derrota")

func _al_terminar_animacion() -> void:
	if derrotado:
		return
	if sprite.animation == "herido":
		herido_reproduciendose = false
		if is_on_floor():
			_reproducir("correr" if permitir_control else "quieto")
	# Si termina "saltar" mientras sigue en el aire, se mantiene el último fotograma.
	# Al tocar el suelo, _physics_process cambia a "correr".
