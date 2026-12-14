extends Node2D
# Combate en tiempo real. Los ataques se activan al tocarse (por distancia).

var heroe: Dictionary
var aliados: Array = []
var enemigos: Array = []
var energia := 100.0
var proteger := 0.0
var neblina := 0.0
var terminado := false
var barra_vida: ProgressBar
var barra_energia: ProgressBar
var info: Label
var final_box: VBoxContainer
var final_texto: Label
var capa: Node2D
var velo: ColorRect

func _ready() -> void:
	var pantalla := get_viewport_rect().size
	var fondo: Sprite2D = $"FondoMontaña"
	var t := fondo.texture.get_size()
	fondo.scale = Vector2.ONE * maxf(pantalla.x / t.x, pantalla.y / t.y)
	$Personajes.scale = Vector2.ONE
	heroe = _unidad($"Personajes/Rumiñahui", 200, 25, 220.0, Vector2(220, 500), 130.0)
	var i := 0
	for n in ["Acompañante1", "Acompañante2", "Acompañante3", "Acompañante4"]:
		var a := _unidad(get_node("Personajes/" + n), 90, 10, 150.0, Vector2(110 + (i % 2) * 40, 390 + i * 80), 100.0)
		a["casa"] = a.nodo.position - heroe.nodo.position
		aliados.append(a)
		i += 1
	for j in 5:
		var nodo := Node2D.new()
		nodo.draw.connect(_dibujar_espanol.bind(nodo))
		$Personajes.add_child(nodo)
		enemigos.append(_unidad(nodo, 90, 9, 75.0 + j * 8, Vector2(pantalla.x - 120 - (j % 2) * 90, 330 + j * 75), 0.0))
	velo = ColorRect.new()
	velo.size = pantalla
	velo.color = Color(0.85, 0.9, 0.95, 0.35)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	velo.visible = false
	add_child(velo)
	capa = Node2D.new()
	capa.draw.connect(_dibujar_barras)
	add_child(capa)
	_crear_interfaz()

func _unidad(nodo: Node2D, vida: int, dano: int, vel: float, pos: Vector2, alto: float) -> Dictionary:
	nodo.position = pos
	if nodo is CollisionObject2D:
		nodo.collision_layer = 0
		nodo.collision_mask = 0
		var s: Sprite2D = nodo.get_node("Sprite2D")
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.scale = Vector2.ONE * (alto / s.texture.get_height())
	return {"nodo": nodo, "vida": vida, "max": vida, "dano": dano, "vel": vel, "espera": 0.0}

func _dibujar_espanol(n: Node2D) -> void:
	n.draw_rect(Rect2(-18, -20, 36, 50), Color("5b6470"))
	n.draw_rect(Rect2(-15, 30, 11, 22), Color("3a2c20"))
	n.draw_rect(Rect2(4, 30, 11, 22), Color("3a2c20"))
	n.draw_circle(Vector2(0, -33), 14, Color("d9a679"))
	n.draw_circle(Vector2(0, -42), 14, Color("aeb6bf"))
	n.draw_rect(Rect2(-22, -44, 44, 6), Color("aeb6bf"))
	n.draw_line(Vector2(-18, 5), Vector2(-48, -25), Color("e5e9ee"), 5.0)

func _crear_interfaz() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var caja := VBoxContainer.new()
	caja.position = Vector2(20, 16)
	ui.add_child(caja)
	barra_vida = _barra(caja, "Vida de Rumiñahui", Color("b7352b"), 200)
	barra_energia = _barra(caja, "Energía", Color("e0b43c"), 100)
	info = Label.new()
	info.add_theme_constant_override("outline_size", 5)
	info.add_theme_color_override("font_outline_color", Color.BLACK)
	caja.add_child(info)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(centro)
	final_box = VBoxContainer.new()
	final_box.visible = false
	centro.add_child(final_box)
	final_texto = Label.new()
	final_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	final_texto.add_theme_font_size_override("font_size", 56)
	final_texto.add_theme_constant_override("outline_size", 10)
	final_texto.add_theme_color_override("font_outline_color", Color.BLACK)
	final_box.add_child(final_texto)
	for par in [["REINTENTAR", "res://escena_1.tscn"], ["MENÚ PRINCIPAL", "res://main_menu.tscn"]]:
		var b := Button.new()
		b.text = par[0]
		b.pressed.connect(get_tree().change_scene_to_file.bind(par[1]))
		RpgTheme.apply_button(b)
		final_box.add_child(b)

func _barra(padre: Node, titulo: String, color: Color, maximo: float) -> ProgressBar:
	var l := Label.new()
	l.text = titulo
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	padre.add_child(l)
	var p := ProgressBar.new()
	p.max_value = maximo
	p.custom_minimum_size = Vector2(280, 22)
	p.show_percentage = false
	var relleno := StyleBoxFlat.new()
	relleno.bg_color = color
	p.add_theme_stylebox_override("fill", relleno)
	padre.add_child(p)
	return p

