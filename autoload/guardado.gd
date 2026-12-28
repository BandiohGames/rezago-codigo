extends Node
## ★ AUTOLOAD "Guardado" — TRES ranuras de partida (A-4, 18-oct): la 1 es `user://partida.save` (la de siempre, sin
## migrar nada), la 2 y la 3, `partida_2.save` y `partida_3.save` (GDD §11). `ranura` dice cuál está en uso y `ruta` es
## su archivo; el resto del juego (guardar, cargar, borrar) sigue trabajando sobre `ruta`, sin enterarse.
##
## Guarda el estado de `Juego` (que es solo datos) más lo que la pantalla necesita para volver al
## mismo punto: el resumen de la Madrugada si la noche ya estaba cerrada. Formato `var_to_str`: es
## texto legible y conserva los tipos (int sigue siendo int), cosa que JSON no hace.
##
## Las pruebas (`-s script`) usan otro archivo para no pisar jamás la partida del jugador.

const VERSION := 1
const RUTA_JUEGO := "user://partida.save"
const RUTA_PRUEBAS := "user://prueba_partida.save"

const RANURAS := 3
const ARCHIVO_AJUSTES := "user://ajustes.cfg"   # (ahí queda cuál fue la última ranura jugada: sección «partida»)

var ruta := RUTA_JUEGO
var ranura := 1
var _pruebas := false
## El título lo pone en true para que el escritorio cargue la partida en vez de empezar una nueva.
var continuar := false
## El título lo pone en true al empezar una partida nueva: el escritorio abre con el prólogo.
var prologo := false


func _init() -> void:
	# (en `_init`, no en `_ready`: un script suelto puede guardar o borrar ANTES del primer cuadro, y entonces el `_ready`
	# llega tarde: así se perdió una partida real el 18-oct)
	if _en_pruebas():
		_pruebas = true
		ruta = RUTA_PRUEBAS


func _ready() -> void:
	if not _pruebas:
		usar_ranura(ranura_reciente())


## ¿Se corre un script suelto (`-s`: las pruebas, las capturas, las herramientas)? Entonces NUNCA se toca la partida del jugador.
## (El árbol todavía puede no tener su script cuando arrancan los autoloads: por eso también se mira la línea de comandos.)
static func _en_pruebas() -> bool:
	var args := OS.get_cmdline_args()
	return "-s" in args or "--script" in args


## El archivo de cada ranura (en las pruebas, otros: nunca se toca la partida del jugador).
func ruta_de(n: int) -> String:
	return ("user://prueba_partida" if _pruebas else "user://partida") + ("" if n <= 1 else "_%d" % n) + ".save"


## Pasa a trabajar en la ranura `n` (y recuerda que fue la última).
func usar_ranura(n: int) -> void:
	ranura = clampi(n, 1, RANURAS)
	ruta = ruta_de(ranura)
	if _pruebas:
		return
	var c := ConfigFile.new()
	c.load(ARCHIVO_AJUSTES)
	c.set_value("partida", "ranura", ranura)
	c.save(ARCHIVO_AJUSTES)


## Lo que el título necesita saber de una ranura sin cargar nada: { ranura, noche, terminado, final, cuando }. {} si está vacía.
func info_de(n: int) -> Dictionary:
	var r := ruta_de(n)
	var d := _leer_archivo(r)
	if d.is_empty():
		d = _leer_archivo(r + ".bak")
	if d.is_empty():
		return {}
	return {"ranura": n, "noche": int(d["juego"]["noche"]), "terminado": str(d["juego"].get("final", "")) != "",
		"final": str(d["juego"].get("final", "")), "cuando": int(d.get("cuando", 0))}


func ranuras_usadas() -> Array:
	var out: Array = []
	for n in range(1, RANURAS + 1):
		if not info_de(n).is_empty():
			out.append(n)
	return out


## La ranura con que abre el juego: la última que se jugó; si esa ya no existe, la guardada más reciente; si no hay, la 1.
func ranura_reciente() -> int:
	var c := ConfigFile.new()
	var ultima := 1
	if c.load(ARCHIVO_AJUSTES) == OK:
		ultima = clampi(int(c.get_value("partida", "ranura", 1)), 1, RANURAS)
	if not info_de(ultima).is_empty():
		return ultima
	var mejor := 1
	var t := -1
	for n in ranuras_usadas():
		var cuando := int(info_de(n)["cuando"])
		if cuando > t:
			t = cuando
			mejor = n
	return mejor


