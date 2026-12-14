extends Control
# =====================================================================
#  final_narrativo.gd  -  Escena final narrativa (texto en pantalla)
#
#  Mismo estilo que la presentación inicial (intro.tscn / intro.gd):
#  misma imagen de fondo, letra Cinzel-Medium 26 y aparición con fundido.
#  Cada línea avanza con clic / Enter / Espacio, o sola tras unos segundos.
#  Al terminar, fundido (Campania.ir_a) hacia la escena de créditos.
# =====================================================================

const RUTA_CREDITOS := "res://scenes/Creditos.tscn"
const SEGUNDOS_POR_LINEA := 4.5

@onready var label_texto: Label = $Label
@onready var indicacion: Label = $Indicacion

var pantallas: Array[String] = [
	"¡Haz logrado escapar del ejercito con Rumiñahui!",
	"Ahora su secreto estará a salvo...",
]

var indice: int = 0
var terminada: bool = false
var avance_auto: Timer


func _ready() -> void:
	# Los controles no deben consumir el clic antes de _unhandled_input
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	$TextureRect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	indicacion.mouse_filter = Control.MOUSE_FILTER_IGNORE

	avance_auto = Timer.new()
	avance_auto.one_shot = true
	avance_auto.timeout.connect(_avanzar)
	add_child(avance_auto)

	AudioManager.reproducir_musica("exploracion", 2.0)
	AudioManager.reproducir_sfx("misterio_revelacion", -4.0, 0.0)
	_mostrar_pantalla(0)

	var t := create_tween()
	t.tween_interval(1.2)
	t.tween_property(indicacion, "modulate:a", 0.7, 0.6)


func _unhandled_input(event: InputEvent) -> void:
	if terminada:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		_avanzar()


func _avanzar() -> void:
	if terminada:
		return
	indice += 1
	if indice < pantallas.size():
		AudioManager.reproducir_sfx("ui_click", -6.0, 0.02)
		_mostrar_pantalla(indice)
	else:
		terminada = true
		avance_auto.stop()
		# Transición fluida: el texto se desvanece y Campania funde a negro.
		var t := create_tween().set_parallel(true)
		t.tween_property(label_texto, "modulate:a", 0.0, 0.8)
		t.tween_property(indicacion, "modulate:a", 0.0, 0.8)
		await t.finished
		AudioManager.reproducir_sfx("transicion_escena", -2.0, 0.0)
		Campania.ir_a(RUTA_CREDITOS)


func _mostrar_pantalla(idx: int) -> void:
	label_texto.modulate.a = 0.0
	label_texto.text = pantallas[idx]
	var tween := create_tween()
	tween.tween_property(label_texto, "modulate:a", 1.0, 0.45)
	avance_auto.start(SEGUNDOS_POR_LINEA)
