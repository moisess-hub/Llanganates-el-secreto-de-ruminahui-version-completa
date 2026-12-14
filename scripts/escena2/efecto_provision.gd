extends Node2D
# =====================================================================
#  efecto_provision.gd  -  Animación al recoger provisiones (Escena 2)
#  1) las provisiones saltan y sueltan granos de maíz
#  2) vuelan hasta Rumiñahui haciéndose pequeñas
#  3) estrellas doradas suben a su alrededor
# =====================================================================

const SALTO = 0.35
const LLEGADA = 0.8
const DURACION = 1.35

var textura: Texture2D
var portador: Node2D = null
var t: float = 0.0
var meta: Vector2 = Vector2(0, -60)
var granos: Array = []


func _ready() -> void:
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in range(22):
		granos.append({
			"vel": Vector2(randf_range(-130.0, 130.0), randf_range(-260.0, -110.0)),
			"color": [Color(1.0, 0.82, 0.15), Color(1.0, 0.62, 0.1), Color(0.76, 0.5, 0.25)][i % 3],
		})


func _process(delta: float) -> void:
	t += delta
	if is_instance_valid(portador):
		meta = portador.position + Vector2(0, -60) - position
	if t >= DURACION:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	# Onda dorada en el suelo
	if t < 0.5:
		var k: float = t / 0.5
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
		draw_arc(Vector2.ZERO, 20.0 + 90.0 * k, 0.0, TAU, 40, Color(1.0, 0.85, 0.3, 1.0 - k), 6.0)
		draw_set_transform(Vector2.ZERO)

	# Granos de maíz que saltan y caen
	if t < 0.7:
		for g in granos:
			var p: Vector2 = Vector2(0, -35) + g["vel"] * t + Vector2(0, 450.0 * t * t)
			var c: Color = g["color"]
			c.a = clampf((0.7 - t) / 0.25, 0.0, 1.0)
			draw_rect(Rect2(p.round(), Vector2(5, 5)), c)

	# Las provisiones saltan y vuelan hacia Rumiñahui
	if t < LLEGADA:
		var pos: Vector2
		var escala: Vector2
		if t < SALTO:
			var k: float = t / SALTO
			pos = Vector2(0, -55.0 * sin(k * PI * 0.5))
			var estira: float = sin(k * PI) * 0.25
			escala = Vector2(1.0 - estira, 1.0 + estira)
		else:
			var k: float = (t - SALTO) / (LLEGADA - SALTO)
			pos = Vector2(0, -55).lerp(meta, k * k) + Vector2(0, -50.0 * sin(k * PI))
			escala = Vector2.ONE * lerpf(1.0, 0.15, k)
		draw_set_transform(pos, 0.0, escala)
		draw_texture(textura, Vector2(-textura.get_width() / 2.0, -textura.get_height()))
		draw_set_transform(Vector2.ZERO)
	else:
		# Estrellas doradas que suben alrededor de Rumiñahui
		var k: float = (t - LLEGADA) / (DURACION - LLEGADA)
		for i in range(8):
			var angulo: float = TAU * float(i) / 8.0 + k * 2.5
			var p: Vector2 = meta + Vector2(cos(angulo) * (25.0 + 35.0 * k), sin(angulo) * 20.0 - 70.0 * k)
			estrella(p, 9.0 * (1.0 - k) + 2.0, Color(1.0, 0.9, 0.4, 1.0 - k))


func estrella(centro: Vector2, r: float, color: Color) -> void:
	draw_line(centro - Vector2(r, 0), centro + Vector2(r, 0), color, 3.0)
	draw_line(centro - Vector2(0, r), centro + Vector2(0, r), color, 3.0)
