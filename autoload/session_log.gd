## session_log.gd
## ★ AUTOLOAD "SessionLog" (project.godot: SessionLog="*res://autoload/session_log.gd").
## (Reciclado de godot_estafa. En Rezago los eventos son los de PROTOTIPO.md §3; al cerrar el
## turno el escritorio escribe un CARTA_RESUMEN por carta con tiempos y elecciones.)
##
## LA CAJA NEGRA. Registra que hiciste en una sesion de juego para poder
## reconstruir un bug: "que causo esto" en vez de adivinar de memoria.
##
## DISEÑO CLAVE — ESCRITURA CONTINUA, NO AL CERRAR:
## Si esperaramos a "guardar el informe" al salir, un CRASH se llevaria
## exactamente lo que mas necesitamos (el instante que rompio el juego).
## En vez de eso, cada linea se escribe AL DISCO en el momento en que pasa.
## El archivo en user://logs/ ya esta completo aunque el juego explote un
## segundo despues — como la caja negra de un avion.
##
## NIVELES (toggle en F2 > DIALOGO > "Log detallado"):
##   MEDIO (default): hitos — arquetipo elegido, cafe, eventos, papa, veredicto,
##                     botin. Suficiente para el 90% de los casos.
##   TOTAL: ademas, cada cambio de sospecha/conviccion con su causa (lo mismo
##          que ya se ve en pantalla via hud.show_effect, pero A DISCO). Usalo
##          cuando estes cazando algo especifico ("por que subio la sospecha
##          si no hice nada" tipo de bug).
##
## USO:
##   SessionLog.log_event("ARQUETIPO", "forzado: Senora amable")
##   SessionLog.log_event("CAFE", "aceptado")
##   SessionLog.log_detail("BARRA", "conv +18 / susp -4 (SONDEO: MENTIRA FIRME)")  # solo en modo TOTAL
##
## Cada sesion = un archivo nuevo con fecha/hora en el nombre. La ruta se
## imprime en consola al arrancar Y hay un boton "Abrir carpeta de logs" en
## el panel F2 para no tener que ir a buscarla a mano.
##
## DONDE SE GUARDA — automatico segun editor vs. exportado:
## - CORRIENDO DESDE EL EDITOR (tu, desarrollando): va a DEV_LOG_DIR de abajo
##   (tu carpeta del Escritorio). Facil de encontrar y pegar en el chat.
## - JUEGO EXPORTADO (.exe para jugadores, incluidos tus amigos en el
##   playtest): va a user://logs/ — la carpeta que Windows/Mac destinan para
##   datos de la app. Nadie mas debe ver archivos apareciendo en su Escritorio.
## La deteccion es de Godot (OS.has_feature("editor")), asi que NUNCA hay que
## acordarse de cambiar nada antes de exportar: es automatico.
## Si DEV_LOG_DIR no existe (otro PC, otra cuenta) o falla al crear/escribir,
## cae solo a user://logs/ — nunca deja al juego sin log ni lo crashea.

extends Node

## En el editor los logs van a la carpeta `logs/` del propio proyecto (portable:
## no depende del PC ni del usuario). Está en .gitignore.
var DEV_LOG_DIR: String = ProjectSettings.globalize_path("res://logs/")

const EXPORTED_LOG_DIR := "user://logs/"

var _file: FileAccess = null
var _session_start_msec: int = 0
var _log_dir_used: String = ""   # la que realmente quedo activa (para logs_folder_absolute)
var detailed: bool = false   # el toggle de F2; MEDIO por defecto


func _ready() -> void:
	_log_dir_used = _resolve_log_dir()
	_session_start_msec = Time.get_ticks_msec()
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := "%ssesion_%s.txt" % [_log_dir_used, stamp]
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		push_warning("SessionLog: no se pudo abrir %s (error %s)" % [path, FileAccess.get_open_error()])
		return
	_write_raw("=== SESION INICIADA %s ===" % Time.get_datetime_string_from_system())
	# la ruta real en disco (globalize_path) es la que sirve para ir a buscarla
	# a mano fuera del juego (user:// no es una ruta de Windows/Mac usable)
	print("SessionLog: escribiendo en ", ProjectSettings.globalize_path(path))

	# cierre LIMPIO por la X de la ventana: Godot avisa antes de salir. Sin
	# esto, cerrar normal deja el archivo sin la marca final (igual quedaria
	# completo por la escritura continua, pero asi es explicito y ordenado).
	# guard: start_new_session() reinvoca _ready() — sin este chequeo, cada
	# "nueva sesion" desde F2 duplicaria la conexion y el evento de cierre
	# se procesaria varias veces.
	if not get_tree().root.close_requested.is_connected(_on_close_requested):
		get_tree().root.close_requested.connect(_on_close_requested)


