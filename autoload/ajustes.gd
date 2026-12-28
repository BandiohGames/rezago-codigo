extends Node
## ★ AUTOLOAD "Ajustes": las opciones de comodidad y accesibilidad (todo menos los volúmenes, que lleva
## `Audio`). Se guardan solas en el mismo `user://ajustes.cfg`, sección "juego". Pantalla y foco se
## aplican aquí; lo demás lo leen los que dibujan (Estilo, la mesa, Tito, la Madrugada, el teléfono).
##
## Por qué estas y no otras (Game Accessibility Guidelines, lo básico para un juego de LEER cartas):
##   · letra legible en vez de la manuscrita, y letra más grande en las cartas y la libreta;
##   · reducir movimiento (sin relámpagos que destellan, sin polvo flotando);
##   · texto de golpe (Tito, la Madrugada y el teléfono no se escriben letra a letra);
##   · ayudas de la mesa (las líneas que dicen qué toca ahora) se pueden apagar;
##   · pantalla completa y sincronía vertical; silenciar cuando la ventana no está al frente.
## El idioma: ver `IDIOMAS` y `datos/i18n/LEEME.md`.

signal cambiado(clave: String)

const ARCHIVO := "user://ajustes.cfg"
const ESCALAS_LECTURA := [1.0, 1.15, 1.3]       # normal · grande · más grande

var letra_legible := false
var tam_lectura := 0                               # índice en ESCALAS_LECTURA
var reducir_movimiento := false
var texto_de_golpe := false
var ayudas_mesa := true
## Para revisar el arte: chapitas, estampillas y recuerdos se VEN todos, sin tocar la partida ni los logros guardados.
## SOLO con las herramientas de prueba disponibles (ver `pruebas()`): quien juega nunca lo ve.
var ver_todo := false
var pantalla_completa := false
var vsync := true
var silenciar_sin_foco := false
var idioma := ""   # "" = todavía sin elegir: el del sistema (ver `_idioma_del_sistema`)

## (19-oct) Los idiomas del juego: el original (español de Chile) y sus adaptaciones. Cada nombre, en su idioma.
const IDIOMAS := [["es", "Español (Chile)"], ["es_ES", "Español (España)"], ["en", "English (US)"], ["pt_BR", "Português (Brasil)"],
	["de", "Deutsch"], ["ru", "Русский"], ["zh_CN", "简体中文"], ["ja", "日本語"], ["ko", "한국어"]]
const COMPLETO := 95   # % de la interfaz traducida para ofrecer un idioma (ver datos/i18n/estado.json, de herramientas/textos.py)
## El tamaño de la ventana. "" = el de la pantalla (en la suya, 1920×1080): la ventana ocupa
## toda la pantalla, maximizada. Si no, «ancho×alto» (los 16:9 que caben en la pantalla).
var resolucion := ""
const RESOLUCIONES := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]

const CLAVES := ["letra_legible", "tam_lectura", "reducir_movimiento", "texto_de_golpe", "ayudas_mesa", "ver_todo",
	"pantalla_completa", "vsync", "silenciar_sin_foco", "idioma", "resolucion"]


func _ready() -> void:
	_traer_lo_de_antes()
	var c := ConfigFile.new()
	if c.load(ARCHIVO) == OK:
		for k in CLAVES:
			set(k, c.get_value("juego", k, get(k)))
	if not pruebas():   # lo de revisar el arte es solo de quien desarrolla: en una instalación normal no hay forma de dejarlo prendido
		ver_todo = false
	_aplicar_pantalla()
	if idioma == "" or not idioma in idiomas_disponibles():
		idioma = _idioma_del_sistema()   # (no se guarda: si después hay más idiomas listos, se vuelve a mirar)
	_poner_idioma(idioma)
	# (19-oct) sin traducción automática de las etiquetas: la interfaz traduce con tr() (lo que junta herramientas/
	# textos.py) y el contenido (cartas, libreta, guía) viene ya en su idioma de datos/<idioma>/; si no, una frase de una
	# carta igual a un texto de la interfaz se cambiaría sola (y la prueba de espacio rompía el BBCode de las cartas)
	get_tree().root.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


