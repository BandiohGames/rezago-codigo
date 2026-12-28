## (19-oct) Este panel ya no se abre (la madrugada es `madrugada_almacen.gd`; de aquí se usa `pesos`): sus textos no van
## a la traducción.
extends VBoxContainer
## Panel MADRUGADA (M5): lo único que dice si acertaste. Sueldo, cada carta (acierto/error y
## pago) y las notas que llegan al día siguiente. (PROTOTIPO.md §3: "nunca durante la noche".)

signal siguiente_noche
signal ver_final

const Estilo := preload("res://scenes/componentes/estilo.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")
const C_PAPEL := Color("f1e8cc")
const C_TINTA := Color("1c3d6e")


func _init(resumen: Dictionary, noche: int, bolsillo: int, hay_siguiente: bool = false) -> void:
	var hay_final: bool = str(resumen.get("final", "")) != ""
	add_theme_constant_override("separation", 4)
	var papel := PanelContainer.new()
	papel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	papel.add_theme_stylebox_override("panel", Estilo.hoja(C_PAPEL, 8))
	add_child(papel)

	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.add_theme_color_override("default_color", C_TINTA)
	Estilo.poner_fuente(t, Estilo.F_MAQUINA, 9)
	t.text = a_bbcode(resumen, noche, bolsillo)
	t.gui_input.connect(_clic_recibo)
	papel.add_child(t)
	_t = t

	if hay_siguiente:
		var s := BotonObjeto.new()
		s.text = "SALIR · PASAR AL ALMACÉN DONDE LA NENA"
		s.custom_minimum_size = Vector2(0, 22)
		s.pressed.connect(func(): siguiente_noche.emit())
		add_child(s)

	if hay_final:
		var v := BotonObjeto.new()
		v.text = "VER LA MAÑANA SIGUIENTE"
		v.custom_minimum_size = Vector2(0, 22)
		v.pressed.connect(func(): ver_final.emit())
		add_child(v)


var _t: RichTextLabel
var _timbre: Label = null
var _tw: Tween
var _ultimo := 0
var espera := 0.25   # segundos antes de empezar a escribir (el escritorio la alarga tras el "05:30")


## El recibo se escribe a máquina, de corrido, con el tecleo; al terminar suena la moneda. Un clic
## sobre el papel lo termina de golpe.
func _ready() -> void:
	if Ajustes.texto_de_golpe:   # opción: el recibo aparece entero
		_t.visible_characters = -1
		_timbrar.call_deferred(false)
		return
	var total := _t.get_total_character_count()
	_t.visible_characters = 0
	_tw = create_tween()
	_tw.tween_interval(espera)
	_tw.tween_method(_escribir, 0, total, clampf(total * 0.009, 0.8, 2.6))
	_tw.tween_callback(_terminar)


func _escribir(n: int) -> void:
	if n / 5 != _ultimo / 5:
		Audio.play("tecla", -11.0, 0.12)
	_ultimo = n
	_t.visible_characters = n


func _terminar() -> void:
	if _t.visible_characters == -1:
		return
	_t.visible_characters = -1
	Audio.play("moneda", -4.0, 0.0)
	_timbrar(true)


## El timbre rojo de la oficina sobre el recibo, torcido, como lo pone alguien con sueño: el turno se
## cerró y esto ya no cambia. Cae con un golpe (y el sonido del sello), un poco más grande y se asienta.
func _timbrar(con_golpe: bool) -> void:
	if _timbre != null or not is_inside_tree():
		return
	_timbre = Label.new()
	_timbre.text = "TURNO CERRADO
%s" % Datos.fecha_breve(Juego.noche).to_upper()
	_timbre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timbre.add_theme_color_override("font_color", Color(0.7, 0.12, 0.1, 0.62))
	Estilo.poner_fuente(_timbre, Estilo.F_MAQUINA, 9)
	_timbre.add_theme_constant_override("line_spacing", -4)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(0.7, 0.12, 0.1, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(3)
	_timbre.add_theme_stylebox_override("normal", sb)
	_timbre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_t.add_child(_timbre)
	_timbre.position = Vector2(_t.size.x - 128.0, 4.0)
	_timbre.size = Vector2(110, 26)
	_timbre.pivot_offset = _timbre.size / 2.0
	_timbre.rotation = -0.12
	if con_golpe:
		Audio.play("sello", -4.0, 0.05)
		_timbre.scale = Vector2(1.35, 1.35)
		_timbre.modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_timbre, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(_timbre, "modulate:a", 1.0, 0.08)


func _clic_recibo(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and _tw and _tw.is_running():
		_tw.kill()
		_terminar()


## "$ 6.200"; negativos "−$ 300" (lo mismo que `Hud.formato_pesos`: el separador y el formato del idioma).
static func pesos(n: int) -> String:
	return preload("res://scenes/componentes/hud.gd").formato_pesos(n)


static func a_bbcode(resumen: Dictionary, noche: int, bolsillo: int) -> String:
	var l: Array = ["[b]MADRUGADA DEL %s[/b]" % Datos.fecha_texto(noche, true, true).to_upper(), "",
		"Sueldo base: %s" % pesos(resumen["sueldo_base"]), ""]
	for x in resumen["lineas"]:
		var estado := "[color=#a01818][b]ERROR[/b][/color]"
		if x.get("vuelve", false):
			estado = "[color=#2f4f93][b]VUELVE MAÑANA[/b][/color]"
		elif x.get("casi", false):
			estado = "[color=#a8601a][b]SELLO EQUIVOCADO[/b][/color] (la casa era la correcta)"
		elif x.get("retenida", false):
			estado = "[color=#a01818][b]NO ENTREGADA[/b][/color]"   # la guardaste y no había por qué
		elif x.get("archivada", false):
			estado = "[color=#5a4e3a][b]ARCHIVADA[/b][/color]"   # válida, pero no se celebra como acierto
		elif x["correcta"]:
			estado = "[color=#2c5a2a][b]CORRECTA[/b][/color]"
		var extra: String = "  (bien fundamentada)" if x["fundamentada"] else ("  (un hilo bien puesto)" if x.get("medio", false) else ("  (con ayuda de Tito)" if x.get("ayudada", false) else ""))
		l.append("Carta %d: %s   %s%s" % [x["numero"], estado, pesos(x["pago"]), extra])
	l.append("")
	l.append("[b]Total de la noche: %s[/b]" % pesos(resumen["pago"]))
	var gastos: Array = resumen.get("gastos", [])
	if not gastos.is_empty():
		l.append("")
		for g in gastos:
			l.append("%s: %s" % [TranslationServer.translate(str(g["que"])), pesos(-int(g["cuanto"]))])
	l.append("En el bolsillo: %s" % pesos(bolsillo))
	if int(resumen.get("fiado", 0)) > 0:
		l.append("[color=#6a3a1a]La Nena dejó un papelito: «Pase por el almacén cuando salga, mijo. El adelanto (%s) se lo tengo anotado.»[/color]" % pesos(int(resumen["fiado"])))
	if bolsillo < 0:
		l.append("[color=#a01818]No alcanzó: Tito te fió la diferencia. «Me lo devuelve cuando pueda, joven.»[/color]")
	if not resumen["notas_manana"].is_empty():
		l.append("")
		l.append("[b]Para mañana:[/b]")
		for n in resumen["notas_manana"]:
			l.append("• %s" % str(n["texto"]).replace("[", "[lb]"))
	return "\n".join(l)
