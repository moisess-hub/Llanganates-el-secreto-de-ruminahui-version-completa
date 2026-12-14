
extends Node2D

@onready var caja_texto = $Interfaz/CajaTexto
@onready var transicion: ColorRect = $Interfaz/Transicion

const ESCENA_HUIDA = "res://scenes/bloque4/Huida.tscn"
const DURACION_TRANSICION = 1.2

var cambiando_escena: bool = false


func _ready() -> void:
	# Conectar la señal de la caja de diálogo
	caja_texto.continuar.connect(_comenzar_huida)

	# Preparar pantalla negra transparente
	transicion.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	transicion.color = Color(0, 0, 0, 0)
	transicion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transicion.z_index = 100

	# Audio del proyecto preliminar: tema de exploración + ambiente de montaña
	AudioManager.reproducir_musica("exploracion", 1.5)
	AudioManager.reproducir_sfx("misterio_revelacion", -6.0, 0.0)


func _comenzar_huida() -> void:
	if cambiando_escena:
		return

	cambiando_escena = true
	AudioManager.reproducir_sfx("transicion_escena", -2.0, 0.0)
	AudioManager.detener_musica(DURACION_TRANSICION)

	# Fundido progresivo a negro
	var tween = create_tween()

	tween.tween_property(
		transicion,
		"color",
		Color(0, 0, 0, 1),
		DURACION_TRANSICION
	)

	# Esperar a que termine el fundido
	await tween.finished

	# Cargar el minijuego
	var error = get_tree().change_scene_to_file(ESCENA_HUIDA)

	if error != OK:
		push_error("No se pudo cargar la escena de huida. Error: %s" % error)
