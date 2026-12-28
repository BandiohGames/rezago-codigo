extends Control
## El TABLERO DE LOGROS (E3, PROPUESTA_LOGROS.md), en la pestaña LOGROS del menú: un corcho con marco de madera,
## cuatro grupos con su placa de latón atornillada (OFICIO, HISTORIA, EL BARRIO, SECRETOS) y las
## chapitas clavadas; las que faltan, el agujerito del alfiler y la marca en el corcho. Abajo, un papelito a lápiz:
## cuántas llevas y, al pasar el mouse por una, cómo se gana (las secretas, «¿?» hasta tenerlas).

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const Chapita := preload("res://scenes/componentes/chapita.gd")

const Cromo := preload("res://scenes/componentes/cromo.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")

const PIE := 31.0           # (26-oct) el papelito de abajo aguanta dos renglones: la descripción nunca se corta
const CRECE := 1.6         # cuánto se agranda la chapita bajo el cursor
const DURACION := 0.28
var _celdas: Array = []    # [{ id, c: Vector2, r }]
var _hover := ""
var _ps: Dictionary = {}     # id → 0..1: cuánto va de «levantada» (cada chapita con la suya: al pasar de una a otra, una baja y la otra sube)
var _incs: Dictionary = {}   # id → hacia dónde se inclina
var _nodos: Dictionary = {}  # id → su Chapita (nodo hijo)
var _visor: Control          # (26-oct) el visor de la chapita en grande (clic); null si está cerrado


func _init() -> void:
	custom_minimum_size = Vector2(0, 186)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(queue_redraw)
	set_process(false)


## (18-oct) La animación de la chapita bajo el cursor: se agranda y se inclina hacia donde apunta, como un cromo de Steam.
## Cada chapita lleva su propio estado, así que al pasar de una a otra la primera baja despacio mientras la segunda sube.
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	var activo := false
	for id in _ps.keys():
		var arriba: bool = id == _hover and Logros.tiene(id)
		var p: float = move_toward(float(_ps[id]), 1.0 if arriba else 0.0, delta / DURACION)
		var obj := Vector2.ZERO
		if arriba:
			for cel in _celdas:
				if cel["id"] == id:
					obj = Cromo.hacia(get_local_mouse_position(), cel["c"], float(cel["r"])) * smoothstep(0.0, 1.0, p)
		var inc: Vector2 = Cromo.seguir(_incs.get(id, Vector2.ZERO), obj, delta, 10.0)
		if not arriba and p <= 0.0 and inc.length() < 0.005:
			_ps.erase(id)
			_incs.erase(id)
			continue
		_ps[id] = p
		_incs[id] = inc
		activo = true
	if not activo:
		set_process(false)
	_colocar()
	queue_redraw()


## (19-oct) Las chapitas que tienes son nodos (cada una con su luz: un shader necesita su propio nodo). Aquí se ponen en
## su lugar, con su tamaño e inclinación; la que se está levantando, encima de las demás.
func _colocar() -> void:
	var vivas := {}
	var orden: Array = []
	for cel in _celdas:
		var id: String = cel["id"]
		if not Logros.tiene(id):
			continue
		vivas[id] = true
		var ch: Control = _nodos.get(id)
		if ch == null or not is_instance_valid(ch):
			ch = Chapita.new()
			ch.logro = Logros.logro(id)
			_nodos[id] = ch
			add_child(ch)
		var r: float = cel["r"]
		var p := float(_ps.get(id, 0.0))
		var crece := Cromo.crecer(p, CRECE)
		ch.size = Vector2.ONE * r * CRECE * 2.8
		ch.position = (cel["c"] as Vector2) - ch.size / 2.0
		ch.radio = r * crece
		ch.levanta = clampf((crece - 1.0) / (CRECE - 1.0), 0.0, 1.0)
		ch.inclinacion = _incs.get(id, Vector2.ZERO)
		orden.append([p, ch])
	for id in _nodos.keys():
		if not vivas.has(id):
			if is_instance_valid(_nodos[id]):
				_nodos[id].queue_free()
			_nodos.erase(id)
	orden.sort_custom(func(a, b): return a[0] < b[0])   # la más levantada, encima
	for i in orden.size():
		move_child(orden[i][1], i)


