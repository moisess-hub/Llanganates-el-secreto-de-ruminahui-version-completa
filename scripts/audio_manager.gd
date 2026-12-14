extends Node
# =====================================================================
#  audio_manager.gd  -  Sistema de audio del juego (Autoload "AudioManager")
#
#  * Vive fuera de la escena principal, así que NO se reinicia cuando
#    el juego recarga la escena (botón "Jugar de nuevo" / "Reintentar").
#  * Buses separados:  Master -> Musica / Efectos / Ambiente
#    (el volumen de cada uno se guarda en user://ajustes_audio.cfg).
#  * Música con fundido cruzado: si pides la pista que ya suena, no se reinicia.
#  * Efectos globales (AudioStreamPlayer) y posicionales (AudioStreamPlayer2D).
#  * Ambiente: viento/quebrada en bucle + aves y búhos aleatorios.
# =====================================================================

const BUS_MUSICA := "Musica"
const BUS_EFECTOS := "Efectos"
const BUS_AMBIENTE := "Ambiente"
const RUTA_AJUSTES := "user://ajustes_audio.cfg"
const MUSICA_RESPALDO := "res://audio/ambiente_andino_original.wav"   # pista original anterior (respaldo)

const PISTAS := {
	"exploracion": "res://audio/musica/musica_exploracion.ogg",
	"batalla": "res://audio/musica/musica_batalla.ogg",
	"victoria": "res://audio/musica/stinger_victoria.ogg",
	"derrota": "res://audio/musica/stinger_derrota.ogg",
}
const RUTA_AMBIENTE := "res://audio/ambiente/ambiente_naturaleza.ogg"

# nombre -> variantes (se elige una al azar)
const SFX := {
	"paso_tierra": ["res://audio/sfx/pasos/paso_tierra_1.wav", "res://audio/sfx/pasos/paso_tierra_2.wav", "res://audio/sfx/pasos/paso_tierra_3.wav", "res://audio/sfx/pasos/paso_tierra_4.wav"],
	"paso_armadura": ["res://audio/sfx/pasos/paso_armadura_1.wav", "res://audio/sfx/pasos/paso_armadura_2.wav", "res://audio/sfx/pasos/paso_armadura_3.wav"],
	"golpe_lanza": ["res://audio/sfx/combate/golpe_lanza_1.wav", "res://audio/sfx/combate/golpe_lanza_2.wav"],
	"golpe_maza": ["res://audio/sfx/combate/golpe_maza_1.wav", "res://audio/sfx/combate/golpe_maza_2.wav"],
	"golpe_acero": ["res://audio/sfx/combate/golpe_acero_1.wav", "res://audio/sfx/combate/golpe_acero_2.wav"],
	"golpe_critico": ["res://audio/sfx/combate/golpe_critico.wav"],
	"bloqueo": ["res://audio/sfx/combate/bloqueo_1.wav", "res://audio/sfx/combate/bloqueo_2.wav"],
	"disparo_arcabuz": ["res://audio/sfx/combate/disparo_arcabuz_1.wav", "res://audio/sfx/combate/disparo_arcabuz_2.wav"],
	"impacto_bala": ["res://audio/sfx/combate/impacto_bala_1.wav", "res://audio/sfx/combate/impacto_bala_2.wav"],
	"especial_q": ["res://audio/sfx/combate/especial_q.wav"],
	"muerte_aliado": ["res://audio/sfx/combate/muerte_aliado.wav"],
	"muerte_enemigo": ["res://audio/sfx/combate/muerte_enemigo.wav"],
	"hierba_recogida": ["res://audio/sfx/objetos/hierba_recogida.wav"],
	"tesoro_hallazgo": ["res://audio/sfx/objetos/tesoro_hallazgo.wav"],
	"habilidad_lista": ["res://audio/sfx/objetos/habilidad_lista.wav"],
	"misterio_revelacion": ["res://audio/sfx/misterio/misterio_revelacion.wav"],
	"transicion_inicio": ["res://audio/sfx/transiciones/transicion_inicio.wav"],
	"transicion_escena": ["res://audio/sfx/transiciones/transicion_escena.wav"],
	"ui_click": ["res://audio/sfx/ui/ui_click.wav"],
	"ui_hover": ["res://audio/sfx/ui/ui_hover.wav"],
	"ave": ["res://audio/sfx/naturaleza/ave_1.wav", "res://audio/sfx/naturaleza/ave_2.wav", "res://audio/sfx/naturaleza/ave_3.wav", "res://audio/sfx/naturaleza/ave_4.wav"],
	"buho": ["res://audio/sfx/naturaleza/buho_1.wav", "res://audio/sfx/naturaleza/buho_2.wav"],
}

