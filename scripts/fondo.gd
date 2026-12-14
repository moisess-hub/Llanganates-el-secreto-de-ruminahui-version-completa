extends Node2D
# =====================================================================
#  fondo.gd  -  Dibuja el paisaje de los Llanganates
#  Cielo de amanecer, 3 filas de montañas, neblina en movimiento y suelo.
#  No necesita imágenes: todo se dibuja con formas simples.
# =====================================================================

const ANCHO = 1280.0
const ALTO = 720.0
const LINEA_SUELO = 470.0   # altura (y) donde empieza el suelo

var tema: String = "demo"   # "demo", "paramo" o "campamento" (lo pone main.gd antes de añadirlo)
var datos: Dictionary = {}  # datos del nivel (barrancos, lagunas, fuegos, salida)
var salida_abierta: bool = false
var neblina: Array = []     # lista de "nubes" de neblina
var pastos: Array = []      # posiciones de las matas de pasto (páramo)


func _ready() -> void:
	if datos.has("fondo"):
		crear_pintura()
	# --- Creamos la neblina: 3 capas con 5 nubes cada una ---
	var rangos_y = [[300.0, 430.0], [390.0, 470.0], [480.0, 560.0]]
	var alfas = [0.20, 0.18, 0.12]
	if tema == "paramo":
		alfas = [0.42, 0.40, 0.32]      # neblina mucho más espesa
	for capa in range(3):
		for i in range(5):
			var nube = {}
			nube["capa"] = capa
			nube["x"] = randf() * ANCHO
			nube["y"] = randf_range(rangos_y[capa][0], rangos_y[capa][1])
			nube["rx"] = randf_range(160.0, 300.0)
			nube["ry"] = randf_range(22.0, 38.0)
			nube["vel"] = randf_range(5.0, 14.0)
			nube["alfa"] = alfas[capa]
			neblina.append(nube)

	# --- Matas de pasto repartidas por el suelo ---
	for i in range(70):
		pastos.append(Vector2(randf() * ANCHO, randf_range(485.0, 610.0)))


func _process(delta: float) -> void:
	# Movemos la neblina hacia la derecha, muy despacio
	for nube in neblina:
		nube["x"] += nube["vel"] * delta
		if nube["x"] - nube["rx"] > ANCHO:
			nube["x"] = -nube["rx"]
	queue_redraw()   # pide a Godot que vuelva a dibujar


const VIENTO = """shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float planta = smoothstep(0.02, 0.12, c.g - c.b);
	float flor = smoothstep(0.08, 0.2, c.b - c.g) * step(0.68, UV.y);
	float zona = max(smoothstep(0.6, 0.78, UV.y), (1.0 - smoothstep(0.2, 0.3, UV.x)) * (1.0 - smoothstep(0.3, 0.45, UV.y)));
	float vaiven = sin(TIME * 1.8 + UV.x * 40.0 + UV.y * 25.0) * 0.0025;
	COLOR = texture(TEXTURE, UV + vec2(vaiven * zona * max(planta, flor), 0.0));
}
"""
var pintura: Sprite2D = null


func crear_pintura() -> void:
	# Fondo propio de la escena, detrás de todo; las plantas y flores se mecen
	pintura = Sprite2D.new()
	pintura.texture = Campania.cargar_imagen(datos["fondo"])
	pintura.centered = false
	pintura.show_behind_parent = true
	var material_viento := ShaderMaterial.new()
	material_viento.shader = Shader.new()
	material_viento.shader.code = VIENTO
	pintura.material = material_viento
	add_child(pintura)


