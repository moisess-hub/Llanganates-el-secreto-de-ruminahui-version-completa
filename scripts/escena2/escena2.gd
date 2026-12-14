extends "res://scripts/escena1/main.gd"
# =====================================================================
#  escena2.gd  -  ESCENA 2: LA MEMORIA DEL RESCATE
#  Hereda TODO de main.gd (personajes, habilidades Q E R, órdenes,
#  HUD, audio, combate). Aquí solo se cambia lo propio de esta escena:
#    paso 0  recuperar 3 provisiones mientras la caravana avanza
#    paso 3  combate: dos soldados y un lancero atacan
#    paso 4  la caravana continúa y entrega el rescate (final)
#  (Los pasos 1 y 2 de la Escena 1, que enseñan las órdenes, no se usan.)
# =====================================================================

const ScriptCaravana = preload("res://scripts/escena2/caravana.gd")
const ScriptDecorado = preload("res://scripts/escena2/decorado.gd")
const ScriptProvision = preload("res://scripts/escena2/provision.gd")

const OBJETIVOS_RESCATE = [
	"Recupera las 3 provisiones caídas del camino (W A S D, flechas o clic en el suelo)",
	"",
	"",
	"¡Protege la caravana! Acércate y pulsa ESPACIO: el escuadrón ataca · MAYÚS defiende · Q E R",
	"Camino libre: la caravana sigue su marcha hacia Cajamarca →",
]
const SEGUNDOS_ENTRE_ENEMIGOS = 6.0

var caravana: Node2D
var siguiente_enemigo: int = 0      # cuántos enemigos ya han entrado


func _init() -> void:
	mensaje_inicio = "La caravana avanza con el tributo. Recupera las provisiones. (ESC: menú principal)"


# =====================================================================
#  CREACIÓN DE LA ESCENA
# =====================================================================

func crear_fondo() -> void:
	super()
	# Ruinas y cargamentos del camino, y la caravana: se dibujan detrás de los personajes
	var decorado = ScriptDecorado.new()
	decorado.name = "Decorado"
	add_child(decorado)
	caravana = ScriptCaravana.new()
	caravana.name = "Caravana"
	caravana.position = Vector2(150, 492)
	add_child(caravana)


func crear_hierbas() -> void:
	# En esta escena el suelo tiene provisiones (sacos) en lugar de hierbas
	capa_hierbas = Node2D.new()
	capa_hierbas.name = "Hierbas"
	add_child(capa_hierbas)
	hierbas_restantes = 3
	for lugar in [Vector2(560, 560), Vector2(760, 500), Vector2(930, 575)]:
		var provision = ScriptProvision.new()
		provision.position = lugar
		provision.recogida.connect(_on_hierba_recogida)
		capa_hierbas.add_child(provision)


func crear_enemigos() -> void:
	# Tres españoles: dos soldados y un lancero. Esperan fuera del mapa.
	# nombre, tipo, perfil de IA, vida, daño mín, daño máx, velocidad, alcance, enfriamiento
	var datos: Array = [
		["Soldado", "soldado", "recluta", 130, 7, 11, 78.0, 58.0, 1.8],
		["Soldado", "soldado", "recluta", 130, 7, 11, 78.0, 58.0, 1.8],
		["Lancero", "lancero", "lancero", 120, 8, 12, 80.0, 80.0, 1.6],
	]
	for i in range(datos.size()):
		var d: Array = datos[i]
		var enemigo = nuevo_personaje(d[0], d[1], Color(0.55, 0.12, 0.12), d[3], d[4], d[5], false, Vector2(2000, 500 + i * 30), d[6], d[7], d[8])
		enemigo.perfil = d[2]
		enemigo.visible = false
		enemigos.append(enemigo)


func mostrar_titulo_escena() -> void:
	# Breve escena narrativa sobre el rescate (se ve unos segundos mientras la caravana avanza)
	var velo = ColorRect.new()
	velo.color = Color(0.05, 0.03, 0.02, 0.84)
	velo.position = Vector2(0, 230)
	velo.size = Vector2(ANCHO, 190)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ui.add_child(velo)
	crear_etiqueta("LA MEMORIA DEL RESCATE", Vector2(0, 18), Vector2(ANCHO, 50), 40, DORADO, HORIZONTAL_ALIGNMENT_CENTER, velo)
	crear_etiqueta("Los españoles capturaron a Atahualpa y exigieron, a cambio de su libertad,\nun cuarto lleno de oro y dos de plata. El pueblo reunió el tributo\ny lo llevó por caminos y montañas. Rumiñahui recuerda aquel viaje.", Vector2(0, 76), Vector2(ANCHO, 100), 19, CREMA, HORIZONTAL_ALIGNMENT_CENTER, velo)
	var tween = create_tween()
	tween.tween_interval(6.0)
	tween.tween_property(velo, "modulate:a", 0.0, 0.8)
	tween.tween_callback(velo.queue_free)


