extends VBoxContainer
## Panel ALMACÉN DONDE LA NENA: el paso obligado al salir de la oficina, antes de la noche siguiente.
## Una boleta de almacén de barrio: primero LO DE LA CASA (la once, la parafina: si no se compran, la
## noche siguiente se nota, solo en comodidad), después PARA LA OFICINA. Comprar descuenta al tiro; lo
## de una noche se usa la noche que viene, lo de siempre queda. Si te vas sin lo de la casa, la Nena te
## lo dice una vez (Papers, Please: la plata pesa cuando hay que elegir). Los productos están en
## `datos/almacen.json` y la plata en `Juego`. Nada de esto decide si una carta se puede resolver.

signal seguir

const Estilo := preload("res://scenes/componentes/estilo.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")
const Hud := preload("res://scenes/componentes/hud.gd")
const C_PAPEL := Color("f3ead2")
const C_TINTA := Color("2a2218")

## El dibujito de cada producto, a la izquierda de su renglón (como la mercadería en el mostrador).
## Luz de arriba a la izquierda, igual que todo el escritorio. sin óvalo de sombra común (Esteban:
## era el mismo bajo todo y se veían dos sombras); cada objeto pintado trae la suya, con su forma.
class Icono extends Control:
	var id := ""

	func _draw() -> void:
		var c := size / 2.0
		var pintado := Estilo.objeto({"once": "once", "pan": "pan_amasado"}.get(id, id))
		if pintado:   # pintado a alta resolución (herramientas/pintar_objetos.py), con su proporción
			var pr := pintado.get_size()
			var k := minf(size.x / pr.x, size.y / pr.y)
			var t := pr * k
			draw_texture_rect(pintado, Rect2((size - t) / 2.0, t), false)
			return
		match id:
			"once", "pan":   # una marraqueta: dos mitades doradas con su raya
				for k in 2:
					var o := c + Vector2(-4.0 + k * 8.0, 1.0)
					for i in 4:
						var t := i / 3.0
						draw_circle(o + Vector2(-1.0, -1.2) * t, 5.4 - t * 1.6, Color("a8682a").lerp(Color("e8b066"), t))
				draw_line(c + Vector2(0, -4), c + Vector2(0, 6), Color("8a5020"), 1.0)
				if id == "once":   # y la bolsita de té colgando
					draw_rect(Rect2(c + Vector2(6, -9), Vector2(5, 6)), Color("efe3c6"))
					draw_line(c + Vector2(8.5, -9), c + Vector2(8.5, -13), Color("8a7a5a"), 0.6)
			"parafina":   # el bidón azul con su tapa roja
				draw_rect(Rect2(c + Vector2(-6, -7), Vector2(12, 15)), Color("2f5fa0"))
				draw_rect(Rect2(c + Vector2(-6, -7), Vector2(3, 15)), Color("4a7cc0"))
				draw_rect(Rect2(c + Vector2(1, -10), Vector2(4, 3)), Color("b8322a"))
				draw_rect(Rect2(c + Vector2(-5, -9), Vector2(5, 2)), Color("1e3e6a"))   # el asa
			"te_hoja":   # el paquete de té, de cartón con su etiqueta
				draw_rect(Rect2(c + Vector2(-6, -8), Vector2(12, 16)), Color("2e5a3a"))
				draw_rect(Rect2(c + Vector2(-5, -3), Vector2(10, 6)), Color("e9d6a0"))
				draw_line(c + Vector2(-3, 0), c + Vector2(3, 0), Color("2e5a3a"), 1.0)
				draw_rect(Rect2(c + Vector2(-6, -8), Vector2(2, 16)), Color(1, 1, 1, 0.12))
			"pilas":   # dos pilas grandes, de las de radio
				for k in 2:
					var x := c.x - 7.0 + k * 8.0
					draw_rect(Rect2(x, c.y - 7, 6, 14), Color("1a1a1e"))
					draw_rect(Rect2(x, c.y - 7, 6, 5), Color("c9302a"))
					draw_rect(Rect2(x + 2, c.y - 9, 2, 2), Color("b4b4bc"))
					draw_line(Vector2(x + 1, c.y - 6), Vector2(x + 1, c.y + 6), Color(1, 1, 1, 0.25), 0.8)
			"lupa_joyero":   # el lente de relojero: un tubito negro con su vidrio
				draw_circle(c, 7.0, Color("1a1a1e"))
				draw_circle(c, 5.0, Color(0.72, 0.84, 0.9, 0.85))
				draw_arc(c, 3.2, PI * 1.05, PI * 1.55, 8, Color(1, 1, 1, 0.8), 1.0, true)
			_:
				draw_circle(c, 6.0, Color("c9a24b"))


var _bolsillo: Label
var _filas: Array = []      # [{ id, boton }]
var _nena: Label
var _btn_seguir: BotonObjeto
var _avisada := false       # la Nena ya preguntó por lo de la casa
var _fecha := ""