## Decide DONDE escribir: editor → tu carpeta de desarrollo; exportado →
## user://logs/. Con fallback si la carpeta de desarrollo no esta disponible
## (otro PC, OneDrive desconectado, etc.) — nunca deja al juego sin log.
func _resolve_log_dir() -> String:
	if OS.has_feature("editor"):
		var err := DirAccess.make_dir_recursive_absolute(DEV_LOG_DIR)
		if err == OK or err == ERR_ALREADY_EXISTS:
			# confirmar que de verdad se puede escribir ahi (make_dir puede
			# "funcionar" sobre una ruta que luego no admite abrir archivos)
			var probe := FileAccess.open(DEV_LOG_DIR + "_probe.tmp", FileAccess.WRITE)
			if probe != null:
				probe.close()
				DirAccess.remove_absolute(DEV_LOG_DIR + "_probe.tmp")
				return DEV_LOG_DIR
		push_warning("SessionLog: no se pudo usar DEV_LOG_DIR (%s) — usando user://logs/ en su lugar." % DEV_LOG_DIR)
	DirAccess.make_dir_recursive_absolute(EXPORTED_LOG_DIR)
	return EXPORTED_LOG_DIR


func _on_close_requested() -> void:
	_write_raw("=== SESION CERRADA (ventana) %s ===" % Time.get_datetime_string_from_system())
	_flush_and_close()


func _notification(what: int) -> void:
	# red de seguridad adicional: NOTIFICATION_WM_CLOSE_REQUEST y tambien el
	# cierre por Alt+F4/kill de proceso en algunos casos disparan esto antes
	# que la señal close_requested llegue a procesarse.
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_CRASH:
		_write_raw("=== CIERRE DETECTADO (notification %d) %s ===" % [what, Time.get_datetime_string_from_system()])
		_flush_and_close()


## Hito de sesion (modo MEDIO y TOTAL). category corto en mayusculas, detail
## la frase legible. Ej: log_event("PAPA", "llego y te encontro adentro").
func log_event(category: String, detail: String) -> void:
	_write_raw("[%s] %s: %s" % [_elapsed(), category, detail])


## Detalle fino (SOLO si `detailed` esta activo). Para cambios de barra u otra
## cosa muy frecuente que en modo MEDIO ensuciaria el log sin necesidad.
func log_detail(category: String, detail: String) -> void:
	if detailed:
		_write_raw("[%s]   . %s: %s" % [_elapsed(), category, detail])


func _elapsed() -> String:
	var s: float = float(Time.get_ticks_msec() - _session_start_msec) / 1000.0
	@warning_ignore("integer_division")
	return "%02d:%02d" % [int(s) / 60, int(s) % 60]


func _write_raw(line: String) -> void:
	if _file == null:
		return
	_file.store_line(line)
	_file.flush()   # LA CLAVE: al disco YA, no cuando Godot decida — sobrevive a crashes


func _flush_and_close() -> void:
	if _file:
		_file.flush()
		_file.close()
		_file = null


## Boton de F2: nueva sesion sin reiniciar el juego (cierra el archivo actual
## prolijamente y abre uno nuevo). Util para separar partidas de prueba.
func start_new_session() -> void:
	_write_raw("=== SESION CERRADA (nueva sesion manual) %s ===" % Time.get_datetime_string_from_system())
	_flush_and_close()
	_ready()


## La ruta real en el sistema de archivos, para el boton "Abrir carpeta" de F2.
## Usa la que REALMENTE quedo activa (dev o exportada, segun _resolve_log_dir).
func logs_folder_absolute() -> String:
	return ProjectSettings.globalize_path(_log_dir_used)
