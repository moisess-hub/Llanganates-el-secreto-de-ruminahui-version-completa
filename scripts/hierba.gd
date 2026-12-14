extends Area2D
# =====================================================================
#  hierba.gd  -  Hierba medicinal del suelo
#  Es un Area2D (una zona de colisión). Cuando Rumiñahui la toca,
#  avisa con la señal "recogida" y desaparece. main.gd cura al escuadrón.
# =====================================================================

signal recogida

var tiempo: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1          # ve los cuerpos de los héroes (capa 1)
	var forma = CollisionShape2D.new()
	var circulo = CircleShape2D.new()
	circulo.radius = 30.0
	forma.shape = circulo
	forma.position = Vector2(0, -15)
	add_child(forma)
	area_entered.connect(_on_area_entered)
	tiempo = randf() * 6.0


func _on_area_entered(area: Area2D) -> void:
	var otro = area.get_parent()      # el personaje dueño de ese cuerpo
	if otro.es_jugador:               # solo Rumiñahui puede recogerla
		destello()
		recogida.emit()
		queue_free()


func _process(delta: float) -> void:
	tiempo += delta
	queue_redraw()


var cache_cuadros: Dictionary = {}    # se guardan: si no, se liberan y salen cuadros blancos


func cuadro(i: int) -> Texture2D:
	if not cache_cuadros.has(i):
		cache_cuadros[i] = load("res://sprites/curacion_%d.png" % i)
	return cache_cuadros[i]


func _draw() -> void:
	# Planta de la hoja "curación": remolino suave en bucle
	draw_texture(cuadro(int(tiempo * 7.0) % 7), Vector2(-40, -80))


func destello() -> void:
	# Al recogerla: la animación completa crece y se desvanece
	var marcos := SpriteFrames.new()
	marcos.set_animation_loop("default", false)
	marcos.set_animation_speed("default", 12.0)
	for i in range(8):
		marcos.add_frame("default", cuadro(i))
	var efecto := AnimatedSprite2D.new()
	efecto.sprite_frames = marcos
	efecto.position = position + Vector2(0, -60)
	efecto.scale = Vector2(1.7, 1.7)
	efecto.z_index = 2
	efecto.animation_finished.connect(efecto.queue_free)
	get_parent().add_child.call_deferred(efecto)
	efecto.play.call_deferred("default")
