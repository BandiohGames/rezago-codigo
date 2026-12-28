extends Node
## LA PRESENCIA EN DISCORD (20-oct): si el jugador tiene Discord abierto y la actividad activada, bajo su nombre sale
## «Jugando a REZAGO», con la noche en que va. Usa el addon `addons/discord-rpc-gd` (GDExtension, Game SDK de Discord).
##
## · El ID de la aplicación (público, lo da discord.com/developers) va en `datos/juego.json` → `discord_app_id`. Vacío: no hace nada.
## · No hay interruptor en el juego: quien no quiera que se vea lo que juega lo ajusta en Discord (Ajustes de actividad).
##   Si Discord no está abierto, tampoco hace nada.
## · No se cuenta nada de la historia: solo «Noche N de 5» y el tiempo jugado.

const RUTA_JUEGO := "res://datos/juego.json"
const NOCHES := 5

var _rpc: Object = null
var _lista := false
var _ultimo := ""
var _espera := 0.0


func _ready() -> void:
	if DisplayServer.get_name() == "headless" or not Engine.has_singleton("DiscordRPC"):
		set_process(false)
		return
	var id := 0
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA_JUEGO))
	if j is Dictionary:
		id = str(j.get("discord_app_id", "")).to_int()
	if id == 0:
		set_process(false)
		return
	_rpc = Engine.get_singleton("DiscordRPC")
	_rpc.app_id = id
	_rpc.start_timestamp = int(Time.get_unix_time_from_system())
	_rpc.large_image = "icono"
	_rpc.large_text = "REZAGO"
	_lista = true
	_actualizar()


func _process(delta: float) -> void:
	if not _lista:
		return
	_rpc.run_callbacks()
	_espera -= delta
	if _espera <= 0.0:
		_espera = 3.0
		_actualizar()


## Pone lo que se ve en Discord según dónde está el jugador (el título o una noche); solo refresca si cambió.
func _actualizar() -> void:
	var escena := get_tree().current_scene
	var en_titulo: bool = escena == null or str(escena.scene_file_path).contains("titulo")
	var detalle := tr("En el menú") if en_titulo else tr("Leyendo cartas de rezago")
	var estado := "" if en_titulo else tr("Noche %d de %d") % [clampi(Juego.noche, 1, NOCHES), NOCHES]
	var clave := detalle + "|" + estado
	if clave == _ultimo:
		return
	_ultimo = clave
	_rpc.details = detalle
	_rpc.state = estado
	_rpc.refresh()
