extends Button
## EL RELOJ DE PALETAS (Esteban: "de esos antiguos que son como los digitales, pero no son pantallas: se
## cambian los papeles con cada número, como el de la fecha"). Un marco de latón como el del fechador, con tres
## paletas: la hora, los minutos y a. m./p. m. Cuando cambia el minuto, la mitad de arriba de la paleta vieja cae
## sobre la bisagra y deja ver la nueva, como en uno de verdad. Clic: la hora y lo que falta (lo hace el escritorio).
## `sonando` > 0: tiembla (las 05:30, o un golpecito).

const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const Estilo := preload("res://scenes/componentes/estilo.gd")

const TAM := Vector2(62, 16)
const ANCHOS := [17.0, 17.0, 13.0]   # hora, minutos, a. m./p. m.
const SEP := [5.0, 2.0]              # entre hora y minutos van los dos puntos; entre minutos y a. m./p. m., nada

## La hora de la noche en minutos desde la medianoche.
var minutos := 22 * 60 + 30:
	set(v):
		minutos = v
		_mostrar()
var sonando := 0.0:
	set(v):
		sonando = v
		_temblar()

var _paletas: Array = []


func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	size = TAM
	custom_minimum_size = TAM
	var x := 3.0
	for i in 3:
		var p := Paleta.new()
		p.tam_letra = 6 if i == 2 else 9
		p.position = Vector2(x, 2.0)
		p.size = Vector2(ANCHOS[i], TAM.y - 4.0)
		add_child(p)
		_paletas.append(p)
		x += ANCHOS[i] + (SEP[i] if i < 2 else 0.0)
	_mostrar(true)
	pressed.connect(func(): Audio.play("clic", -10.0, 0.1))


func _textos() -> Array:
	var h := (minutos / 60) % 24
	var h12 := h % 12
	return [str(12 if h12 == 0 else h12), "%02d" % (minutos % 60), "AM" if h < 12 else "PM"]


func _mostrar(de_una := false) -> void:
	if _paletas.is_empty():
		return
	var t := _textos()
	for i in 3:
		_paletas[i].cambiar(t[i], de_una)


func _temblar() -> void:
	var dx := sin(Time.get_ticks_msec() * 0.09) * 0.8 * sonando
	var x := 3.0
	for i in 3:
		_paletas[i].position.x = x + dx
		x += ANCHOS[i] + (SEP[i] if i < 2 else 0.0)
	queue_redraw()


func _process(_d: float) -> void:
	if sonando > 0.0:
		_temblar()


func _draw() -> void:
	var dx := sin(Time.get_ticks_msec() * 0.09) * 0.8 * sonando
	var marco := Rect2(Vector2(dx, 0), TAM)
	Dibujo.caja(self, Rect2(marco.position + Vector2(1.5, 1.5), marco.size), Color(0, 0, 0, 0.45), 2.0)
	Dibujo.laton(self, marco, 2.0)
	# los dos puntos, pintados en el latón entre la hora y los minutos
	var cx := 3.0 + ANCHOS[0] + SEP[0] / 2.0 + dx
	for y in [6.0, 10.0]:
		draw_circle(Vector2(cx, y), 0.9, Color("2a1b10"))
		draw_circle(Vector2(cx - 0.2, y - 0.2), 0.4, Color(1, 0.9, 0.6, 0.35))


## Una paleta: dos mitades fijas (arriba la nueva, abajo la vieja) y, mientras cambia, la mitad que cae.
class Paleta extends Control:
	const DURA := 0.16   # lo que tarda en caer (una paleta de verdad es rapidísima)
	var tam_letra := 9
	var _nuevo := ""
	var _viejo := ""
	var _t := 1.0
	var _mitades: Array = []   # arriba nueva, abajo vieja, la que cae (arriba vieja), la que llega (abajo nueva)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		for i in 4:
			var m := Mitad.new()
			m.arriba = i % 2 == 0
			m.tam_letra = tam_letra
			add_child(m)
			_mitades.append(m)
		resized.connect(_acomodar)
		_acomodar()

	func _acomodar() -> void:
		for m in _mitades:
			m.size = Vector2(size.x, size.y / 2.0)
			m.alto_total = size.y
			m.position = Vector2(0, 0 if m.arriba else size.y / 2.0)
			m.pivot_offset = Vector2(0, size.y / 2.0 if m.arriba else 0.0)   # todas giran en la bisagra
		_poner()

	func cambiar(texto: String, de_una: bool) -> void:
		if texto == _nuevo:
			return
		_viejo = texto if de_una or _nuevo == "" else _nuevo
		_nuevo = texto
		_t = 1.0 if de_una or _viejo == _nuevo else 0.0
		_poner()

	func _process(d: float) -> void:
		if _t < 1.0:
			_t = minf(1.0, _t + d / DURA)
			_poner()

	func _poner() -> void:
		if _mitades.size() < 4:
			return
		_mitades[0].texto = _nuevo
		_mitades[1].texto = _viejo if _t < 1.0 else _nuevo
		var cae: Control = _mitades[2]
		var llega: Control = _mitades[3]
		cae.texto = _viejo
		llega.texto = _nuevo
		cae.visible = _t < 0.5
		llega.visible = _t >= 0.5 and _t < 1.0
		var k := cos(_t * PI)   # 1 → 0 → −1: la paleta de canto a mitad de camino
		cae.scale.y = maxf(0.001, k)
		llega.scale.y = maxf(0.001, -k)
		cae.sombra = 1.0 - k            # se oscurece al ir quedando de canto
		llega.sombra = 1.0 + k
		_mitades[1].sombra = 0.0 if _t >= 1.0 else 0.5 * (1.0 - absf(k))   # la sombra que la paleta echa abajo
		for m in _mitades:
			m.queue_redraw()


## Media paleta: el cartoncito negro con su mitad del número. Corta lo que sobra (clip_contents).
class Mitad extends Control:
	var arriba := true
	var texto := ""
	var tam_letra := 9
	var alto_total := 12.0
	var sombra := 0.0

	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# el cartón: oscuro, con algo de luz al centro (como las ruedas del fechador)
		if arriba:
			Dibujo.degradado_v(self, r, Color("0e0c0a"), Color("2e2a25"))
		else:
			Dibujo.degradado_v(self, r, Color("26221d"), Color("0a0908"))
		var f: Font = Estilo.fuente(Estilo.F_MAQUINA)
		if f:
			var y := alto_total * 0.5 + tam_letra * 0.38 - (0.0 if arriba else alto_total * 0.5)
			draw_string(f, Vector2(0, y), texto, HORIZONTAL_ALIGNMENT_CENTER, size.x, tam_letra, Color(0.93, 0.88, 0.76, 0.95))
		# la bisagra: una raya fina entre las dos mitades
		if arriba:
			draw_line(Vector2(0, size.y - 0.4), Vector2(size.x, size.y - 0.4), Color(0, 0, 0, 0.9), 0.8)
		else:
			draw_line(Vector2(0, 0.3), Vector2(size.x, 0.3), Color(1, 1, 1, 0.07), 0.6)
		if sombra > 0.0:
			draw_rect(r, Color(0, 0, 0, clampf(sombra, 0.0, 1.0) * 0.6))