func actualizar_estado() -> void:
	etiqueta_estado.text = "Enemigos: %d      Provisiones por recuperar: %d" % [enemigos_vivos().size(), hierbas_restantes]


# =====================================================================
#  DESARROLLO DE LA ESCENA
# =====================================================================

func cambiar_paso(nuevo: int) -> void:
	paso = nuevo
	reloj_paso = 0.0
	etiqueta_objetivo.text = OBJETIVOS_RESCATE[nuevo]
	if nuevo == 0:
		caravana.velocidad = 45.0
		caravana.avanza = true
	elif nuevo == 3:
		caravana.avanza = false          # la caravana se detiene mientras la atacan
		AudioManager.reproducir_musica("batalla", 2.0)
	elif nuevo == 4:
		AudioManager.reproducir_musica("exploracion", 2.0)
		caravana.velocidad = 120.0
		caravana.avanza = true


func entrar_enemigo(i: int) -> void:
	var enemigo = enemigos[i]
	enemigo.position = Vector2(1225, 500 + i * 30)
	enemigo.visible = true
	enemigo.en_combate = true
	siguiente_enemigo = i + 1
	if i == 0:
		mostrar_mensaje("¡Soldados españoles atacan la caravana!")
	elif i == 1:
		mostrar_mensaje("¡Otro soldado sale al camino!")
	else:
		mostrar_mensaje("¡Un lancero español aparece! Cuidado con el alcance de su lanza.")


func actualizar_escena(delta: float) -> void:
	reloj_paso += delta
	if paso == 0:
		# Si el jugador tarda, la caravana espera en lugar de salirse de la pantalla
		if caravana.position.x > 700.0:
			caravana.avanza = false
	elif paso == 3:
		# Entra un enemigo cada pocos segundos, o antes si ya no queda ninguno en el campo
		var en_campo: int = 0
		for i in range(siguiente_enemigo):
			if enemigos[i].vivo:
				en_campo += 1
		if siguiente_enemigo < enemigos.size() and (reloj_paso >= SEGUNDOS_ENTRE_ENEMIGOS * float(siguiente_enemigo) or en_campo == 0):
			entrar_enemigo(siguiente_enemigo)
	elif paso == 4 and caravana.position.x >= 1320.0:
		terminar(true)


func _on_hierba_recogida() -> void:
	AudioManager.reproducir_sfx("hierba_recogida", -2.0, 0.02)
	hierbas_restantes -= 1
	for h in heroes:
		if h.vivo:
			var cantidad = h.curar(20)
			h.modulate = Color.WHITE      # sin el destello verde: aquí hay animación propia
			mostrar_numero(h, "+" + str(cantidad), Color(0.4, 1, 0.5))
	actualizar_estado()
	if hierbas_restantes > 0:
		mostrar_mensaje("¡Provisión recuperada! Faltan %d." % hierbas_restantes)
	elif paso == 0:
		mostrar_mensaje("¡Provisiones a salvo! Pero se oyen pasos: ¡vienen los españoles!")
		cambiar_paso(3)


func terminar(victoria: bool) -> void:
	caravana.avanza = false
	super(victoria)


func final_victoria() -> void:
	mostrar_mensaje("El rescate fue entregado, pero la promesa se rompió.")
	var texto = "Libres del peligro, la caravana llegó a Cajamarca. Los cuartos se llenaron de oro y plata, tal como los españoles habían exigido.\n\n"
	texto += "Pero los españoles no cumplieron su promesa: Atahualpa nunca fue liberado.\n\n"
	texto += "(Fin de la segunda escena)"
	Campana.completar(2)
	mostrar_panel("EL RESCATE FUE ENTREGADO", texto, "Continuar", DORADO, _continuar_a_capitulos, "tesoro_hallazgo")


func _continuar_a_capitulos() -> void:
	Campania.iniciar_campania()     # Capítulos 2 y 3 (autoload Campania)
