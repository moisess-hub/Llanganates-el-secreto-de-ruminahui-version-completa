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


# --- Efectos de los poderes del escuadrón ---
# claves = [[segundo, punto], ...]; punto es un Vector2 o [personaje, desfase] para seguirlo
func espiritu(forma: String, claves: Array, escala: float) -> void:
	var ini: Vector2 = claves[0][1]
	lista.append({"tipo": "ave", "forma": forma, "claves": claves, "escala": escala, "pos": ini, "dir": 1.0, "rastro": 0.0, "dur": claves[-1][0], "t": 0.0, "color": Color(1.0, 0.82, 0.25)})


func viento(pos: Vector2, radio: float, dur: float = 0.7) -> void:
	lista.append({"tipo": "viento", "pos": pos, "r1": radio, "color": Color(0.9, 1.0, 1.0), "dur": dur, "t": 0.0})


func zarpazo(pos: Vector2, color: Color) -> void:
	lista.append({"tipo": "zarpazo", "pos": pos, "color": color, "dur": 0.45, "t": 0.0})


func plumas(pos: Vector2, color: Color, cantidad: int) -> void:
	var partes = []
	for i in range(cantidad):
		partes.append([Vector2(randf_range(-150, 150), randf_range(-160, 40)), randf() * TAU])
	lista.append({"tipo": "plumas", "pos": pos, "parts": partes, "color": color, "dur": 1.2, "t": 0.0})


func punto_clave(p) -> Vector2:
	if p is Vector2:
		return p
	return p[0].position + p[1] if is_instance_valid(p[0]) else Vector2(640, 400)


func mover_ave(e: Dictionary) -> void:
	var claves: Array = e["claves"]
	for i in range(1, claves.size()):
		if e["t"] <= claves[i][0]:
			var k: float = clampf((e["t"] - claves[i - 1][0]) / (claves[i][0] - claves[i - 1][0]), 0.0, 1.0)
			var nueva: Vector2 = punto_clave(claves[i - 1][1]).lerp(punto_clave(claves[i][1]), k * k * (3.0 - 2.0 * k))
			if absf(nueva.x - e["pos"].x) > 0.5:
				e["dir"] = signf(nueva.x - e["pos"].x)
			e["pos"] = nueva
			break
	e["rastro"] += 1.0
	if int(e["rastro"]) % 5 == 0:
		chispas(e["pos"], e["color"], 3, 70.0, 0.5, 120.0)


func dibujar_ave(e: Dictionary) -> void:
	var halcon: bool = e["forma"] == "halcon"
	var alfa: float = minf(1.0, e["t"] / 0.2) * clampf((e["dur"] - e["t"]) / 0.3, 0.0, 1.0)
	var punta_y: float = -72.0 + 38.0 * sin(e["t"] * 13.0)
	for capa in [[1.16, 0.25], [1.0, 0.85]]:
		var c: Color = e["color"]
		c.a = alfa * capa[1]
		var luz := Color(1.0, 0.97, 0.75, c.a)
		draw_set_transform(e["pos"], 0.0, Vector2(e["dir"], 1.0) * float(e["escala"]) * capa[0])
		for ala in [[-1.0, 0.7], [1.0, 1.0]]:          # ala del fondo y ala de delante
			var punta := Vector2(-55.0 if halcon else -18.0, punta_y * ala[1]) + Vector2(-20.0 * ala[0], 0.0)
			var ca := Color(c.r, c.g, c.b, c.a * ala[1])
			draw_colored_polygon(PackedVector2Array([Vector2(24, -4), punta, Vector2(-30 if halcon else -52, 0)]), ca)
			if not halcon:
				for i in range(5):                     # plumas primarias del cóndor
					draw_line(punta.lerp(Vector2(-52, 0), i * 0.12), punta + Vector2(-20 - i * 13, -14 + i * 11), ca, 7.0)
		var cuerpo := PackedVector2Array()
		for i in range(16):
			cuerpo.append(Vector2(cos(TAU * i / 16.0) * 38.0, sin(TAU * i / 16.0) * (10.0 if halcon else 14.0)))
		draw_colored_polygon(cuerpo, c)
		draw_colored_polygon(PackedVector2Array([Vector2(-32, -4), Vector2(-74, -16), Vector2(-68, 14)]), c)
		draw_circle(Vector2(40, -8), 11.0, luz if not halcon else c)
		draw_colored_polygon(PackedVector2Array([Vector2(48, -14), Vector2(66, -4), Vector2(48, -2)]), luz)
		draw_circle(Vector2(43, -11), 2.5, Color(0.35, 0.15, 0.0, c.a))


func _process(delta: float) -> void:
	for i in range(lista.size() - 1, -1, -1):
		lista[i]["t"] += delta
		if lista[i]["tipo"] == "ave":
			mover_ave(lista[i])
		if lista[i]["t"] >= lista[i]["dur"]:
			lista.remove_at(i)
	queue_redraw()


func _draw() -> void:
	for e in lista:
		var k: float = clampf(e["t"] / e["dur"], 0.0, 1.0)
		var salida: float = 1.0 - pow(1.0 - k, 3.0)      # empieza rápido y frena
		var c: Color = e["color"]
		match e["tipo"]:
			"ave":
				dibujar_ave(e)
			"viento":
				draw_set_transform(e["pos"], 0.0, Vector2(1.0, RATIO_Y))
				for i in range(18):
					var a: float = TAU * i / 18.0
					var rv: float = e["r1"] * salida * (0.7 + 0.3 * float(i % 3) / 2.0)
					draw_arc(Vector2.ZERO, maxf(5.0, rv), a, a + 0.3, 8, Color(c.r, c.g, c.b, 1.0 - k), 4.0)
					draw_line(Vector2.from_angle(a) * rv * 0.6, Vector2.from_angle(a + 0.12) * rv, Color(c.r, c.g, c.b, 0.6 * (1.0 - k)), 2.0)
			"zarpazo":
				draw_set_transform(e["pos"], 0.0, Vector2.ONE)
				for i in range(-1, 2):
					var a0 := Vector2(-34 + i * 22, -44)
					var a1 := a0.lerp(a0 + Vector2(44, 88), minf(1.0, k * 3.0))
					draw_line(a0, a1, Color(c.r, c.g, c.b, 1.0 - k), 10.0 * (1.0 - k) + 2.0)
					draw_line(a0, a1, Color(1, 1, 1, 1.0 - k), 3.0)
			"plumas":
				draw_set_transform(e["pos"], 0.0, Vector2.ONE)
				for pl in e["parts"]:
					var pp: Vector2 = pl[0] * salida + Vector2(sin(e["t"] * 6.0 + pl[1]) * 14.0, e["t"] * 60.0)
					var eje := Vector2.from_angle(pl[1] + e["t"] * 3.0) * 11.0
					draw_line(pp - eje, pp + eje, Color(c.r, c.g, c.b, 1.0 - k), 5.0)
					draw_line(pp - eje, pp + eje, Color(1, 1, 1, 1.0 - k), 1.5)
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
