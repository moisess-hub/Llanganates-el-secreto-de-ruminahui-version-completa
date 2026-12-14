extends Node
# =====================================================================
#  campana.gd  -  Progreso de la campaña (autoload "Campana")
#  Recuerda qué escenas ya se completaron y cuánto tiempo lleva la
#  partida. Se guarda en user://progreso.cfg, así que sobrevive al
#  cambio de escena y al cierre del juego (también en la versión web).
# =====================================================================

const RUTA = "user://progreso.cfg"

var escena_completada: int = 0        # última escena terminada (0 = ninguna)
var segundos_partida: float = 0.0     # tiempo jugado en esta partida (solo escenas completadas)
var furia_condor: bool = false        # habilidad de Kuntur (premio de la Escena 6)
var halcon: bool = false               # Espíritu del Halcón de Waman (premio de la Escena 9)
var inicio_escena_ms: int = 0         # momento en que empezó la escena actual


func _ready() -> void:
	cargar()


func nueva_partida() -> void:
	# El progreso de escenas se conserva; solo se reinicia el reloj de la partida
	segundos_partida = 0.0
	guardar()


func empezar_escena() -> void:
	inicio_escena_ms = Time.get_ticks_msec()


func completar(numero: int) -> void:
	var duracion: float = float(Time.get_ticks_msec() - inicio_escena_ms) / 1000.0
	segundos_partida += duracion
	escena_completada = maxi(escena_completada, numero)
	print("Escena %d completada en %.0f s (partida: %.0f s)" % [numero, duracion, segundos_partida])
	guardar()


func guardar() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("campana", "escena_completada", escena_completada)
	cfg.set_value("campana", "segundos_partida", segundos_partida)
	cfg.set_value("campana", "furia_condor", furia_condor)
	cfg.set_value("campana", "halcon", halcon)
	cfg.save(RUTA)


func desbloquear_furia() -> void:
	furia_condor = true
	guardar()


func desbloquear_halcon() -> void:
	halcon = true
	guardar()


func cargar() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(RUTA) == OK:
		escena_completada = int(cfg.get_value("campana", "escena_completada", 0))
		segundos_partida = float(cfg.get_value("campana", "segundos_partida", 0.0))
		furia_condor = bool(cfg.get_value("campana", "furia_condor", false))
		halcon = bool(cfg.get_value("campana", "halcon", false))