func _init(noche_siguiente: int) -> void:
	add_theme_constant_override("separation", 5)
	var papel := PanelContainer.new()
	papel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	papel.add_theme_stylebox_override("panel", Estilo.hoja(C_PAPEL, 8))
	add_child(papel)
	# la boleta corre con scroll: el bolsillo y la salida quedan SIEMPRE a la vista (si no, con muchos
	# productos el botón para irse se salía de la pantalla y no había cómo seguir)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	papel.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	scroll.add_child(vb)
	var nena := Label.new()
	_nena = nena
	nena.text = str(Datos.almacen.get("nena", ""))
	if Juego.fiado > 0:
		nena.text += "\n" + str(Datos.almacen.get("nena_fiado", ""))
	nena.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nena.custom_minimum_size = Vector2(400, 0)
	nena.add_theme_color_override("font_color", Color("6a3a1a"))
	Estilo.poner_fuente(nena, Estilo.F_MANO, 12)
	vb.add_child(nena)
	vb.add_child(_titulo(tr("LO DE LA CASA")))
	for p in Juego.necesidades():
		vb.add_child(_fila(p))
	vb.add_child(_titulo(tr("PARA LA OFICINA")))
	for p in Juego.productos():
		if not p.get("necesidad", false):
			vb.add_child(_fila(p))
	_bolsillo = Label.new()
	_bolsillo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bolsillo.add_theme_color_override("font_color", Color("e9d6a0"))   # fuera del papel, sobre el marco oscuro
	Estilo.poner_fuente(_bolsillo, Estilo.F_MAQUINA, 10)
	add_child(_bolsillo)
	var s := BotonObjeto.new()
	_fecha = Datos.fecha_texto(noche_siguiente, false, true)
	s.text = tr("A LA OFICINA · %s") % _fecha
	s.custom_minimum_size = Vector2(0, 22)
	s.pressed.connect(_salir)
	add_child(s)
	_btn_seguir = s
	_pintar()


func _titulo(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", Color("8a6a3a"))
	Estilo.poner_fuente(l, Estilo.F_MAQUINA, 7)
	return l


## Irse: si falta algo de la casa (y alcanza para comprarlo), la Nena pregunta una vez.
func _salir() -> void:
	var falta := Juego.necesidades().any(func(p): return not Juego.comprado(p["id"]) and Juego.pesos >= int(p["precio"]))
	if falta and not _avisada:
		_avisada = true
		_nena.text = str(Datos.almacen.get("nena_falta", ""))
		_btn_seguir.text = tr("IRSE IGUAL · %s") % _fecha
		Audio.play("negar", -6.0, 0.0)
		return
	seguir.emit()


## Una línea de la boleta: el nombre y lo que hace (chico), el precio, y el botón.
func _fila(p: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var ic := Icono.new()
	ic.id = str(p["id"])
	ic.custom_minimum_size = Vector2(46, 28)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var izq := VBoxContainer.new()
	izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	izq.add_theme_constant_override("separation", 0)
	h.add_child(izq)
	var n := Label.new()
	n.text = "%s%s" % [p["nombre"], "" if p.get("necesidad", false) else (tr("   (para siempre)") if p["tipo"] == "siempre" else tr("   (para mañana)"))]
	n.add_theme_color_override("font_color", C_TINTA)
	Estilo.poner_fuente(n, Estilo.F_MAQUINA, 9)
	izq.add_child(n)
	var d := Label.new()
	d.text = str(p["desc"])
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(300, 0)
	d.add_theme_color_override("font_color", Color(0.16, 0.13, 0.09, 0.7))
	Estilo.poner_fuente(d, Estilo.F_MANO, 11)
	izq.add_child(d)
	var precio := Label.new()
	precio.text = Hud.formato_pesos(int(p["precio"]))
	precio.custom_minimum_size = Vector2(56, 0)
	precio.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	precio.add_theme_color_override("font_color", C_TINTA)
	Estilo.poner_fuente(precio, Estilo.F_MAQUINA, 10)
	h.add_child(precio)
	var b := BotonObjeto.new()
	b.tipo = "laton"
	b.custom_minimum_size = Vector2(78, 20)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var id: String = p["id"]
	b.pressed.connect(func(): comprar(id))
	h.add_child(b)
	_filas.append({"id": id, "boton": b})
	return h


func comprar(id: String) -> void:
	if Juego.comprar(id):
		Audio.play("moneda", -4.0, 0.05)
		SessionLog.log_event("COMPRA", "%s · quedan %d" % [id, Juego.pesos])
	else:
		Audio.play("negar", -4.0, 0.0)
	_pintar()


func _pintar() -> void:
	for f in _filas:
		var b: BotonObjeto = f["boton"]
		var p := Juego.producto(f["id"])
		if Juego.comprado(f["id"]):
			b.text = tr("COMPRADO")
			b.disabled = true
		else:
			b.disabled = Juego.pesos < int(p["precio"])
			b.text = tr("FALTA PLATA") if b.disabled else tr("COMPRAR")
		b.modulate.a = 0.55 if b.disabled else 1.0
	_bolsillo.text = tr("En el bolsillo: %s") % Hud.formato_pesos(Juego.pesos)