# Volumen por defecto (0..1, lineal)
var vol_musica: float = 0.85
var vol_efectos: float = 0.9
var vol_ambiente: float = 0.8
var musica_silenciada: bool = false

var _pistas: Dictionary = {}          # nombre -> AudioStream
var _sfx: Dictionary = {}             # nombre -> Array[AudioStream]
var _ambiente: AudioStream = null
var _musica_actual: String = ""
var _mus_activo: AudioStreamPlayer
var _mus_aux: AudioStreamPlayer
var _jugador_stinger: AudioStreamPlayer
var _jugador_ambiente: AudioStreamPlayer
var _tween_musica: Tween
var _token_stinger: int = 0
var _pool_global: Array = []
var _pool_2d: Array = []
var _temporizador_naturaleza: Timer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_asegurar_buses()
	_cargar_ajustes()
	_cargar_recursos()
	_crear_reproductores()
	aplicar_volumenes()


# ---------------------------------------------------------------------
#  Buses y volúmenes
# ---------------------------------------------------------------------

func _asegurar_buses() -> void:
	# default_bus_layout.tres ya los define; esto es un seguro por si falta.
	for nombre in [BUS_MUSICA, BUS_EFECTOS, BUS_AMBIENTE]:
		if AudioServer.get_bus_index(nombre) == -1:
			AudioServer.add_bus()
			var i = AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, nombre)
			AudioServer.set_bus_send(i, "Master")


func aplicar_volumenes() -> void:
	_poner_bus(BUS_MUSICA, vol_musica, musica_silenciada)
	_poner_bus(BUS_EFECTOS, vol_efectos, false)
	_poner_bus(BUS_AMBIENTE, vol_ambiente, false)


func _poner_bus(bus: String, lineal: float, mudo: bool) -> void:
	var i = AudioServer.get_bus_index(bus)
	if i == -1:
		return
	AudioServer.set_bus_mute(i, mudo or lineal <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(lineal, 0.001)))


func set_volumen_musica(v: float) -> void:
	vol_musica = clampf(v, 0.0, 1.0)
	aplicar_volumenes()
	_guardar_ajustes()


func set_volumen_efectos(v: float) -> void:
	vol_efectos = clampf(v, 0.0, 1.0)
	aplicar_volumenes()
	_guardar_ajustes()


func set_volumen_ambiente(v: float) -> void:
	vol_ambiente = clampf(v, 0.0, 1.0)
	aplicar_volumenes()
	_guardar_ajustes()


func alternar_musica() -> bool:
	# Silencia / reactiva la música SIN detenerla (al volver sigue donde iba, no reinicia).
	musica_silenciada = not musica_silenciada
	aplicar_volumenes()
	_guardar_ajustes()
	return not musica_silenciada


func _cargar_ajustes() -> void:
	var cfg = ConfigFile.new()
	if cfg.load(RUTA_AJUSTES) == OK:
		vol_musica = float(cfg.get_value("audio", "musica", vol_musica))
		vol_efectos = float(cfg.get_value("audio", "efectos", vol_efectos))
		vol_ambiente = float(cfg.get_value("audio", "ambiente", vol_ambiente))
		musica_silenciada = bool(cfg.get_value("audio", "musica_silenciada", false))


