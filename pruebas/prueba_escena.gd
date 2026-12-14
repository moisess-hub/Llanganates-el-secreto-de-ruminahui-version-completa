extends Node
# Abre pruebas/PruebaEscena.tscn y pulsa F6: juega la escena sola y avisa en "Salida".

func _ready() -> void:
	var juego = load("res://scenes/Escena1.tscn").instantiate()
	add_child(juego)
	await get_tree().create_timer(1.0).timeout
	var rumi = juego.heroes[0]
	var t := 0.0
	while not juego.juego_terminado and t < 150.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
		if juego.paso == 0:
			rumi.ir_a(juego.META_INICIAL)
		elif juego.paso == 1:
			juego.ordenar(1)
		elif juego.paso == 2:
			juego.ordenar(0)
		elif juego.paso == 3:
			for e in juego.enemigos:
				if e.vivo and e.visible:
					rumi.ir_a(e.position + Vector2(-60, 0))
					juego.ataque_coordinado()
					break
		else:
			rumi.ir_a(Vector2(1200, 535))
	var ok: bool = juego.juego_terminado and rumi.vivo and juego.enemigos_vivos().is_empty()
	print("%s  paso %d, %.0f s, vida de Rumiñahui %d" % ["ESCENA COMPLETADA" if ok else "FALLA", juego.paso, t, rumi.vida])