func _draw() -> void:
	# Escenario de la hoja de sprites "Andino al amanecer"; cada nivel le da su clima
	var tinte := Color(1, 1, 1)
	if tema == "paramo":
		tinte = Color(0.74, 0.82, 0.95)      # frío del páramo
	elif tema == "campamento":
		tinte = Color(1.0, 0.82, 0.68)       # atardecer con humo
	var con_pintura: bool = datos.has("fondo")
	if not con_pintura:
		draw_texture_rect(textura("escenario"), Rect2(0, 0, ANCHO, ALTO), false, tinte)

	var t: float = Time.get_ticks_msec() / 1000.0
	for i in range(3):
		var x: float = fmod(i * 520.0 + t * (8.0 + i * 3.0), ANCHO + 360.0) - 360.0
		draw_texture(textura("nube"), Vector2(x, 225.0 + i * 45.0), Color(1, 1, 1, 0.45))
	if con_pintura:          # segunda capa de neblina, más grande y en sentido contrario (profundidad)
		tinte = Color(0.85, 0.9, 1.0)
		for i in range(3):
			var x2: float = ANCHO - fmod(i * 610.0 + t * (15.0 + i * 4.0), ANCHO + 720.0)
			draw_texture_rect(textura("nube"), Rect2(x2, 340.0 + i * 30.0, 720, 150), false, Color(1, 1, 1, 0.28))
		for i in range(30):   # motas de polen que flotan
			var mota := Vector2(fmod(i * 97.0 + t * (9.0 + i % 5), ANCHO), 200.0 + fmod(i * 53.0, 390.0) + sin(t + i) * 9.0)
			draw_circle(mota, 1.6, Color(1.0, 0.97, 0.8, 0.55))
	var paso: int = int(t * 5.0)
	if not con_pintura:
		draw_texture(textura("arbol_%d" % (paso % 8)), Vector2(-40, 45), tinte)
		draw_texture(textura("arbol_%d" % ((paso + 3) % 8)), Vector2(1120, 75), tinte)

	dibujar_escenario()       # lagunas, barrancos, salida o tiendas del nivel

	var matas: Array = [Vector2(0, 600), Vector2(1140, 605)]
	if not con_pintura:
		matas.append_array([Vector2(230, 425), Vector2(930, 420)])
	for i in range(matas.size()):
		draw_texture(textura("hierba_%d" % ((paso + i) % 4)), matas[i], tinte)
		draw_texture(textura("flor_%d" % ((paso / 2 + i) % 4)), matas[i] + Vector2(70, 30), tinte)
	for i in range(8):
		var hx: float = fmod(i * 173.0 + t * 35.0, ANCHO)
		var hy: float = 250.0 + fmod(i * 61.0, 250.0) + sin(t * 2.0 + i) * 14.0
		draw_texture(textura("hoja"), Vector2(hx, hy), Color(1, 1, 1, 0.85))
	dibujar_neblina(2)


var cache_texturas: Dictionary = {}   # se guardan: si no, se liberan y salen cuadros blancos


func textura(nombre: String) -> Texture2D:
	if not cache_texturas.has(nombre):
		cache_texturas[nombre] = load("res://sprites/%s.png" % nombre)
	return cache_texturas[nombre]


# ---------------------------------------------------------------------
#  Funciones de ayuda para dibujar
# ---------------------------------------------------------------------

func paleta() -> Array:
	# cielo arriba, cielo abajo, montañas lejos, medio y cerca
	if tema == "paramo":
		return [Color(0.32, 0.38, 0.46), Color(0.8, 0.83, 0.84), Color(0.62, 0.68, 0.74), Color(0.42, 0.5, 0.56), Color(0.2, 0.28, 0.3)]
	if tema == "campamento":
		return [Color(0.1, 0.08, 0.24), Color(0.95, 0.5, 0.3), Color(0.5, 0.36, 0.5), Color(0.3, 0.24, 0.38), Color(0.14, 0.14, 0.2)]
	return [Color(0.17, 0.25, 0.45), Color(0.98, 0.8, 0.6), Color(0.58, 0.62, 0.78), Color(0.36, 0.46, 0.58), Color(0.17, 0.29, 0.28)]


func dibujar_cielo() -> void:
	# Degradado de azul profundo (arriba) a durazno de amanecer (abajo)
	var arriba = paleta()[0]
	var abajo = paleta()[1]
	var franjas = 47
	for i in range(franjas):
		var t = float(i) / float(franjas - 1)
		draw_rect(Rect2(0, i * 10, ANCHO, 11), arriba.lerp(abajo, t))
	if tema == "paramo":
		return      # cielo cubierto: no se ve el sol
	if tema == "campamento":
		# Sol rojo bajando detrás de las montañas
		draw_circle(Vector2(930, 350), 100, Color(1, 0.5, 0.25, 0.18))
		draw_circle(Vector2(930, 350), 62, Color(1, 0.5, 0.25, 0.38))
		draw_circle(Vector2(930, 350), 38, Color(1, 0.72, 0.4))
		return
	# Sol saliendo detrás de las montañas
	draw_circle(Vector2(700, 300), 90, Color(1, 0.9, 0.6, 0.18))
	draw_circle(Vector2(700, 300), 60, Color(1, 0.9, 0.6, 0.35))
	draw_circle(Vector2(700, 300), 34, Color(1, 0.96, 0.82))