func _guardar_ajustes() -> void:
	var cfg = ConfigFile.new()
	cfg.set_value("audio", "musica", vol_musica)
	cfg.set_value("audio", "efectos", vol_efectos)
	cfg.set_value("audio", "ambiente", vol_ambiente)
	cfg.set_value("audio", "musica_silenciada", musica_silenciada)
	cfg.save(RUTA_AJUSTES)


# ---------------------------------------------------------------------
#  Carga de recursos (se avisa en consola si algún archivo falta)
# ---------------------------------------------------------------------

func _cargar_recursos() -> void:
	for nombre in PISTAS:
		var s = _cargar(PISTAS[nombre])
		if s == null and nombre == "exploracion":
			s = _cargar(MUSICA_RESPALDO)       # respaldo: la pista original que ya existía
			if s is AudioStreamWAV:
				s.loop_mode = AudioStreamWAV.LOOP_FORWARD
				s.loop_begin = 0
				s.loop_end = s.data.size() / (2 if s.stereo else 1) / 2
		if s != null:
			if nombre == "exploracion" or nombre == "batalla":
				_activar_bucle(s)
			_pistas[nombre] = s
	_ambiente = _cargar(RUTA_AMBIENTE)
	if _ambiente != null:
		_activar_bucle(_ambiente)
	for nombre in SFX:
		var lista: Array = []
		for ruta in SFX[nombre]:
			var s = _cargar(ruta)
			if s != null:
				lista.append(s)
		_sfx[nombre] = lista


func _cargar(ruta: String) -> AudioStream:
	var s = load(ruta) as AudioStream
	if s == null:
		push_error("AudioManager: no se pudo cargar " + ruta)
	return s


func _activar_bucle(s: AudioStream) -> void:
	if s is AudioStreamOggVorbis:
		s.loop = true
	elif s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD


func _crear_reproductores() -> void:
	_mus_activo = _nuevo_jugador(BUS_MUSICA)
	_mus_aux = _nuevo_jugador(BUS_MUSICA)
	_jugador_stinger = _nuevo_jugador(BUS_MUSICA)
	_jugador_ambiente = _nuevo_jugador(BUS_AMBIENTE)
	for i in range(10):
		_pool_global.append(_nuevo_jugador(BUS_EFECTOS))
	for i in range(16):
		var p = AudioStreamPlayer2D.new()
		p.bus = BUS_EFECTOS
		p.max_distance = 1800.0
		p.attenuation = 1.0
		add_child(p)
		_pool_2d.append(p)


func _nuevo_jugador(bus: String) -> AudioStreamPlayer:
	var p = AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


# ---------------------------------------------------------------------
#  Música
# ---------------------------------------------------------------------

func reproducir_musica(nombre: String, fundido: float = 1.5) -> void:
	# Si ya suena esa pista NO se reinicia.
	_token_stinger += 1
	if nombre == _musica_actual and _mus_activo.playing:
		if _jugador_stinger.playing:
			_jugador_stinger.stop()
		return
	var s = _pistas.get(nombre) as AudioStream
	if s == null:
		return
	if _tween_musica != null:
		_tween_musica.kill()
	if _jugador_stinger.playing:
		_jugador_stinger.stop()
	var saliente = _mus_activo
	var entrante = _mus_aux
	entrante.stop()
	entrante.stream = s
	entrante.volume_db = -60.0
	entrante.play()
	_tween_musica = create_tween().set_parallel(true)
	_tween_musica.tween_property(entrante, "volume_db", 0.0, fundido)
	if saliente.playing:
		_tween_musica.tween_property(saliente, "volume_db", -60.0, fundido)
		_tween_musica.chain().tween_callback(saliente.stop)
	_mus_activo = entrante
	_mus_aux = saliente
	_musica_actual = nombre


func iniciar_juego() -> void:
	if _temporizador_naturaleza == null:
		_iniciar_ambiente()
	else:
		_jugador_ambiente.play()
		_temporizador_naturaleza.start(3.0)
	reproducir_musica("exploracion", 1.5)