## (26-oct, Esteban: «igual que el visor de los recuerdos y estampillas») La chapita en grande a la izquierda, con sus flechas,
## y a la derecha su nombre y cómo se gana. La chapita chica de abajo se esconde mientras tanto.
func _abrir_visor(id: String) -> void:
	_cerrar_visor()
	_hover = ""
	_ps.clear()
	_incs.clear()
	_visor = Visor.new()
	_visor.position = Vector2.ZERO
	_visor.size = size   # (26-oct) todo el alto: sin el papelito de abajo, el visor aprovecha ese espacio
	_visor.cerrar.connect(_cerrar_visor)
	_visor.visto.connect(_esconder)
	add_child(_visor)
	_visor.abrir(Logros.lista.filter(func(l): return Logros.tiene(l["id"])).map(func(l): return l["id"]), id)
	queue_redraw()
	Audio.play("papel_tap", -10.0, 0.1)


## Solo la chapita que se mira en grande se esconde del corcho (`id` vacío: todas a la vista).
func _esconder(id: String) -> void:
	for k in _nodos.keys():
		if is_instance_valid(_nodos[k]):
			_nodos[k].visible = k != id


func _cerrar_visor() -> void:
	if _visor != null and is_instance_valid(_visor):
		_visor.queue_free()
	_visor = null
	_esconder("")
	queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if _visor != null:   # con el visor abierto, el corcho de atrás no reacciona
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and _hover != "" and Logros.tiene(_hover):
		_abrir_visor(_hover)
		accept_event()
		return
	if ev is InputEventMouseMotion:
		var h := ""
		for cel in _celdas:
			if (cel["c"] as Vector2).distance_to(ev.position) <= float(cel["r"]) + 2.0:
				h = cel["id"]
		if h != _hover:
			_hover = h
			if h != "":
				if Logros.tiene(h) and not _ps.has(h):
					_ps[h] = 0.0
				Audio.play("hover", -12.0, 0.1)
			set_process(not _ps.is_empty())
			queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover != "":
		_hover = ""
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	# (19-oct, revisión del tablero) un solo marco fino de madera, con su canto con luz, y el corcho más oscuro y calmo:
	# que resalten el dorado de las chapas y sus cuatro colores, no el moteado
	draw_rect(Rect2(0, 0, w, h - PIE), Color("3e2614"))
	draw_line(Vector2(0.5, 0.5), Vector2(w - 0.5, 0.5), Color(1, 0.85, 0.6, 0.18), 1.0)
	var corcho := Rect2(3, 3, w - 6, h - PIE - 6)
	draw_rect(corcho, Color("7d5c3c"))
	for i in 260:   # el granulado del corcho: motas apenas más claras u oscuras que el fondo
		var p := corcho.position + Vector2(fmod(i * 37.17, corcho.size.x), fmod(i * 53.71 + i * i * 0.013, corcho.size.y))
		draw_circle(p, 0.5 + fmod(i * 0.37, 0.6), Color(0.38, 0.26, 0.15, 0.55) if i % 3 == 0 else Color(0.62, 0.47, 0.32, 0.45))
	Dibujo.degradado_v(self, Rect2(corcho.position, Vector2(corcho.size.x, 10)), Color(0, 0, 0, 0.22), Color(0, 0, 0, 0))   # la sombra del marco
	draw_rect(corcho, Color(0, 0, 0, 0.3), false, 1.0)
	# los grupos, en cuatro columnas
	_celdas.clear()
	var secs: Array = Logros.secciones
	var col_w := corcho.size.x / maxf(secs.size(), 1)
	var maq := Estilo.fuente(Estilo.F_MAQUINA)
	for si in secs.size():
		var x0 := corcho.position.x + si * col_w
		var tienen := Logros.lista.filter(func(l): return l["seccion"] == secs[si]["id"] and (Ajustes.ver_todo or Logros.tiene(l["id"]))).size()
		var total := Logros.lista.filter(func(l): return l["seccion"] == secs[si]["id"]).size()
		var rotulo := "%s · %d/%d" % [secs[si]["nombre"], tienen, total]   # (con cuántas llevas)
		var ancho := 80.0   # la placa crece con el nombre (en otro idioma puede ser más largo), hasta el ancho de su columna
		if maq:
			ancho = clampf(maq.get_string_size(rotulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 16.0, 80.0, col_w - 6.0)
		_placa(Rect2(x0 + col_w / 2.0 - ancho / 2.0, corcho.position.y + 5, ancho, 12), rotulo, maq)
		var de_aqui: Array = Logros.lista.filter(func(l): return l["seccion"] == secs[si]["id"])
		var filas := 3
		var alto := (corcho.size.y - 24.0) / filas
		var r := minf(col_w / 4.0, alto / 2.0) * 0.78
		for k in de_aqui.size():
			var l: Dictionary = de_aqui[k]
			var c := Vector2(x0 + col_w * (0.28 if k % 2 == 0 else 0.72), corcho.position.y + 22.0 + alto * (k / 2 + 0.5))
			c += Vector2(sin(k * 2.3 + si) * 2.0, cos(k * 1.7) * 1.5)   # clavadas a mano: no en grilla perfecta
			_celdas.append({"id": l["id"], "c": c, "r": r})
			if not Logros.tiene(l["id"]):   # (las que tienes son nodos hijos: `_colocar`)
				Chapita.dibujar_hueco(self, c, r, l["id"], _hover == l["id"])   # (26-oct) solo su silueta, sin candado
	_colocar.call_deferred()
	# el papelito de abajo: cuántas, y la que está bajo el mouse (con el visor grande abierto no se dibuja)
	if _visor != null:
		return
	var pap := Rect2(6, h - PIE + 3, w - 12, PIE - 5)
	Dibujo.papel(self, pap, Color("f3ecd4"), 17, "lisa", 0.1)
	var lap := Estilo.fuente(Estilo.F_ELISEO)
	if lap:
		draw_string(lap, pap.position + Vector2(8, 12.5), tr("%d de %d") % [Logros.lista.size() if Ajustes.ver_todo else Logros.cuantos(), Logros.lista.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("1c3d6e"))
		var t := tr("Pasa el mouse por una chapita.")
		if _hover != "":
			var l := Logros.logro(_hover)
			if bool(l.get("secreto", false)) and not Logros.tiene(_hover):
				t = tr("¿?  (secreta: se ve cuando la tengas)")
			else:
				t = "%s: %s" % [l["nombre"], l["como"]]
		draw_multiline_string(lap, pap.position + Vector2(62, 11.5), t, HORIZONTAL_ALIGNMENT_LEFT, pap.size.x - 70, 10, 2, Color("1c3d6e"))


## (19-oct) El nombre de la sección en una placa de latón atornillada al corcho (era una cinta de papel): grabado en
## oscuro, con el bisel con luz arriba y dos tornillos.
func _placa(r: Rect2, texto: String, f: Font) -> void:
	draw_rect(Rect2(r.position + Vector2(0.8, 1.4), r.size), Color(0, 0, 0, 0.35))   # su sombra en el corcho
	Dibujo.degradado_v(self, r, Dibujo.LATON_CLARO, Dibujo.LATON)
	draw_rect(r, Dibujo.LATON_OSCURO, false, 0.8)
	draw_line(r.position + Vector2(1, 1), Vector2(r.end.x - 1, r.position.y + 1), Color(1, 0.97, 0.85, 0.7), 0.6)
	for x in [r.position.x + 3.5, r.end.x - 3.5]:
		var c := Vector2(x, r.get_center().y)
		draw_circle(c, 1.3, Dibujo.LATON_OSCURO)
		draw_line(c - Vector2(0.9, 0.9), c + Vector2(0.9, 0.9), Color(0.25, 0.18, 0.06), 0.4)
	if f:
		var tam := Dibujo.tam_que_cabe(f, texto, r.size.x - 12.0, 7, 5)   # entre los dos tornillos
		draw_string(f, r.position + Vector2(6, 9.3), texto, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 12.0, tam, Color(1, 0.95, 0.8, 0.5))   # el filo del grabado
		draw_string(f, r.position + Vector2(6, 9), texto, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 12.0, tam, Color("3a2a10"))


## El visor, a la manera del detalle de recuerdos y estampillas: la chapita a la izquierda (se inclina hacia el cursor) con
## las flechas y «3 de 15» debajo; a la derecha, una tarjeta de papel con su clip: el nombre, la sección y cómo se gana.
class Visor extends Control:
	signal cerrar
	signal visto(id: String)
	var _ids: Array = []
	var _idx := 0
	var _ch: Control
	var _zona := Rect2()
	var _tarjeta := Rect2()
	var _caja: VBoxContainer
	var _nombre: Label
	var _sub: Label
	var _texto: Label
	var _cont: Label
	var _prev: Button
	var _sig: Button
	var _x: Button
	var _inc := Vector2.ZERO
	var _radio := 30.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		z_index = 5
		_caja = VBoxContainer.new()
		_caja.add_theme_constant_override("separation", 3)
		_caja.alignment = BoxContainer.ALIGNMENT_CENTER
		_caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_caja)
		_nombre = _etiqueta(Estilo.F_UI_NEGRITA, 13, Color("33240f"))
		_sub = _etiqueta(Estilo.F_UI, 8, Color(0.27, 0.2, 0.1, 0.72))
		_texto = _etiqueta(Estilo.F_MANO, 14, Color("1c3d6e"))
		_cont = Label.new()
		_cont.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_cont.add_theme_color_override("font_color", Color("e8c66a"))
		Estilo.poner_fuente(_cont, Estilo.F_UI_NEGRITA, 9)
		_cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_cont)
		_prev = _boton("‹", func(): _mover(-1))
		_sig = _boton("›", func(): _mover(1))
		_x = _boton("✕", func(): cerrar.emit())
		resized.connect(_acomodar)

	func _etiqueta(f: String, t: int, c: Color) -> Label:
		var l := Label.new()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", c)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Estilo.poner_fuente(l, f, t)
		_caja.add_child(l)
		return l

	func _boton(t: String, accion: Callable) -> Button:
		var b := BotonObjeto.new()
		b.text = t
		b.custom_minimum_size = Vector2(26, 20)
		b.pressed.connect(accion)
		add_child(b)
		return b

	func abrir(ids: Array, id: String) -> void:
		_ids = ids
		_idx = maxi(ids.find(id), 0)
		_mostrar()
		_acomodar.call_deferred()

	func _mover(d: int) -> void:
		if _ids.size() < 2:
			return
		_idx = (_idx + d + _ids.size()) % _ids.size()
		_mostrar()
		_acomodar.call_deferred()
		Audio.play("papel_tap", -12.0, 0.1)

	func _mostrar() -> void:
		var id: String = _ids[_idx]
		var l := Logros.logro(id)
		visto.emit(id)
		if _ch:
			_ch.queue_free()
		_ch = Chapita.new()
		_ch.logro = l
		_ch.levanta = 1.0
		_ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_ch)
		move_child(_ch, 0)
		_nombre.text = str(l["nombre"])
		_sub.text = ""
		for sec in Logros.secciones:
			if sec["id"] == l["seccion"]:
				_sub.text = str(sec["nombre"])
		_texto.text = str(l["como"])
		_cont.text = tr("%d de %d") % [_idx + 1, _ids.size()]
		_prev.visible = _ids.size() > 1
		_sig.visible = _ids.size() > 1
		_acomodar()
		queue_redraw()

	func _acomodar() -> void:
		var m := 8.0
		_zona = Rect2(m, m + 4.0, size.x * 0.36, size.y - 2.0 * m - 32.0)
		_tarjeta = Rect2(_zona.end.x + 14.0, m + 8.0, size.x - _zona.end.x - 14.0 - m, size.y - 2.0 * m - 8.0)
		_radio = minf(_zona.size.x, _zona.size.y) * 0.5 * 0.95
		if _ch:
			_ch.size = Vector2.ONE * _radio * 2.8
			_ch.position = _zona.get_center() - _ch.size / 2.0
			_ch.radio = _radio
		_caja.position = _tarjeta.position + Vector2(12, 22)
		_caja.size = Vector2(_tarjeta.size.x - 24.0, _tarjeta.size.y - 30.0)
		_ajustar_letra()
		_cont.position = Vector2(_zona.position.x, _zona.end.y + 8.0)
		_cont.size = Vector2(_zona.size.x, 14)
		_prev.position = Vector2(_zona.position.x + 4.0, _zona.end.y + 5.0)
		_sig.position = Vector2(_zona.end.x - 30.0, _zona.end.y + 5.0)
		_x.position = Vector2(size.x - m - 26.0, 2.0)
		_x.z_index = 2
		queue_redraw()

	## La letra más grande en que el texto ENTERO cabe en la tarjeta, como en el detalle de recuerdos.
	func _ajustar_letra() -> void:
		var f: Font = Estilo.fuente(Estilo.F_MANO)
		var fn: Font = Estilo.fuente(Estilo.F_UI_NEGRITA)
		var fs: Font = Estilo.fuente(Estilo.F_UI)
		if f == null or fn == null or fs == null or _tarjeta.size.x < 40.0:
			return
		Estilo.poner_fuente(_nombre, Estilo.F_UI_NEGRITA, 13)
		var ancho := _tarjeta.size.x - 24.0 - 4.0
		var alto_nombre := fn.get_multiline_string_size(_nombre.text, HORIZONTAL_ALIGNMENT_CENTER, ancho, 13).y
		var alto_sub := fs.get_multiline_string_size(_sub.text, HORIZONTAL_ALIGNMENT_CENTER, ancho, 8).y
		var disponible := _tarjeta.size.y - 30.0 - alto_nombre - alto_sub - 2.0 * 3.0 - 6.0
		var elegido := 8
		for t in [17, 15, 14, 13, 12, 11, 10, 9, 8]:
			Estilo.poner_fuente(_texto, Estilo.F_MANO, t)
			var lineas := maxi(int(round(f.get_multiline_string_size(_texto.text, HORIZONTAL_ALIGNMENT_CENTER, ancho, t).y / f.get_height(t))), 1)
			if lineas * _texto.get_line_height() + 3.0 <= disponible:
				elegido = t
				break
		Estilo.poner_fuente(_texto, Estilo.F_MANO, elegido)

	func _process(delta: float) -> void:
		if _ch == null:
			return
		var m := get_local_mouse_position()
		var obj := Vector2.ZERO
		if _zona.has_point(m):
			obj = Cromo.hacia(m, _zona.get_center(), _radio)
		_inc = Cromo.seguir(_inc, obj, minf(delta, 0.05), 10.0)
		_ch.inclinacion = _inc

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.05, 0.04, 0.9))   # el corcho, oscurecido atrás
		var t := _tarjeta
		var clip_p := Vector2(t.position.x + t.size.x * 0.5 - 7.0, t.position.y - 9.0)
		var atras := Estilo.objeto("clip_atras")
		if atras:
			draw_texture_rect(atras, Rect2(clip_p, Vector2(14, 38)), false)
		Dibujo.caja(self, Rect2(t.position + Vector2(2, 3), t.size), Color(0, 0, 0, 0.35), 2.0)
		Dibujo.caja(self, t, Color("f1e8cf"), 2.0)
		var g2 := Estilo.grano_papel()
		if g2:
			draw_texture_rect(g2, t.grow(-1), true, Color(1, 1, 1, 0.5))
		var frente := Estilo.objeto("clip_frente")
		if frente:
			draw_texture_rect(frente, Rect2(clip_p + Vector2(0.8, 1.3), Vector2(14, 38)), false, Color(0, 0, 0, 0.3))
			draw_texture_rect(frente, Rect2(clip_p, Vector2(14, 38)), false)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_LEFT and not _tarjeta.has_point(ev.position) and not _zona.has_point(ev.position):
				cerrar.emit()
			accept_event()

	## Esc, clic derecho y las flechas, mientras el visor está abierto: no le llegan al resto del escritorio.
	func _input(ev: InputEvent) -> void:
		if not is_visible_in_tree():
			return
		if ev.is_action_pressed("ui_cancel") or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT):
			cerrar.emit()
			get_viewport().set_input_as_handled()
		elif ev.is_action_pressed("ui_left"):
			_mover(-1)
			get_viewport().set_input_as_handled()
		elif ev.is_action_pressed("ui_right"):
			_mover(1)
			get_viewport().set_input_as_handled()
