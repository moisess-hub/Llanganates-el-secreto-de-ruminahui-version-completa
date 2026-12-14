extends Node2D
# =====================================================================
#  caravana.gd  -  Caravana que transporta oro y plata (Escena 2)
#  El nodo está en el punto de la cabeza de la caravana; el resto
#  la sigue hacia la izquierda. Usa las imágenes de imagenes/caravana/.
#  main (escena2.gd) decide cuándo avanza y a qué velocidad.
# =====================================================================

const SEPARACION = 125.0

# De la cabeza (derecha) a la cola: dos con plata y dos con oro
const CARGADORES: Array[Texture2D] = [
	preload("res://imagenes/caravana/cargador_4.png"),
	preload("res://imagenes/caravana/cargador_3.png"),
	preload("res://imagenes/caravana/cargador_2.png"),
	preload("res://imagenes/caravana/cargador_1.png"),
]

var avanza: bool = false
var velocidad: float = 45.0
var tiempo: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # pixel art nítido


func _process(delta: float) -> void:
	tiempo += delta
	if avanza:
		position.x += velocidad * delta
	queue_redraw()


func _draw() -> void:
	for i in range(CARGADORES.size()):
		var x: float = -float(i) * SEPARACION
		var salto: float = 0.0
		if avanza:
			salto = absf(sin(tiempo * 6.0 + float(i))) * 4.0
		# Sombra en el suelo (no salta con el cargador)
		draw_set_transform(Vector2(x, -2.0), 0.0, Vector2(1.0, 0.22))
		draw_circle(Vector2.ZERO, 34.0, Color(0, 0, 0, 0.3))
		draw_set_transform(Vector2.ZERO)
		var textura: Texture2D = CARGADORES[i]
		draw_texture(textura, Vector2(x - textura.get_width() / 2.0, -textura.get_height() - salto).round())
