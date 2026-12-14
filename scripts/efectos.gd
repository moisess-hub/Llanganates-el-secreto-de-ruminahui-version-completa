extends Node2D
# =====================================================================
#  efectos.gd  -  Efectos visuales de combate (se dibujan con formas)
#
#  main.gd crea UN solo nodo de este tipo, encima de los personajes, y
#  personaje.gd le pide efectos con estas funciones:
#     anillo()  onda expansiva sobre el suelo (círculo que crece)
#     alas()    alas de cóndor que se abren (Golpe del Cóndor)
#     arco()    estela curva del golpe de lanza
#     chispas() partículas que salen disparadas
#  Cada efecto vive unos instantes y se borra solo.
# =====================================================================

const RATIO_Y = 0.55      # el suelo se ve "aplastado": los círculos son elipses

var lista: Array = []


func anillo(pos: Vector2, radio: float, color: Color, dur: float = 0.5, grosor: float = 6.0, radio_inicial: float = 10.0) -> void:
	lista.append({"tipo": "anillo", "pos": pos, "r0": radio_inicial, "r1": radio, "color": color, "dur": dur, "t": 0.0, "grosor": grosor})


func alas(pos: Vector2, radio: float, color: Color, dur: float = 0.6) -> void:
	lista.append({"tipo": "alas", "pos": pos, "r1": radio, "color": color, "dur": dur, "t": 0.0})


func arco(pos: Vector2, direccion: int, color: Color, dur: float = 0.22, radio: float = 72.0, grosor: float = 9.0) -> void:
	lista.append({"tipo": "arco", "pos": pos, "dir": direccion, "r1": radio, "color": color, "dur": dur, "t": 0.0, "grosor": grosor})


func chispas(pos: Vector2, color: Color, cantidad: int = 8, velocidad: float = 240.0, dur: float = 0.45, gravedad: float = 520.0) -> void:
	var particulas = []
	for i in range(cantidad):
		var ang = randf() * TAU
		var v = Vector2(cos(ang), sin(ang)) * randf_range(0.4, 1.0) * velocidad
		particulas.append(v)
	lista.append({"tipo": "chispas", "pos": pos, "parts": particulas, "color": color, "dur": dur, "t": 0.0, "grav": gravedad})


func _process(delta: float) -> void:
	for i in range(lista.size() - 1, -1, -1):
		lista[i]["t"] += delta
		if lista[i]["t"] >= lista[i]["dur"]:
			lista.remove_at(i)
	queue_redraw()


func _draw() -> void:
	for e in lista:
		var k: float = clampf(e["t"] / e["dur"], 0.0, 1.0)
		var salida: float = 1.0 - pow(1.0 - k, 3.0)      # empieza rápido y frena
		var c: Color = e["color"]
		match e["tipo"]:
			"anillo":
				var r: float = lerpf(e["r0"], e["r1"], salida)
				draw_set_transform(e["pos"], 0.0, Vector2(1.0, RATIO_Y))
				draw_circle(Vector2.ZERO, r, Color(c.r, c.g, c.b, 0.14 * (1.0 - k)))
				draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(c.r, c.g, c.b, 0.95 * (1.0 - k)), maxf(1.5, e["grosor"] * (1.0 - 0.6 * k)))
			"alas":
				draw_set_transform(e["pos"], 0.0, Vector2.ONE)
				dibujar_alas(e["r1"] * salida, c, 1.0 - k)
			"arco":
				var mitad: float = deg_to_rad(68.0)
				var centro_ang: float = 0.0 if e["dir"] == 1 else PI
				var avance: float = minf(1.0, k * 2.6)
				var a0: float = centro_ang - mitad
				var a1: float = a0 + mitad * 2.0 * avance
				draw_set_transform(e["pos"], 0.0, Vector2.ONE)
				draw_arc(Vector2(-e["dir"] * 18.0, 0.0), e["r1"], a0, a1, 24, Color(c.r, c.g, c.b, 0.9 * (1.0 - k)), maxf(2.0, e["grosor"] * (1.0 - k)))
				draw_arc(Vector2(-e["dir"] * 18.0, 0.0), e["r1"] - 7.0, a0, a1, 24, Color(1, 1, 1, 0.5 * (1.0 - k)), 2.0)
			"chispas":
				draw_set_transform(e["pos"], 0.0, Vector2.ONE)
				for v in e["parts"]:
					var p: Vector2 = v * e["t"] + Vector2(0.0, e["grav"] * e["t"] * e["t"] * 0.5)
					draw_circle(p, 1.5 + 2.5 * (1.0 - k), Color(c.r, c.g, c.b, 1.0 - k))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func dibujar_alas(extension: float, color: Color, alfa: float) -> void:
	# Dos alas de plumas que se abren a los lados, a la altura del pecho
	if extension < 6.0:
		return
	for lado in [-1.0, 1.0]:
		var base = Vector2(lado * 12.0, -72.0)
		for f in range(5):
			var ang = deg_to_rad(-34.0 + f * 17.0)
			var largo = extension * (1.0 - f * 0.1)
			var punta = base + Vector2(cos(ang) * lado, sin(ang)) * largo
			var perp = Vector2(-sin(ang) * lado, cos(ang)).normalized() * 9.0
			draw_colored_polygon(PackedVector2Array([base + perp, punta, base - perp]), Color(color.r, color.g, color.b, 0.55 * alfa))
			draw_line(base, punta, Color(1, 1, 1, 0.55 * alfa), 2.0)