func montana(cx: float, ancho: float, alto: float, base_y: float, color: Color) -> void:
	var cima = Vector2(cx, base_y - alto)
	var contorno = PackedVector2Array([
		Vector2(cx - ancho, base_y),
		Vector2(cx - ancho * 0.55, base_y - alto * 0.45),
		Vector2(cx - ancho * 0.3, base_y - alto * 0.62),
		Vector2(cx - ancho * 0.12, base_y - alto * 0.78),
		cima,
		Vector2(cx + ancho * 0.18, base_y - alto * 0.7),
		Vector2(cx + ancho * 0.4, base_y - alto * 0.52),
		Vector2(cx + ancho * 0.65, base_y - alto * 0.3),
		Vector2(cx + ancho, base_y),
	])
	draw_colored_polygon(contorno, color)
	# Lado derecho en sombra, para dar volumen
	var sombra = PackedVector2Array([
		cima,
		Vector2(cx + ancho * 0.18, base_y - alto * 0.7),
		Vector2(cx + ancho * 0.4, base_y - alto * 0.52),
		Vector2(cx + ancho * 0.65, base_y - alto * 0.3),
		Vector2(cx + ancho, base_y),
		Vector2(cx + ancho * 0.05, base_y),
	])
	draw_colored_polygon(sombra, color.darkened(0.18))


func dibujar_suelo() -> void:
	# Suelo con degradado (más oscuro hacia abajo)
	var claro = Color(0.22, 0.35, 0.21)
	var oscuro = Color(0.08, 0.15, 0.10)
	if tema == "paramo":
		claro = Color(0.34, 0.38, 0.26)
		oscuro = Color(0.13, 0.17, 0.13)
	elif tema == "campamento":
		claro = Color(0.33, 0.24, 0.17)
		oscuro = Color(0.11, 0.08, 0.07)
	var franjas = 25
	for i in range(franjas):
		var t = float(i) / float(franjas - 1)
		draw_rect(Rect2(0, LINEA_SUELO + i * 10, ANCHO, 11), claro.lerp(oscuro, t))
	# Claro de tierra donde ocurre el combate
	draw_colored_polygon(elipse(Vector2(640, 555), 560, 70), Color(0.42, 0.34, 0.2, 0.45))
	# Matas de pasto (color paja)
	var paja = Color(0.78, 0.7, 0.36)
	for p in pastos:
		draw_line(p, p + Vector2(-4, -9), paja, 2.0)
		draw_line(p, p + Vector2(0, -13), paja, 2.0)
		draw_line(p, p + Vector2(4, -9), paja, 2.0)


func dibujar_neblina(capa: int) -> void:
	for nube in neblina:
		if nube["capa"] != capa:
			continue
		var color = Color(0.95, 0.96, 1.0, nube["alfa"])
		var centro = Vector2(nube["x"], nube["y"])
		var rx = nube["rx"]
		var ry = nube["ry"]
		# Tres óvalos superpuestos hacen una nube más suave
		draw_colored_polygon(elipse(centro, rx, ry), color)
		draw_colored_polygon(elipse(centro + Vector2(rx * 0.25, -ry * 0.3), rx * 0.6, ry * 0.7), color)
		draw_colored_polygon(elipse(centro + Vector2(-rx * 0.3, ry * 0.2), rx * 0.5, ry * 0.6), color)


