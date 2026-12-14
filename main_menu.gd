extends Control

@onready var btn_iniciar: Button = %BtnIniciar
@onready var btn_escuadron: Button = %BtnEscuadron
@onready var btn_creditos: Button = %BtnCreditos
@onready var btn_salir: Button = %BtnSalir

@onready var popup_escuadron: Control = %PopupEscuadron
@onready var btn_cerrar_escuadron: Button = %BtnCerrarEscuadron

@onready var popup_creditos: Control = %PopupCreditos
@onready var btn_cerrar_creditos: Button = %BtnCerrarCreditos

@onready var musica: AudioStreamPlayer2D = %Musica
@onready var fade_rect: ColorRect = %FadeRect

@export_file("*.tscn") var escena_inicio: String = "res://intro.tscn"

func _ready() -> void:
	popup_escuadron.hide()
	popup_creditos.hide()

	if fade_rect:
		fade_rect.modulate.a = 0.0
		fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	btn_iniciar.pressed.connect(_on_iniciar_pressed)
	btn_escuadron.pressed.connect(_on_escuadron_pressed)
	btn_creditos.pressed.connect(_on_creditos_pressed)
	btn_salir.pressed.connect(_on_salir_pressed)

	btn_cerrar_escuadron.pressed.connect(_cerrar_popups)
	btn_cerrar_creditos.pressed.connect(_cerrar_popups)

	%TitleLabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	%SubtitleLabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for b: Button in [btn_iniciar, btn_escuadron, btn_creditos, btn_salir]:
		b.custom_minimum_size = Vector2(330, 92)
	%TextoEscuadron.fit_content = true
	%TextoCreditos.fit_content = true
	%TextoEscuadron.text = "Rumiñahui: líder del escuadrón.\nGuerrero: protege al general.\nYachak: cura y convoca la neblina.\nHondero: apoya al grupo."

	if musica and musica.stream and not musica.playing:
		musica.play()

func _on_iniciar_pressed() -> void:
	Campana.nueva_partida()
	if escena_inicio != "":
		get_tree().change_scene_to_file(escena_inicio)

func _on_escuadron_pressed() -> void:
	popup_creditos.hide()
	popup_escuadron.show()

func _on_creditos_pressed() -> void:
	popup_escuadron.hide()
	popup_creditos.show()

func _cerrar_popups() -> void:
	popup_escuadron.hide()
	popup_creditos.hide()

func _on_salir_pressed() -> void:
	get_tree().quit()