func _process(delta: float) -> void:
	if terminado:
		return
	energia = minf(100.0, energia + 8.0 * delta)
	proteger = maxf(0.0, proteger - delta)
	neblina = maxf(0.0, neblina - delta)
	velo.visible = neblina > 0.0
	_mover_heroe(delta)
	for a in aliados:
		if a.vida > 0:
			_ia_aliado(a, delta)
	for e in enemigos:
		if e.vida > 0:
			_ia_enemigo(e, delta)
	barra_vida.value = heroe.vida
	barra_energia.value = energia
	var vivos := enemigos.filter(func(e): return e.vida > 0).size()
	info.text = "Enemigos: %d\nWASD/flechas: mover  ESPACIO: atacar\nQ: curar (30)  E: proteger (25)  R: neblina (40)  ESC: menú" % vivos
	capa.queue_redraw()
	if heroe.vida <= 0:
		_terminar("DERROTA", 130.0)
	elif vivos == 0:
		_terminar("¡VICTORIA!", 660.0)

func _mover_heroe(delta: float) -> void:
	var d := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	var nodo: Node2D = heroe.nodo
	var limite := get_viewport_rect().size - Vector2(40, 60)
	nodo.position = (nodo.position + d.normalized() * heroe.vel * delta).clamp(Vector2(40, 220), limite)
	heroe.espera -= delta
	if Input.is_physical_key_pressed(KEY_SPACE) and heroe.espera <= 0.0:
		heroe.espera = 0.45
		_sonido(220.0)
		for e in enemigos:
			if e.vida > 0 and nodo.position.distance_to(e.nodo.position) < 110.0:
				_herir(e, heroe.dano)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE:
		get_tree().change_scene_to_file("res://main_menu.tscn")
	if terminado:
		return
	if event.physical_keycode == KEY_Q and energia >= 30.0:
		energia -= 30.0
		for u in [heroe] + aliados:
			if u.vida > 0:
				u.vida = mini(u.max, u.vida + 30)
		_sonido(660.0)
	elif event.physical_keycode == KEY_E and energia >= 25.0:
		energia -= 25.0
		proteger = 5.0
		_sonido(440.0)
	elif event.physical_keycode == KEY_R and energia >= 40.0:
		energia -= 40.0
		neblina = 6.0
		_sonido(330.0)

func _mas_cercano(desde: Vector2, lista: Array) -> Dictionary:
	var mejor := {}
	var distancia := INF
	for u in lista:
		if u.vida > 0 and desde.distance_to(u.nodo.position) < distancia:
			mejor = u
			distancia = desde.distance_to(u.nodo.position)
	return mejor

func _ia_aliado(a: Dictionary, delta: float) -> void:
	a.espera -= delta
	var objetivo := _mas_cercano(a.nodo.position, enemigos)
	if not objetivo.is_empty() and a.nodo.position.distance_to(objetivo.nodo.position) < 250.0:
		_perseguir(a, objetivo, delta)
	else:
		a.nodo.position = a.nodo.position.move_toward(heroe.nodo.position + a.casa, a.vel * delta)

func _ia_enemigo(e: Dictionary, delta: float) -> void:
	e.espera -= delta
	var objetivo := _mas_cercano(e.nodo.position, [heroe] + aliados)
	if not objetivo.is_empty():
		_perseguir(e, objetivo, delta)

func _perseguir(u: Dictionary, o: Dictionary, delta: float) -> void:
	if u.nodo.position.distance_to(o.nodo.position) > 60.0:
		u.nodo.position = u.nodo.position.move_toward(o.nodo.position, u.vel * delta)
	elif u.espera <= 0.0:
		u.espera = 1.1
		var es_enemigo := u in enemigos
		if es_enemigo and neblina > 0.0 and randf() < 0.6:
			return
		var victima := o
		if es_enemigo and proteger > 0.0 and o == heroe:
			var escudo := _mas_cercano(heroe.nodo.position, aliados)
			if not escudo.is_empty():
				victima = escudo
		_herir(victima, u.dano)
		_sonido(150.0)

func _herir(u: Dictionary, dano: int) -> void:
	u.vida = maxi(0, u.vida - dano)
	var n: Node2D = u.nodo
	n.modulate = Color(1, 0.35, 0.3)
	create_tween().tween_property(n, "modulate", Color.WHITE, 0.25)
	if u.vida == 0:
		n.hide()

func _dibujar_barras() -> void:
	for u in [heroe] + aliados + enemigos:
		if u.vida > 0:
			var p: Vector2 = u.nodo.position + Vector2(-30, -76)
			capa.draw_rect(Rect2(p, Vector2(60, 7)), Color(0, 0, 0, 0.7))
			var color := Color("c0392b") if u in enemigos else Color("43a047")
			capa.draw_rect(Rect2(p, Vector2(60.0 * u.vida / u.max, 7)), color)

func _terminar(texto: String, tono: float) -> void:
	terminado = true
	final_texto.text = texto
	final_box.visible = true
	_sonido(tono)

func _sonido(frecuencia: float) -> void:
	var datos := PackedByteArray()
	datos.resize(2205)
	for i in datos.size():
		var v := int(sin(TAU * frecuencia * i / 22050.0) * 50.0 * (1.0 - float(i) / datos.size()))
		datos.encode_s8(i, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = 22050
	wav.data = datos
	var p := AudioStreamPlayer.new()
	p.stream = wav
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
