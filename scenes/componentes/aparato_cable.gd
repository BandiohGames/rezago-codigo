extends Button
## APARATO_CABLE: el teléfono y el citófono de la portería, en la repisa de abajo.
##
## Pedido de Esteban: el aparato FIJO (nada de levitar entero al pasar el ratón); al pasar el cursor se levanta
## SOLO el auricular (o el micrófono de mano de Tito), y el cable de resorte que lo une al aparato lo sigue con
## su física. Al salir, vuelve a su lugar y el cable se recoge rebotando.
##
## El cable es una cadena de puntos (Verlet): las puntas van pegadas al auricular y al aparato, el resto cuelga
## con gravedad, guarda su largo y se amortigua; se dibuja enroscado (un resorte) a lo largo de la cadena. Todo
## en subpasos fijos: estable aunque un cuadro tarde.
##
##   var tel := AparatoCable.new()
##   tel.modo = "telefono"     # o "citofono"
##   tel.pressed.connect(abrir_telefono)

const Estilo := preload("res://scenes/componentes/estilo.gd")

var modo := "telefono"
## Para probar/capturar sin ratón: >= 0 fuerza cuánto está levantado el auricular (meta del resorte).
var demo_alza := -1.0

const PUNTOS := 14
const GRAVEDAD := 260.0

var _base: Texture2D
var _auri: Texture2D
var _tam_base := Vector2.ZERO
var _tam_auri := Vector2.ZERO
var _reposo := Vector2.ZERO        # dónde descansa el auricular (su centro), en coordenadas del botón
var _alzado := Vector2.ZERO        # cuánto se levanta al pasar el ratón
var _giro_alzado := 0.0
var _ancla_auri := Vector2.ZERO    # dónde sale el cable del auricular (relativo a su centro, sin girar)
var _ancla_base := Vector2.ZERO    # dónde entra el cable en el aparato
var _largo := 0.0                  # largo del cable (un poco de holgura)

var _alza := 0.0
var _alza_v := 0.0
var _pts: Array = []
var _prev: Array = []
var _antes_hover := false


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for e in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(e, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))
	if modo == "telefono":
		_base = Estilo.objeto("telefono_base")
		_auri = Estilo.objeto("telefono_auricular")
		_tam_base = Vector2(64, 40)
		_tam_auri = Vector2(52, 16)
		_reposo = Vector2(32, 8.5)               # sobre las horquillas
		_alzado = Vector2(-6, -15)
		_giro_alzado = -0.22
		_ancla_auri = Vector2(-21, 4)           # bajo la copa de la boca (izquierda)
		_ancla_base = Vector2(10, 32)           # entra por detrás del cuerpo, a la izquierda
		_largo = 24.0
	else:
		_base = Estilo.objeto("citofono_base")
		_auri = Estilo.objeto("citofono_mic")
		_tam_base = Vector2(50, 40)
		_tam_auri = Vector2(16, 26)
		_reposo = Vector2(10, 21)                # colgado del gancho, a la izquierda de la caja
		_alzado = Vector2(-3, -17)
		_giro_alzado = 0.32
		_ancla_auri = Vector2(0, 11)            # abajo del micrófono
		_ancla_base = Vector2(21, 34)           # entra por detrás de la caja, abajo a la izquierda
		_largo = 20.0
	_iniciar_cable()


func _origen() -> Vector2:   # el aparato, apoyado abajo y centrado en el botón
	return Vector2((size.x - _tam_base.x) / 2.0, size.y - _tam_base.y)


func _pose_auri() -> Transform2D:
	var c := _origen() + _reposo + _alzado * _alza
	return Transform2D(_giro_alzado * _alza, c)


