extends VBoxContainer
## PARTIDAS (A-4, 18-oct): tres ranuras de guardado, como tres carpetas de personal. Cada una dice dónde va (la noche y el
## día), si ya terminó (y con qué mañana) y cuándo se jugó por última vez. Una con partida: CONTINUAR y BORRAR. Una vacía:
## NUEVA. Así, para ver otro final, se empieza en otra ranura sin perder la que ya se tiene.
## Los logros, el % del juego y lo ya visto (estampillas, recuerdos, secretos) NO son de una ranura: son del jugador.

signal continuar(ranura: int)
signal nueva(ranura: int)
signal borrar(ranura: int)

const Estilo := preload("res://scenes/componentes/estilo.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")
const FINALES := {"calido": "La mañana tibia", "agridulce": "La mañana nublada", "malo": "La mañana con lluvia"}   # i18n
const C_TINTA := Color("33240f")
const C_GRIS := Color(0.27, 0.2, 0.1, 0.78)


func _init() -> void:
	add_theme_constant_override("separation", 6)
	for n in Guardado.RANURAS:
		add_child(_fila(n + 1))


func _fila(n: int) -> Control:
	var info: Dictionary = Guardado.info_de(n)
	var papel := PanelContainer.new()
	papel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	papel.add_theme_stylebox_override("panel", Estilo.hoja(Color("efe3c4") if not info.is_empty() else Color("e0d6bb"), 8))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	papel.add_child(h)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 1)
	h.add_child(col)
	var t := Label.new()
	t.text = tr("PARTIDA %d") % n
	t.add_theme_color_override("font_color", C_TINTA)
	Estilo.poner_fuente(t, Estilo.F_UI_NEGRITA, 10)
	col.add_child(t)
	var s := Label.new()
	s.text = _resumen(info)
	s.add_theme_color_override("font_color", C_GRIS)
	Estilo.poner_fuente(s, Estilo.F_UI, 8)
	col.add_child(s)
	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", 4)
	botones.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(botones)
	if info.is_empty():
		botones.add_child(_boton(tr("NUEVA"), func(): nueva.emit(n), 70))
	else:
		botones.add_child(_boton(tr("VER LA MAÑANA") if info["terminado"] else tr("CONTINUAR"), func(): continuar.emit(n), 100))
		botones.add_child(_boton(tr("BORRAR"), func(): borrar.emit(n), 56))
	return papel


func _boton(texto: String, accion: Callable, ancho: float) -> Button:
	var b := BotonObjeto.new()
	b.text = texto
	b.custom_minimum_size = Vector2(ancho, 22)
	b.pressed.connect(accion)
	return b


## «Noche 3 · jueves 4 de julio — jugada el 18/10» / «La mañana tibia — terminada» / «vacía».
static func _resumen(info: Dictionary) -> String:
	if info.is_empty():
		return TranslationServer.translate("vacía")
	var donde: String = Datos.fecha_texto(int(info["noche"]), false, true)
	if bool(info["terminado"]):
		donde = TranslationServer.translate("%s · terminada") % TranslationServer.translate(FINALES.get(str(info.get("final", "")), "final"))
	var cuando := int(info.get("cuando", 0))
	if cuando > 0:
		var d := Time.get_datetime_dict_from_unix_time(cuando)
		donde += TranslationServer.translate("  —  jugada el %02d/%02d") % [int(d["day"]), int(d["month"])]
	return donde
