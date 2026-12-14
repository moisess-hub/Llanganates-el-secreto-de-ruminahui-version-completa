extends Node
# Abre pruebas/PruebaEscena2.tscn y pulsa F6: juega la Escena 2 sola y avisa en "Salida".

func _ready() -> void:
	var juego = load("res://scenes/Escena2.tscn").instantiate()
	add_child(juego)
	await get_tree().create_timer(1.0).timeout
	var rumi = juego.heroes[0]
	var t := 0.0
	while not juego.juego_terminado and t < 150.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
		if juego.paso == 0:
			# va a recoger la provisión que falte
			var ps = juego.capa_hierbas.get_children()
			if not ps.is_empty():
				rumi.ir_a(ps[0].position)
		elif juego.paso == 3:
			for e in juego.enemigos:
				if e.vivo and e.visible:
					rumi.ir_a(e.position + Vector2(-60, 0))
					juego.ataque_coordinado()
					break
		else:
			rumi.ir_a(Vector2(1200, 535))
	var ok: bool = juego.juego_terminado and rumi.vivo and juego.enemigos_vivos().is_empty()
	print("%s  paso %d, %.0f s, vida de Rumiñahui %d" % ["ESCENA 2 COMPLETADA" if ok else "FALLA", juego.paso, t, rumi.vida])
