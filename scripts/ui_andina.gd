extends Control
# =====================================================================
#  ui_andina.gd  -  Franja decorativa con motivo escalonado andino (greca)
#  Se dibuja con formas simples (sin imágenes). main.gd la usa como adorno
#  bajo la banda del título y sobre el panel inferior.
# =====================================================================

var color: Color = Color(0.98, 0.82, 0.3, 0.5)    # dorado translúcido
var ancho_modulo: float = 24.0                    # ancho de cada "pirámide" escalonada


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var alto: float = size.y
	if alto <= 0.0 or size.x <= 0.0:
		return
	var u: float = alto / 3.0                      # alto de cada escalón
	var a: float = ancho_modulo / 6.0              # ancho de cada escalón
	var cantidad: int = int(ceil(size.x / ancho_modulo))
	for i in range(cantidad):
		var x: float = float(i) * ancho_modulo
		var puntos := PackedVector2Array([
			Vector2(x, alto), Vector2(x, alto - u),
			Vector2(x + a, alto - u), Vector2(x + a, alto - 2.0 * u),
			Vector2(x + 2.0 * a, alto - 2.0 * u), Vector2(x + 2.0 * a, 0.0),
			Vector2(x + 4.0 * a, 0.0), Vector2(x + 4.0 * a, alto - 2.0 * u),
			Vector2(x + 5.0 * a, alto - 2.0 * u), Vector2(x + 5.0 * a, alto - u),
			Vector2(x + 6.0 * a, alto - u), Vector2(x + 6.0 * a, alto),
		])
		draw_colored_polygon(puntos, color)