func borrar_ranura(n: int) -> void:
	var r := ruta_de(n)
	for f in [r, r + ".bak", r + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func existe() -> bool:
	return FileAccess.file_exists(ruta) or FileAccess.file_exists(ruta + ".bak")


## Escribe la partida. Primero a un .tmp y después lo cambia de nombre: si el juego se cierra a
## mitad de escritura, la partida anterior sigue intacta.
func guardar(juego: Node, resumen_noche: Dictionary = {}) -> bool:
	var d := {"version": VERSION, "juego": juego.exportar(), "resumen": resumen_noche, "cuando": int(Time.get_unix_time_from_system())}
	var tmp := ruta + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Guardado: no se pudo escribir %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(var_to_str(d))
	f.close()
	var dir := DirAccess.open(ruta.get_base_dir())
	if dir == null:
		return false
	# la partida anterior queda como .bak hasta que la nueva ya tiene su nombre: nunca hay un momento
	# en que no exista ninguna (si algo falla, `leer()` usa el .bak)
	var bak := ruta.get_file() + ".bak"
	if dir.file_exists(ruta.get_file()):
		if dir.file_exists(bak):
			dir.remove(bak)
		dir.rename(ruta.get_file(), bak)
	if dir.rename(tmp.get_file(), ruta.get_file()) != OK:
		dir.rename(bak, ruta.get_file())
		return false
	dir.remove(bak)
	return true


## La partida guardada, o {} si no hay, está rota o es de otra versión.
func leer() -> Dictionary:
	var d := _leer_archivo(ruta)
	if d.is_empty():   # se cortó justo entre los dos cambios de nombre de `guardar()`: queda la anterior
		d = _leer_archivo(ruta + ".bak")
	return d


## Los campos que `Juego.importar()` lee sin valor por defecto, con su tipo.
const _CAMPOS := {"noche": TYPE_INT, "pesos": TYPE_INT, "entrego": TYPE_INT, "retuvo": TYPE_INT,
	"estados": TYPE_DICTIONARY, "hechos": TYPE_DICTIONARY, "huecos": TYPE_DICTIONARY,
	"historial": TYPE_DICTIONARY, "noche_cerrada_ya": TYPE_BOOL}


func _leer_archivo(r: String) -> Dictionary:
	if not FileAccess.file_exists(r):
		return {}
	var f := FileAccess.open(r, FileAccess.READ)
	if f == null:
		return {}
	var texto := f.get_as_text()
	if "Object(" in texto:   # str_to_var puede construir objetos: una partida nunca los tiene
		return {}
	var d: Variant = str_to_var(texto)
	if not (d is Dictionary) or int(d.get("version", 0)) != VERSION or not (d.get("juego") is Dictionary):
		push_warning("Guardado: %s no se puede leer; se ignora." % r)
		return {}
	for k in _CAMPOS:   # una partida a medio escribir o editada a mano no debe romper el juego al cargar
		if typeof(d["juego"].get(k)) != _CAMPOS[k]:
			push_warning("Guardado: %s no trae «%s» bien; se ignora." % [r, k])
			return {}
	return d


## Carga la partida en `juego`. Devuelve el resumen de la Madrugada guardado ({} si la noche no se
## había cerrado) dentro de { ok, resumen }.
func cargar(juego: Node) -> Dictionary:
	var d := leer()
	if d.is_empty():
		return {"ok": false, "resumen": {}}
	juego.importar(d["juego"])
	return {"ok": true, "resumen": d.get("resumen", {})}


## Lo que el título necesita saber sin cargar nada: { noche, terminado }. {} si no hay partida.
func info() -> Dictionary:
	var d := leer()
	if d.is_empty():
		return {}
	return {"ranura": ranura, "noche": int(d["juego"]["noche"]), "terminado": str(d["juego"].get("final", "")) != "",
		"final": str(d["juego"].get("final", "")), "cuando": int(d.get("cuando", 0))}


func borrar() -> void:
	for r in [ruta, ruta + ".bak"]:
		if FileAccess.file_exists(r):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
