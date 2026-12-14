extends "res://scripts/escena1/hierba.gd"
# =====================================================================
#  provision.gd  -  Provisiones caídas en el camino (Escena 2)
#  Funciona igual que la hierba medicinal (Rumiñahui la toca y se
#  recoge); cambian el dibujo y la animación al recogerla.
# =====================================================================

const TEXTURA: Texture2D = preload("res://imagenes/provisiones_escena2.png")
const ScriptRecogida = preload("res://scripts/escena2/efecto_provision.gd")

var portador: Node2D = null      # quien la recoge (Rumiñahui)


func _ready() -> void:
	super()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _on_area_entered(area: Area2D) -> void:
	var otro = area.get_parent()
	if otro.es_jugador:
		portador = otro
	super(area)


func _draw() -> void:
	# Resplandor dorado suave y sombra en el suelo
	var brillo: float = 1.0 + sin(tiempo * 3.0) * 0.08
	draw_set_transform(Vector2(0, -4), 0.0, Vector2(brillo, brillo * 0.35))
	draw_circle(Vector2.ZERO, 62.0, Color(1.0, 0.85, 0.35, 0.28))
	draw_circle(Vector2.ZERO, 46.0, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2.ZERO)
	draw_texture(TEXTURA, Vector2(-TEXTURA.get_width() / 2.0, -TEXTURA.get_height()).round())


# Reemplaza el destello de la hierba por una animación propia
func destello() -> void:
	var efecto = ScriptRecogida.new()
	efecto.position = position
	efecto.textura = TEXTURA
	efecto.portador = portador
	get_parent().add_child.call_deferred(efecto)