func _iniciar_cable() -> void:
	_pts.clear()
	_prev.clear()
	var a := _pose_auri() * _ancla_auri
	var b := _origen() + _ancla_base
	for i in PUNTOS:
		var p := a.lerp(b, i / float(PUNTOS - 1)) + Vector2(0, sin(i / float(PUNTOS - 1) * PI) * 4.0)
		_pts.append(p)
		_prev.append(p)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var encima := is_hovered() and not disabled
	if encima != _antes_hover:
		_antes_hover = encima
		# El micrófono de Tito suena como el teléfono (antes un clic que sonaba "a hueso"), más agudo
		Audio.play("descolgar" if encima else "colgar", -16.0 if modo == "telefono" else -18.0, 0.08)
	var meta := demo_alza if demo_alza >= 0.0 else (1.0 if encima else 0.0)
	var pasos := ceili(minf(delta, 0.1) / (1.0 / 240.0))
	var dt := minf(delta, 0.1) / float(maxi(pasos, 1))
	for _i in pasos:
		_alza_v += ((meta - _alza) * 220.0 - _alza_v * 20.0) * dt   # se levanta con un pelito de rebote
		_alza += _alza_v * dt
		_simular(dt)
	queue_redraw()


func _simular(dt: float) -> void:
	if _pts.size() != PUNTOS:
		_iniciar_cable()
	_pts[0] = _pose_auri() * _ancla_auri
	_pts[PUNTOS - 1] = _origen() + _ancla_base
	for i in range(1, PUNTOS - 1):   # Verlet: inercia amortiguada + gravedad
		var p: Vector2 = _pts[i]
		var v: Vector2 = (p - _prev[i]) * 0.985
		_prev[i] = p
		_pts[i] = p + v + Vector2(0, GRAVEDAD) * dt * dt
	var seg := _largo / float(PUNTOS - 1)
	for _k in 6:   # cada tramo guarda su largo (el resorte del cable: se estira apenas)
		for i in range(PUNTOS - 1):
			var a: Vector2 = _pts[i]
			var b: Vector2 = _pts[i + 1]
			var d := b - a
			var l := d.length()
			if l < 0.001:
				continue
			var corr := d * (1.0 - seg / l) * 0.5
			if i > 0:
				_pts[i] = a + corr
			if i + 1 < PUNTOS - 1:
				_pts[i + 1] = b - corr


func _draw() -> void:
	var o := _origen()
	var tinte := Color(0.65, 0.65, 0.65) if disabled else Color.WHITE
	# el cable va DETRÁS del aparato: su punta entra por atrás (dibujado encima se veía "cortado")
	_dibujar_cable()
	if _base:
		draw_texture_rect(_base, Rect2(o, _tam_base), false, tinte)
	if _auri:
		var xf := _pose_auri()
		# su sombra sobre el aparato: más lejos y más blanda cuanto más alto
		var off := Vector2(1.0, 1.5) + Vector2(2.0, 4.0) * _alza
		draw_set_transform(xf.origin + off, xf.get_rotation(), Vector2.ONE)
		draw_texture_rect(_auri, Rect2(-_tam_auri / 2.0, _tam_auri), false, Color(0, 0, 0, 0.3 - 0.1 * _alza))
		draw_set_transform(xf.origin, xf.get_rotation(), Vector2.ONE * (1.0 + 0.06 * _alza))
		draw_texture_rect(_auri, Rect2(-_tam_auri / 2.0, _tam_auri), false, tinte)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if modo == "citofono" and text != "":   # el nombre en la plaquita de latón
		var f := Estilo.fuente(Estilo.F_MAQUINA)
		if f:
			draw_string(f, o + Vector2(22, 34.3), text.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 20.0, 5, Color("3a2808"))


## El cable de resorte: a lo largo de la cadena, una espiral (se ve como rulos apretados) con su brillo.
func _dibujar_cable() -> void:
	if _pts.size() < 2:
		return
	var linea := PackedVector2Array()
	var brillo := PackedVector2Array()
	var paso := 0.0
	for i in range(_pts.size() - 1):
		var a: Vector2 = _pts[i]
		var b: Vector2 = _pts[i + 1]
		var d := b - a
		var l := d.length()
		if l < 0.001:
			continue
		var n := Vector2(-d.y, d.x) / l
		var k := 0.0
		while k < l:
			var q := a + d * (k / l)
			var fase := (paso + k) * 2.4
			linea.append(q + n * sin(fase) * 1.5)
			brillo.append(q + n * sin(fase) * 1.5 + Vector2(-0.35, -0.35))
			k += 0.6
		paso += l
	if linea.size() > 1:
		draw_polyline(linea, Color("101012"), 1.1, true)
		draw_polyline(brillo, Color(1, 1, 1, 0.16), 0.4, true)
