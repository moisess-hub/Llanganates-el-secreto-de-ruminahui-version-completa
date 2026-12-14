extends Control

@onready var label_texto: Label = $Label

var pantallas := [
	"En el corazón de los Andes, el oro nunca fue solo riqueza: era el sudor del sol, un símbolo sagrado reservado para los templos y el Inca.",
	"En el año 1532, los españoles llegaron a Cajamarca. Atahualpa, recién vencedor de una guerra entre hermanos, fue emboscado y capturado frente a miles de sus guerreros.",
	"Para recuperar su libertad, ofreció llenar un cuarto de oro y dos de plata. El pueblo obedeció. Caravanas enteras cruzaron montañas y quebradas cargando el tributo.",
	"Pero la promesa era una trampa. El rescate se pagó y, aun así, el Inca fue ejecutado. La noticia corrió como fuego frío entre los suyos: confiaron en una palabra que nunca existió.",
	"Las caravanas que aún caminaban hacia Cajamarca se detuvieron. Miles de piezas sagradas quedaron a la deriva, entre los Andes y un enemigo que no conoce la palabra \"suficiente\".",
	"Un general decidió que el sol no volvería a ser entregado a quienes lo habían traicionado. Su nombre era Rumiñahui, \"Cara de Piedra\". Y el oro desapareció.",
	"LLANGANATES:\nEL SECRETO DE RUMIÑAHUI"
]

var indice := 0
var terminada := false

func _ready() -> void:
	_mostrar_pantalla(0)

func _input(event: InputEvent) -> void:
	if terminada:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		indice += 1
		if indice < pantallas.size():
			_mostrar_pantalla(indice)
		else:
			terminada = true
			if ResourceLoader.exists("res://escena_1.tscn"):
				get_tree().change_scene_to_file("res://escena_1.tscn")
			else:
				print("Llegaste al final de la intro (aún no existe escena_1.tscn).")

func _mostrar_pantalla(idx: int) -> void:
	label_texto.text = pantallas[idx]
	label_texto.modulate.a = 1.0
