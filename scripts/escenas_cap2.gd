extends Node2D
# Rocas, paso estrecho y cóndor de las escenas 4, 5 y 6 (solo dibujo)

var rocas: Array = []
var paso_estrecho: bool = false
var condor: bool = false
var t: float = 0.0


func _process(delta: float) -> void:
	if condor:
		t += delta
	queue_redraw()


func _draw() -> void:
	for r in rocas:
		var a: Vector2 = r.position
		var b: Vector2 = r.end
		var forma := PackedVector2Array([Vector2(a.x, b.y), Vector2(a.x - 4, a.y + 8), Vector2(a.x + r.size.x * 0.4, a.y - 14), Vector2(b.x + 3, a.y + 2), b])
		draw_colored_polygon(forma, Color(0.34, 0.36, 0.37))
		draw_polyline(forma, Color(0.6, 0.66, 0.68), 2.0)
	if paso_estrecho:
		draw_colored_polygon(PackedVector2Array([Vector2(1140, 505), Vector2(1190, 250), Vector2(1205, 505)]), Color(0.2, 0.23, 0.24))
		draw_colored_polygon(PackedVector2Array([Vector2(1225, 505), Vector2(1250, 220), Vector2(1290, 505)]), Color(0.2, 0.23, 0.24))
	if condor:
		var p := Vector2(-80.0 + t * 260.0, 190.0 + sin(t * 2.0) * 18.0)
		var ala: float = sin(t * 7.0) * 18.0
		draw_colored_polygon(PackedVector2Array([p + Vector2(-70, -ala), p + Vector2(-12, -4), p + Vector2(22, 0), p + Vector2(-12, 10)]), Color(0.08, 0.06, 0.05))
		draw_colored_polygon(PackedVector2Array([p + Vector2(70, -ala), p + Vector2(12, -4), p + Vector2(-22, 0), p + Vector2(12, 10)]), Color(0.08, 0.06, 0.05))
		draw_circle(p + Vector2(0, -2), 6.0, Color(0.95, 0.95, 0.9))