func parar_todo() -> void:
	_token_stinger += 1      # una fanfarria pendiente ya no reanuda la música
	if _temporizador_naturaleza != null:
		_temporizador_naturaleza.stop()
	for hijo in get_children():
		if hijo is AudioStreamPlayer or hijo is AudioStreamPlayer2D:
			hijo.stop()
	if _tween_musica != null:
		_tween_musica.kill()
	_musica_actual = ""


func detener_musica(fundido: float = 1.0) -> void:
	if _tween_musica != null:
		_tween_musica.kill()
	_tween_musica = create_tween()
	_tween_musica.tween_property(_mus_activo, "volume_db", -60.0, fundido)
	_tween_musica.tween_callback(_mus_activo.stop)
	_musica_actual = ""


func reproducir_stinger(nombre: String, volver_a: String = "exploracion") -> void:
	# Fanfarria / lamento: baja la música, suena el stinger y después vuelve el tema.
	var s = _pistas.get(nombre) as AudioStream
	if s == null:
		return
	detener_musica(0.6)
	_token_stinger += 1
	var mi_token = _token_stinger
	_jugador_stinger.stream = s
	_jugador_stinger.volume_db = 0.0
	_jugador_stinger.play()
	await get_tree().create_timer(s.get_length() + 0.3).timeout
	if mi_token == _token_stinger:
		reproducir_musica(volver_a, 3.0)


# ---------------------------------------------------------------------
#  Efectos
# ---------------------------------------------------------------------

func _elegir(nombre: String) -> AudioStream:
	var lista: Array = _sfx.get(nombre, [])
	if lista.is_empty():
		return null
	return lista[_rng.randi() % lista.size()]


func reproducir_sfx(nombre: String, volumen_db: float = 0.0, variacion_tono: float = 0.04) -> void:
	var s = _elegir(nombre)
	if s == null:
		return
	for p in _pool_global:
		if not p.playing:
			p.stream = s
			p.volume_db = volumen_db
			p.pitch_scale = 1.0 + _rng.randf_range(-variacion_tono, variacion_tono)
			p.play()
			return


func reproducir_sfx_en(nombre: String, posicion: Vector2, volumen_db: float = 0.0, variacion_tono: float = 0.05, bus: String = BUS_EFECTOS) -> void:
	# Sonido posicional: se oye más a la izquierda/derecha según dónde ocurre.
	var s = _elegir(nombre)
	if s == null:
		return
	for p in _pool_2d:
		if not p.playing:
			p.stream = s
			p.bus = bus
			p.global_position = posicion
			p.volume_db = volumen_db
			p.pitch_scale = 1.0 + _rng.randf_range(-variacion_tono, variacion_tono)
			p.play()
			return


func paso(posicion: Vector2, tipo: String, es_jugador: bool) -> void:
	var nombre = "paso_tierra"
	if tipo == "soldado" or tipo == "arcabucero":
		nombre = "paso_armadura"
	var vol = -3.0 if es_jugador else -14.0
	reproducir_sfx_en(nombre, posicion, vol, 0.08)


# ---------------------------------------------------------------------
#  Ambiente (naturaleza)
# ---------------------------------------------------------------------

func _iniciar_ambiente() -> void:
	if _ambiente != null:
		_jugador_ambiente.stream = _ambiente
		_jugador_ambiente.volume_db = 0.0
		_jugador_ambiente.play()
	_temporizador_naturaleza = Timer.new()
	_temporizador_naturaleza.one_shot = true
	_temporizador_naturaleza.timeout.connect(_sonido_naturaleza)
	add_child(_temporizador_naturaleza)
	_temporizador_naturaleza.start(_rng.randf_range(2.0, 5.0))


func _sonido_naturaleza() -> void:
	var x = _rng.randf_range(80.0, 1200.0)
	var y = _rng.randf_range(150.0, 450.0)
	if _rng.randf() < 0.22:
		reproducir_sfx_en("buho", Vector2(x, y), -4.0, 0.03, BUS_AMBIENTE)
	else:
		reproducir_sfx_en("ave", Vector2(x, y), -2.0, 0.06, BUS_AMBIENTE)
	_temporizador_naturaleza.start(_rng.randf_range(4.0, 10.0))
