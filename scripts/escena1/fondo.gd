extends Node2D
# =====================================================================
#  fondo.gd  -  Fondo de las Escenas 1 y 2
#  Atardecer andino con montañas y ruinas incas (imagen pixel art).
#  La Escena 2 hereda de la Escena 1, así que usa este mismo fondo.
# =====================================================================

const TEXTURA_FONDO: Texture2D = preload("res://imagenes/fondo_escena1_2.png")

# Se sube la imagen para que la hierba y el camino de tierra coincidan con la
# zona donde caminan los personajes (y de 475 a 595).
const DESPLAZAMIENTO_Y = -60.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # pixel art nítido


func _draw() -> void:
	# Franja inferior (queda debajo del panel de la interfaz)
	draw_rect(Rect2(0, 720 + DESPLAZAMIENTO_Y, 1280, -DESPLAZAMIENTO_Y), Color(0.16, 0.22, 0.08))
	draw_texture(TEXTURA_FONDO, Vector2(0, DESPLAZAMIENTO_Y))