## (19-oct) Las letras del juego solo tienen alfabeto latino: cada una lleva como respaldo la de su mismo papel (a mano,
## máquina, interfaz, letrero) en el idioma activo — un recorte con lo que ese idioma usa, de herramientas/fuentes.py —.
## Solo la del idioma activo: Godot toma la altura de línea más alta entre una letra y sus respaldos, y con las chinas
## colgadas siempre, hasta el español quedaba con renglones más altos. (El selector de idioma muestra «简体中文», «한국어»…
## con las letras del sistema: `allow_system_fallback`.)
const _PAPEL := {"patrick_hand": "mano", "caveat": "mano", "just_another_hand": "mano", "schoolbell": "mano", "kalam": "mano",
	"special_elite": "maquina", "courier_prime": "ui", "courier_prime_bold": "ui", "yesteryear": "letrero"}
## (Godot libera una fuente que nadie retiene, y la próxima carga crea otra sin sus respaldos: se retienen aquí)
var _fuentes_vivas: Array = []

func _fuentes_del_idioma() -> void:
	for base in _PAPEL:
		var f := load("res://art/fonts/%s.ttf" % base) as FontFile
		if f == null:
			continue
		var papel: String = _PAPEL[base]
		var respaldo: Array[Font] = []
		var propia := _recorte(idioma, papel, base)
		if propia:
			respaldo.append(propia)
		f.fallbacks = respaldo
		if not f in _fuentes_vivas:
			_fuentes_vivas.append(f)


func _recorte(loc: String, papel: String, base: String) -> Font:
	if loc == "ru" and papel == "mano":   # Caveat (la letra de Eliseo) ya tiene cirílico: es la mano de las demás
		return null if base == "caveat" else load("res://art/fonts/caveat.ttf") as Font
	var ruta := "res://art/fonts/idiomas/%s_%s.ttf" % [loc, papel]
	return load(ruta) as Font if ResourceLoader.exists(ruta) else null


## Los códigos de los idiomas que se pueden elegir: el original siempre; los demás, si están casi completos. Con las
## herramientas de prueba, todos (para revisarlos mientras se traducen).
func idiomas_disponibles() -> Array:
	var estado: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://datos/i18n/estado.json")) if FileAccess.file_exists("res://datos/i18n/estado.json") else {}
	var out := []
	for par in IDIOMAS:
		var codigo: String = par[0]
		if codigo == "es" or pruebas() or (estado is Dictionary and int(estado.get(codigo, 0)) >= COMPLETO):
			out.append(codigo)
	return out


## El idioma del sistema, llevado al más cercano que haya: cualquier español de América es el original (de Chile); el de
## España, el suyo; cualquier portugués, el de Brasil; cualquier chino, el simplificado. Si no hay, el original.
func _idioma_del_sistema() -> String:
	var loc := OS.get_locale()
	var lang := OS.get_locale_language()
	var elegido := "es"
	if loc.begins_with("es_ES"):
		elegido = "es_ES"
	elif lang == "pt":
		elegido = "pt_BR"
	elif lang == "zh":
		elegido = "zh_CN"
	elif lang in ["en", "de", "ru", "ja", "ko"]:
		elegido = lang
	return elegido if elegido in idiomas_disponibles() else "es"


## ¿Están disponibles las herramientas de prueba (F2: ir a una carta, la llamada de las 3:33, «ver todo desbloqueado»)?
## Solo en el editor o en una exportación de depuración. La build de release no las tiene: ni F2 ni el interruptor,
## y no hay forma de encenderlas (ni por línea de comandos ni por archivo).
func pruebas() -> bool:
	return OS.is_debug_build()


