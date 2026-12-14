extends Node2D
# =====================================================================
#  decorado.gd  -  Restos de construcciones antiguas y cargamentos
#  junto al camino (Escena 2). Se dibuja encima del fondo y detrás de
#  los personajes.
# =====================================================================

const PIEDRA = Color(0.46, 0.45, 0.42)
const PIEDRA_OSCURA = Color(0.3, 0.29, 0.28)


func _draw() -> void:
	# Muro antiguo con puerta trapezoidal (estilo inca), al fondo
	muro(690.0, 500.0, 230.0, 78.0)
	draw_colored_polygon(PackedVector2Array([Vector2(770, 500), Vector2(785, 450), Vector2(825, 450), Vector2(840, 500)]), Color(0.1, 0.09, 0.09))
	# Muro caído a la derecha
	muro(1010.0, 498.0, 150.0, 40.0)
	muro(1150.0, 498.0, 60.0, 22.0)
	# Piedras sueltas
	for piedra in [Vector3(620, 506, 16), Vector3(940, 510, 12), Vector3(250, 500, 14)]:
		draw_colored_polygon(elipse(Vector2(piedra.x, piedra.y), piedra.z, piedra.z * 0.6), PIEDRA_OSCURA)
		draw_colored_polygon(elipse(Vector2(piedra.x - 2, piedra.y - 3), piedra.z * 0.65, piedra.z * 0.33), PIEDRA)
	# Cargamentos al borde del camino: sacos y una vasija
	saco(Vector2(60, 497), Color(0.62, 0.45, 0.25))
	saco(Vector2(96, 500), Color(0.55, 0.4, 0.22))
	vasija(Vector2(1235, 592))
	saco(Vector2(1190, 600), Color(0.62, 0.45, 0.25))


func muro(x: float, base_y: float, ancho: float, alto: float) -> void:
	draw_rect(Rect2(x, base_y - alto, ancho, alto), PIEDRA)
	draw_rect(Rect2(x, base_y - alto, ancho, 5), PIEDRA.lightened(0.15))
	# Líneas de bloques
	var y: float = base_y - alto + 18.0
	var fila: int = 0
	while y < base_y:
		draw_line(Vector2(x, y), Vector2(x + ancho, y), PIEDRA_OSCURA, 2.0)
		var cx: float = x + (0.0 if fila % 2 == 0 else 22.0)
		while cx < x + ancho:
			draw_line(Vector2(cx, y - 18.0), Vector2(cx, y), PIEDRA_OSCURA, 2.0)
			cx += 44.0
		y += 18.0
		fila += 1


func saco(base: Vector2, color: Color) -> void:
	draw_colored_polygon(elipse(base, 22.0, 6.0), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(base.x - 15, base.y - 30, 30, 30), color)
	draw_rect(Rect2(base.x - 15, base.y - 30, 30, 7), color.darkened(0.25))
	draw_line(base + Vector2(-15, -14), base + Vector2(15, -14), color.darkened(0.4), 2.0)


func vasija(base: Vector2) -> void:
	draw_colored_polygon(elipse(base, 20.0, 5.0), Color(0, 0, 0, 0.25))
	draw_colored_polygon(elipse(base + Vector2(0, -20), 16.0, 20.0), Color(0.72, 0.36, 0.22))
	draw_rect(Rect2(base.x - 8, base.y - 46, 16, 10), Color(0.72, 0.36, 0.22))
	draw_line(base + Vector2(-14, -22), base + Vector2(14, -22), Color(0.95, 0.85, 0.5), 3.0)


func elipse(centro: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var puntos := PackedVector2Array()
	for i in range(20):
		var angulo: float = TAU * float(i) / 20.0
		puntos.append(centro + Vector2(cos(angulo) * rx, sin(angulo) * ry))
	return puntos