func elipse(centro: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var puntos = PackedVector2Array()
	for i in range(24):
		var angulo = TAU * float(i) / 24.0
		puntos.append(centro + Vector2(cos(angulo) * rx, sin(angulo) * ry))
	return puntos


func planta(x: float, y: float, escala: float) -> void:
	# Una planta de páramo: tronco y hojas largas en abanico
	var tronco = Color(0.35, 0.25, 0.15)
	var hoja = Color(0.55, 0.62, 0.35)
	draw_rect(Rect2(x - 4 * escala, y - 40 * escala, 8 * escala, 40 * escala), tronco)
	var cima = Vector2(x, y - 40 * escala)
	for i in range(9):
		var angulo = deg_to_rad(-160.0 + i * 17.5)
		var punta = cima + Vector2(cos(angulo), sin(angulo)) * 42.0 * escala
		draw_line(cima, punta, hoja, 3.0 * escala)


# ---------------------------------------------------------------------
#  Elementos propios de cada nivel (la demo original no añade nada)
# ---------------------------------------------------------------------

func dibujar_escenario() -> void:
	if tema == "paramo":
		for l in datos.get("lagunas", []):
			dibujar_laguna(l[0], l[1], l[2])
		for r in datos.get("barrancos", []):
			dibujar_barranco(r)
		dibujar_salida(datos["salida"])
		planta(30, 600, 0.8)
		planta(470, 478, 0.55)
		planta(740, 482, 0.5)
		planta(1010, 480, 0.55)
	elif tema == "campamento":
		dibujar_tienda(Vector2(90, 484), 1.1, Color(0.62, 0.34, 0.22), false)
		dibujar_tienda(Vector2(300, 478), 0.9, Color(0.4, 0.45, 0.55), false)
		dibujar_tienda(Vector2(780, 480), 1.0, Color(0.55, 0.3, 0.2), true)     # una tienda arde
		dibujar_tienda(Vector2(1190, 486), 1.1, Color(0.35, 0.4, 0.5), false)
		for f in datos.get("fuegos", []):
			dibujar_fogata(f)


func dibujar_laguna(centro: Vector2, rx: float, ry: float) -> void:
	# Laguna helada: agua azul pálida con brillo y borde blanco
	draw_colored_polygon(elipse(centro, rx + 6.0, ry + 4.0), Color(0.85, 0.93, 0.96, 0.8))
	draw_colored_polygon(elipse(centro, rx, ry), Color(0.5, 0.72, 0.8, 0.95))
	draw_colored_polygon(elipse(centro + Vector2(-rx * 0.18, -ry * 0.25), rx * 0.55, ry * 0.4), Color(0.75, 0.9, 0.95, 0.55))


func dibujar_barranco(r: Rect2) -> void:
	# Grieta oscura con borde irregular
	draw_rect(r, Color(0.05, 0.04, 0.05, 0.95))
	var borde = Color(0.45, 0.28, 0.2)
	var x = r.position.x
	while x < r.end.x:
		var salto = 4.0 + fmod(x * 7.0, 9.0)
		draw_line(Vector2(x, r.position.y), Vector2(x + 12.0, r.position.y + salto), borde, 3.0)
		draw_line(Vector2(x, r.end.y), Vector2(x + 12.0, r.end.y - salto), borde, 3.0)
		x += 12.0
	draw_line(r.position, Vector2(r.position.x, r.end.y), borde, 3.0)
	draw_line(Vector2(r.end.x, r.position.y), r.end, borde, 3.0)


func dibujar_salida(pos: Vector2) -> void:
	# Dos postes y un arco; se enciende cuando los exploradores han caído
	var color = Color(1.0, 0.88, 0.4) if salida_abierta else Color(0.4, 0.4, 0.45)
	if salida_abierta:
		var brillo = 0.28 + sin(float(Time.get_ticks_msec()) / 250.0) * 0.08
		draw_colored_polygon(elipse(pos + Vector2(0, -50), 55.0, 92.0), Color(1.0, 0.9, 0.5, brillo))
	draw_rect(Rect2(pos.x - 46, pos.y - 104, 10, 104), color.darkened(0.2))
	draw_rect(Rect2(pos.x + 36, pos.y - 104, 10, 104), color.darkened(0.2))
	draw_rect(Rect2(pos.x - 50, pos.y - 112, 100, 10), color)


func dibujar_tienda(pos: Vector2, escala: float, color: Color, ardiendo: bool) -> void:
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-56, 0) * escala, pos + Vector2(56, 0) * escala, pos + Vector2(0, -78) * escala]), color)
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-15, 0) * escala, pos + Vector2(15, 0) * escala, pos + Vector2(0, -42) * escala]), color.darkened(0.55))
	if ardiendo:
		var t = float(Time.get_ticks_msec()) / 1000.0
		for i in range(4):
			var fx = -34.0 + float(i) * 23.0
			var alto = 36.0 + sin(t * 8.0 + float(i) * 1.7) * 9.0
			draw_colored_polygon(PackedVector2Array([pos + Vector2(fx - 10, -14) * escala, pos + Vector2(fx + 10, -14) * escala, pos + Vector2(fx, -14 - alto) * escala]), Color(1.0, 0.45, 0.1, 0.9))
			draw_colored_polygon(PackedVector2Array([pos + Vector2(fx - 5, -14) * escala, pos + Vector2(fx + 5, -14) * escala, pos + Vector2(fx, -14 - alto * 0.55) * escala]), Color(1.0, 0.85, 0.35, 0.95))
		draw_colored_polygon(elipse(pos + Vector2(0, -90) * escala, 40.0, 26.0), Color(0.2, 0.18, 0.2, 0.35))     # humo


func dibujar_fogata(pos: Vector2) -> void:
	# Fogata del campamento: quema a quien se acerca (radio 34)
	var t = float(Time.get_ticks_msec()) / 1000.0
	draw_colored_polygon(elipse(pos + Vector2(0, -10), 60.0, 22.0), Color(1.0, 0.55, 0.15, 0.16))
	draw_polyline(elipse(pos, 34.0, 11.0) + PackedVector2Array([pos + Vector2(34, 0)]), Color(1.0, 0.5, 0.2, 0.55), 2.0)
	draw_line(pos + Vector2(-16, 2), pos + Vector2(16, -5), Color(0.3, 0.18, 0.08), 6.0)
	draw_line(pos + Vector2(16, 2), pos + Vector2(-16, -5), Color(0.3, 0.18, 0.08), 6.0)
	var alto = 34.0 + sin(t * 9.0 + pos.x) * 6.0
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-13, -4), pos + Vector2(13, -4), pos + Vector2(0, -alto)]), Color(1.0, 0.48, 0.12))
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-7, -4), pos + Vector2(7, -4), pos + Vector2(0, -alto * 0.6)]), Color(1.0, 0.86, 0.35))