## Antes todo se guardaba en la carpeta genérica de Godot (`%APPDATA%/Godot/app_userdata/Rezago`); ahora el juego
## tiene la suya (`%APPDATA%/bandioh games/Rezago`, ver project.godot). La primera vez, la partida y los ajustes se
## copian de la vieja a la nueva, para que nadie pierda lo que llevaba. La vieja no se toca.
const ARCHIVOS_DE_ANTES := ["partida.save", "partida.save.bak", "ajustes.cfg"]


func _traer_lo_de_antes() -> void:
	var antes := OS.get_data_dir().path_join("Godot/app_userdata/Rezago")
	var ahora := OS.get_user_data_dir()
	if antes.simplify_path() == ahora.simplify_path() or not DirAccess.dir_exists_absolute(antes):
		return
	for f in ARCHIVOS_DE_ANTES:
		var de := antes.path_join(f)
		var a := ahora.path_join(f)
		if FileAccess.file_exists(de) and not FileAccess.file_exists(a):
			DirAccess.copy_absolute(de, a)


## (19-oct) El idioma: solo queda cargada la traducción del idioma activo. Si estuvieran todas, Godot usa la más
## parecida cuando el idioma no tiene la suya: el español de Chile (el original, sin .po) mostraba el de España.
func _poner_idioma(codigo: String) -> void:
	for ruta in ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray()):
		var t: Translation = load(ruta)
		if t == null:
			continue
		TranslationServer.remove_translation(t)
		if t.locale == codigo:
			TranslationServer.add_translation(t)
	TranslationServer.set_locale(codigo)
	_fuentes_del_idioma()


## Cambia una opción, la guarda y avisa.
func poner(clave: String, valor) -> void:
	if not clave in CLAVES:
		return
	set(clave, valor)
	var c := ConfigFile.new()
	c.load(ARCHIVO)
	c.set_value("juego", clave, valor)
	c.save(ARCHIVO)
	if clave in ["pantalla_completa", "vsync", "resolucion"]:
		_aplicar_pantalla()
	if clave == "idioma":
		_poner_idioma(str(valor))
		Datos.cargar_todo()   # las cartas, la libreta, la guía… del idioma nuevo
		Logros.cargar_textos()
	cambiado.emit(clave)


## El tamaño de la letra en lo que se lee (cartas, libreta), según la opción.
func tam(base: int) -> int:
	return int(round(base * float(ESCALAS_LECTURA[clampi(tam_lectura, 0, ESCALAS_LECTURA.size() - 1)])))


func _aplicar_pantalla() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	if pantalla_completa:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	var res := tam_ventana()
	if res == DisplayServer.screen_get_size():   # la de la pantalla: maximizada (con su barra de título)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(res)
	var pantalla := DisplayServer.screen_get_usable_rect()
	DisplayServer.window_set_position(pantalla.position + (pantalla.size - res) / 2)


## El tamaño de ventana elegido (o el de la pantalla), nunca más grande que la pantalla.
func tam_ventana() -> Vector2i:
	var pantalla := DisplayServer.screen_get_size() if DisplayServer.get_name() != "headless" else Vector2i(1920, 1080)
	if resolucion == "":
		return pantalla
	var p := resolucion.split("x")
	if p.size() != 2:
		return pantalla
	var r := Vector2i(int(p[0]), int(p[1]))
	return Vector2i(mini(r.x, pantalla.x), mini(r.y, pantalla.y))


## Las opciones que caben en esta pantalla: [["", "La de tu pantalla (1920×1080)"], ["1280x720", "1280×720"], …].
func resoluciones_posibles() -> Array:
	var pantalla := DisplayServer.screen_get_size() if DisplayServer.get_name() != "headless" else Vector2i(1920, 1080)
	var out: Array = [["", "%s (%d×%d)" % [tr("La de tu pantalla"), pantalla.x, pantalla.y]]]
	for r: Vector2i in RESOLUCIONES:
		if r.x < pantalla.x and r.y < pantalla.y:
			out.append(["%dx%d" % [r.x, r.y], "%d×%d" % [r.x, r.y]])
	return out


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and silenciar_sin_foco:
		AudioServer.set_bus_mute(0, true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		AudioServer.set_bus_mute(0, false)
