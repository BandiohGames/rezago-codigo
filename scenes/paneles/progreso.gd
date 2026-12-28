extends VBoxContainer
## PROGRESO (playtest 15-oct M-5, desde el menú principal): la CARPETA DE PERSONAL del cartero, con tres pestañas de
## fichero como las de Opciones —RESUMEN · LOGROS · EXTRAS—. Todo sale de `Logros` (lo que suma entre partidas y
## sobrevive a «empezar de nuevo»): el % del juego visto, los finales, el expediente a máquina, el tablero de chapitas
## (el mismo que antes estaba en Opciones) y lo encontrado (estampillas, recuerdos, secretos), sin decir qué falta.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")
const PanelMenu := preload("res://scenes/paneles/menu.gd")
const C_HOJA := Color("efe3c4")   # la cartulina manila de la carpeta
const PAGINAS := ["RESUMEN", "LOGROS", "EXTRAS"]   # i18n

static var _ultima := 0

var _pestanas: Array = []
var _paginas: Array = []


func _init(con_pie: bool = true) -> void:
	add_theme_constant_override("separation", 0)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 2)
	fila.z_index = 1
	var sangria := Control.new()
	sangria.custom_minimum_size = Vector2(8, 0)
	fila.add_child(sangria)
	for i in PAGINAS.size():
		var p := PanelMenu.Pestana.new()
		p.text = tr(PAGINAS[i])
		p.custom_minimum_size = Vector2(92, 19)
		p.pressed.connect(_ir.bind(i))
		fila.add_child(p)
		_pestanas.append(p)
	add_child(fila)
	var hoja := PanelContainer.new()
	hoja.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := Estilo.hoja(C_HOJA, 12)
	sb.content_margin_top = 10
	sb.content_margin_bottom = 8
	hoja.add_theme_stylebox_override("panel", sb)
	add_child(hoja)
	for pg in [Resumen.new(), load("res://scenes/paneles/logros.gd").new(), Extras.new()]:
		pg.visible = false
		hoja.add_child(pg)
		_paginas.append(pg)
	if con_pie:   # dentro del menú, el «LISTO» es el del menú
		var aire := Control.new()
		aire.custom_minimum_size = Vector2(0, 7)
		add_child(aire)
		var pie := HBoxContainer.new()
		add_child(pie)
		var hueco := Control.new()
		hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pie.add_child(hueco)
		var listo := BotonObjeto.new()
		listo.text = tr("LISTO")
		listo.custom_minimum_size = Vector2(70, 22)
		listo.pressed.connect(_listo)
		pie.add_child(listo)
	_ir(_ultima)


func _ir(i: int) -> void:
	_ultima = clampi(i, 0, PAGINAS.size() - 1)
	for k in _paginas.size():
		_paginas[k].visible = k == _ultima
	for k in _pestanas.size():
		_pestanas[k].activa = k == _ultima
		_pestanas[k].queue_redraw()
	if is_inside_tree():
		Audio.play("papel", -10.0, 0.08)


func _listo() -> void:
	var n := get_parent()
	while n != null and not n.has_method("cerrar"):
		n = n.get_parent()
	if n != null:
		n.cerrar()


## RESUMEN: a la izquierda, el timbre de goma con el % del juego y los tres finales; a la derecha, el expediente a
## máquina con lo que hizo el cartero en todas sus partidas.
class Resumen extends Control:
	const FINALES := [["calido", "La mañana tibia"], ["agridulce", "La mañana nublada"], ["malo", "La mañana con lluvia"]]   # i18n
	const TINTA := Color("33240f")
	const VIOLETA := Color(0.36, 0.2, 0.5, 0.85)

	func _init() -> void:
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 186)
		resized.connect(queue_redraw)

	## El tiempo jugado, como lo anotaría un formulario: «3 h 12 min».
	static func horas(seg: float) -> String:
		var m := int(seg / 60.0)
		return TranslationServer.translate("%d h %02d min") % [m / 60, m % 60] if m >= 60 else TranslationServer.translate("%d min") % m

	func _draw() -> void:
		var maq: Font = Estilo.fuente(Estilo.F_MAQUINA)
		var ui: Font = Estilo.fuente(Estilo.F_UI)
		var mano: Font = Estilo.fuente(Estilo.F_ELISEO)
		if maq == null or ui == null:
			return
		var w := size.x
		# el membrete del expediente
		draw_string(maq, Vector2(6, 12), tr("CORREOS DE CHILE  ·  EXPEDIENTE DEL CARTERO  ·  RUTA 14"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(TINTA, 0.75))
		draw_line(Vector2(6, 16), Vector2(w - 6, 16), Color(TINTA, 0.3), 0.6)
		# (26-oct, Esteban: «separar lo acumulado de lo descubierto; aclarar qué cuenta el %») a la izquierda, lo DESCUBIERTO
		draw_string(ui, Vector2(14, 29), tr("DESCUBIERTO"), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(TINTA, 0.7))
		# el timbre de goma: el % del juego visto, estampado un poco torcido
		var c := Vector2(70, 72)
		draw_set_transform(c, -0.12, Vector2.ONE)
		draw_arc(Vector2.ZERO, 40.0, 0.0, TAU, 48, VIOLETA, 2.0, true)
		draw_arc(Vector2.ZERO, 35.0, 0.0, TAU, 48, Color(VIOLETA, 0.6), 0.8, true)
		Dibujo.texto_centrado(self, maq, "%d %%" % Logros.porcentaje(), Rect2(-36, -16, 72, 24), 20, VIOLETA)
		Dibujo.texto_centrado(self, maq, tr("DEL JUEGO"), Rect2(-36, 8, 72, 10), 7, VIOLETA)
		Dibujo.texto_centrado(self, maq, tr("VISTO"), Rect2(-36, 17, 72, 10), 7, VIOLETA)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# los tres finales: casillas; la vista lleva su nombre y un tic, la que falta, «¿?»
		var vistos: Array = Logros.vistos["finales"]
		draw_string(ui, Vector2(14, 138), tr("FINALES"), HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(TINTA, 0.7))
		for i in FINALES.size():
			var y := 143.0 + i * 14.0
			var caja := Rect2(14, y, 10, 10)
			draw_rect(caja, Color(TINTA, 0.7), false, 0.8)
			var visto: bool = vistos.has(FINALES[i][0])
			if visto:
				draw_polyline(PackedVector2Array([caja.position + Vector2(2, 5), caja.position + Vector2(4.5, 8), caja.position + Vector2(10, 0)]), Color("1e3a8c"), 1.3, true)
			draw_string(mano if mano else ui, Vector2(30, y + 9), tr(FINALES[i][1]) if visto else tr("¿?"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("1e3a8c") if visto else Color(TINTA, 0.45))
		# el expediente a máquina: cada dato en su renglón, con su línea de puntos
		var p: Dictionary = Logros.progreso
		var filas := [
			[tr("Partidas"), tr("%d  (terminadas: %d)") % [int(p["partidas"]), int(p["terminadas"])]],
			[tr("Tiempo en la oficina"), horas(float(p["segundos"]))],
			[tr("Cartas bien entregadas"), str(int(p["cartas_bien"]))],
			[tr("Fundamentadas (COINCIDE)"), str(int(p["fundamentadas"]))],
			[tr("Llamadas de la planilla"), str(int(p["llamadas"]))],
			[tr("Sobres del saco repartidos"), str(int(p["sobres"]))],
			[tr("Chapitas"), tr("%d de %d") % [Logros.cuantos(), Logros.lista.size()]],
		]
		var x0 := 160.0
		draw_string(ui, Vector2(x0, 29), tr("ACUMULADO · TODAS LAS PARTIDAS"), HORIZONTAL_ALIGNMENT_LEFT, w - x0 - 12.0, 7, Color(TINTA, 0.7))
		draw_line(Vector2(x0 - 6.0, 22), Vector2(x0 - 6.0, size.y - 6.0), Color(TINTA, 0.25), 0.6)   # la raya que separa las dos mitades
		# qué cuenta el timbre del %: lo de la izquierda, no lo acumulado
		draw_multiline_string(ui, Vector2(x0, 46.0 + filas.size() * 19.0 + 4.0), tr("Cuenta: chapitas, finales, estampillas, recuerdos y secretos."), HORIZONTAL_ALIGNMENT_LEFT, w - x0 - 12.0, 8, 2, Color(TINTA, 0.65))
		for i in filas.size():
			var y := 46.0 + i * 19.0
			var ancho_v := ui.get_string_size(filas[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			var x_fin := w - 12.0
			var tam := Dibujo.tam_que_cabe(ui, filas[i][0], x_fin - ancho_v - 12.0 - x0, 9, 6)   # (idiomas: lo largo, más chico)
			draw_string(ui, Vector2(x0, y), filas[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, tam, TINTA)
			var x_puntos := x0 + ui.get_string_size(filas[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x + 4.0
			var xp := x_puntos
			while xp < x_fin - ancho_v - 6.0:
				draw_circle(Vector2(xp, y - 2.0), 0.5, Color(TINTA, 0.35))
				xp += 4.0
			draw_string(ui, Vector2(x_fin - ancho_v, y), filas[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, TINTA)


## EXTRAS (26-oct, Esteban: «los puntos morados no dejan reconocer qué conseguiste»): las estampillas y los recuerdos que se han
## encontrado alguna vez, en miniatura y con un clic para verlos en grande (el mismo visor de la lata); lo que falta, un hueco
## oscuro con «?». Los secretos siguen siendo puntos: no se dice cuáles son ni cómo se encuentran.
class Extras extends Control:
	const TINTA := Color("33240f")
	const PanelRecuerdos := preload("res://scenes/paneles/recuerdos.gd")
	const ICONOS := ["res://art/progreso/sello.png", "res://art/progreso/lata.png", "res://art/progreso/nota.png"]
	var _items: Array = [[], []]      # [estampillas, recuerdos]: cada uno { …item del mosaico…, "tiene": ya lo encontraste }
	var _minis: Array = [[], []]
	var _det: Control
	var _cab: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]   # dónde va el título de cada ficha
	var _pt_secretos := Vector2.ZERO
	var _lado := 26.0
	var _nota: Texture2D = load("res://art/progreso/nota.png")   # (cargada al armarse: pedirla dentro de _draw la pintaba como un cuadrado liso)

	## Una miniatura: su dibujo (si la tienes) o un hueco oscuro con «?».
	class Mini extends Control:
		signal elegido
		var item: Dictionary = {}
		var escala := 1.0
		var icono: Texture2D   # la silueta tenue del mismo tipo de cosa, mientras no la tengas
		var _encima := false

		func _ready() -> void:
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if bool(item.get("tiene", false)) else Control.CURSOR_ARROW
			mouse_entered.connect(func():
				_encima = true
				queue_redraw())
			mouse_exited.connect(func():
				_encima = false
				queue_redraw())
			tooltip_text = str(item["nombre"]) if bool(item.get("tiene", false)) else tr("todavía falta")

		func _draw() -> void:
			var r := Rect2(Vector2.ZERO, size)
			var tiene := bool(item.get("tiene", false))
			if tiene and _encima:
				draw_rect(r.grow(1.0), Color(1, 0.93, 0.7, 0.55), false, 1.2)
			if icono:
				var l := minf(size.x, size.y) * 0.68 * escala
				# la que tienes, en violeta; la que falta, la misma silueta como una sombra oscura
				draw_texture_rect(icono, Rect2((size - Vector2(l, l)) * 0.5, Vector2(l, l)), false,
					Color(0.49, 0.35, 0.55) if tiene else Color(0.2, 0.14, 0.08, 0.55))

		func _gui_input(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and bool(item.get("tiene", false)):
				accept_event()
				elegido.emit()

	func _init() -> void:
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 186)
		resized.connect(_acomodar)

	func _ready() -> void:
		var pr: Node = PanelRecuerdos.new(false)
		var est: Array = pr._estampillas()
		var rec: Array = pr._recuerdos()
		pr.free()
		for it in est:
			it["tiene"] = Ajustes.ver_todo or (Logros.vistos["estampillas"] as Array).has(str(it["id"]))
		for it in rec:
			it["tiene"] = Ajustes.ver_todo or (Logros.vistos["recuerdos"] as Array).has(str((it["dato"] as Dictionary)["id"]))
		_items = [est, rec]
		for k in 2:
			for it in _items[k]:
				var m := Mini.new()
				m.item = it
				m.icono = load(ICONOS[k])
				m.elegido.connect(_abrir.bind(k, it))
				add_child(m)
				_minis[k].append(m)
		_det = PanelRecuerdos.Detalle.new()
		_det.visible = false
		_det.cerrar.connect(func(): _det.visible = false)
		add_child(_det)
		_acomodar()

	func _abrir(k: int, it: Dictionary) -> void:
		var tengo: Array = (_items[k] as Array).filter(func(x): return bool(x["tiene"]))
		_det.position = Vector2.ZERO
		_det.size = size
		_det.abrir(tengo, tengo.find(it), k == 0)
		Audio.play("papel_tap", -10.0, 0.1)

	## (26-oct, Esteban) Una sola cuadrícula para los tres grupos: 15 estampillas en una fila, 24 recuerdos en dos de 12 y los
	## secretos en otra, con el mismo paso y la misma salida a la izquierda. `ESCALA` iguala el peso visual: el sello es hueco
	## (llena la mitad de su caja) y la lata y la nota llenan más, así que esas dos van más chicas.
	const POR_FILA := [15, 12, 7]
	const ESCALA := [1.0, 0.82, 0.82]
	const X0 := 12.0

	func _paso() -> float:
		return minf(24.0, (size.x - 2.0 * X0) / 15.0)

	func _acomodar() -> void:
		if _minis[0].is_empty() and _minis[1].is_empty():
			return
		var p := _paso()
		_lado = p
		var y := 8.0
		for k in 2:
			_cab[k] = Vector2(X0, y)
			y += 15.0
			var cap: int = POR_FILA[k]
			for i in _minis[k].size():
				var m: Control = _minis[k][i]
				m.size = Vector2(p, p)
				m.escala = ESCALA[k]
				m.position = Vector2(X0 + (i % cap) * p, y + (i / cap) * p)
			y += ceilf(float(_minis[k].size()) / cap) * p + 12.0
		_cab[2] = Vector2(X0, y)
		_pt_secretos = Vector2(X0, y + 15.0)
		if _det:
			_det.size = size
		queue_redraw()

	func _draw() -> void:
		var ui: Font = Estilo.fuente(Estilo.F_UI)
		if ui == null:
			return
		var filas := [
			[tr("ESTAMPILLAS DEL ÁLBUM"), Logros.vistos_de("estampillas"), Logros.total_estampillas()],
			[tr("RECUERDOS DE LA LATA"), Logros.vistos_de("recuerdos"), Datos.coleccionables().size()],
			[tr("SECRETOS"), Logros.vistos_de("secretos"), Logros.total_secretos()],
		]
		for i in 3:
			var y: float = _cab[i].y
			draw_string(ui, Vector2(X0, y + 9), filas[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, TINTA)
			var cuenta := tr("%d de %d") % [filas[i][1], filas[i][2]]
			draw_string(ui, Vector2(size.x - 12 - ui.get_string_size(cuenta, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x, y + 9), cuenta, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, TINTA)
		# los secretos: una notita por cada uno, sin decir cuáles son (tenue hasta que la encuentras)
		var total: int = maxi(int(filas[2][2]), 1)
		var hay: int = int(filas[2][1])
		var paso := _paso()
		var l := paso * 0.68 * ESCALA[2]
		for k in total:
			var o := _pt_secretos + Vector2(k * paso + (paso - l) * 0.5, (paso - l) * 0.5)
			draw_texture_rect(_nota, Rect2(o, Vector2(l, l)), false, Color(0.2, 0.14, 0.08, 0.55) if k >= hay else Color(0.49, 0.35, 0.55))
