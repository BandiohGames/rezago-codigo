extends Control
## BARRA DE SELLOS: una barra de madera con los tres sellos de goma que sale por el borde derecho de la mesa y queda
## sobre el sobre. El golpe ocurre al APRETAR (no al soltar): el sello baja, toca el papel con un golpe seco y deja su
## marca justo debajo. Al soltar vuelve a subir. Si la mesa dice que no (falta la casa en el mapa), el sello se sacude.
##
## (Esteban: «un punto medio con Papers, Please, con algo propio; los sellos se ven básicos y el texto flota»):
## · al PASAR el ratón por un sello, ese sello se levanta un poco (listo para golpear) y EL SOBRE SE ACOMODA SOLO debajo
##   de él (`mesa.apuntar_sello`): la sensación de "posicionar" sin arrastrar, y la marca cae siempre dentro del sobre;
## · (Esteban: «desde arriba, respetando la perspectiva del juego; nada de texto flotando; más compacto»):
##   cada sello se ve DESDE ARRIBA, del tamaño de antes: el taco de madera biselado con su veta, el pomo torneado
##   (sus anillos y el brillo de la lámpara) y, en el taco, la etiqueta de papel con la palabra que estampa. Para qué
##   sirve cada uno lo dice el papelito de pista de la mesa al pasar el ratón (`mesa.apuntar_sello`);
## · al salir, la barra se desliza suave y los sellos la siguen con un leve desfase, uno tras otro.

const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const Estilo := preload("res://scenes/componentes/estilo.gd")

const SELLOS := ["entregar", "devolver", "rezago"]
const ROTULO := {"entregar": "ENTREGAR", "devolver": "DEVOLVER", "rezago": "REZAGO"}   # i18n
const AYUDA := {"entregar": "a quien va dirigida", "devolver": "a quien la escribió", "rezago": "guardarla sin entregar"}   # i18n
const ANCHO := 84.0
const Y_SELLO := [104.0, 142.0, 180.0]     # centro de cada sello (coordenadas de la mesa): ahí cae la marca
const CARA := Vector2(50, 29)              # la goma: del mismo tamaño que la marca que deja

var mesa: Control = null
var fuera := 0.0:                           # 0 = guardada (asoma la manilla), 1 = afuera
	set(v):
		fuera = v
		_colocar()
var _bajo := {"entregar": 0.0, "devolver": 0.0, "rezago": 0.0}
var _alto := {"entregar": 0.0, "devolver": 0.0, "rezago": 0.0}   # 0..1: levantado por el ratón
var _apretado := ""
var _encima := ""


func _ready() -> void:
	size = Vector2(ANCHO, 294)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func(): _apuntar(""))
	_colocar()


func _colocar() -> void:
	if mesa == null:
		return
	position = Vector2(lerpf(mesa.size.x + 4.0, mesa.size.x - ANCHO, fuera), 0)
	visible = fuera > 0.0
	if fuera < 0.95 and _encima != "":
		_apuntar("")


func _process(d: float) -> void:
	# si la barra sale con el ratón ya encima (y quieto), no llega ningún movimiento: se mira dónde está
	# (sin moverse, Godot puede seguir creyendo que está sobre la mesa: eso vale; algo ajeno encima, no)
	if visible and fuera >= 0.95 and _apretado == "" and mesa:
		var h := get_viewport().gui_get_hovered_control()
		var ajeno := h != null and h != self and h != mesa and not mesa.is_ancestor_of(h)
		var p := get_local_mouse_position()
		if not ajeno and Rect2(Vector2.ZERO, size).has_point(p):
			_apuntar(_sello_en(p))
	# (auditoría 26-oct: «el sobre no se acomoda hasta que saco el cursor y lo vuelvo a poner») si el ratón ya estaba sobre un
	# sello cuando la mesa todavía no podía acomodar el sobre, el aviso se perdía: se repite hasta que la mesa lo recibe
	if _encima != "" and mesa and fuera >= 0.95 and mesa.get("_apuntado") != _encima:
		mesa.apuntar_sello(_encima)
	for s in SELLOS:   # el levantarse sigue al ratón, suave
		_alto[s] = move_toward(_alto[s], 1.0 if s == _encima and _apretado == "" else 0.0, d * 7.0)
	queue_redraw()


## El centro de un sello con la barra afuera, en coordenadas de la mesa (ahí cae la marca).
func centro_afuera(sello: String) -> Vector2:
	var x := (mesa.size.x if mesa else 384.0) - ANCHO
	return Vector2(x + _cx(), Y_SELLO[SELLOS.find(sello)])


func _cx() -> float:
	return ANCHO * 0.5 + 2.0


## Qué sello está bajo el punto (coordenadas de la barra), o "".
func _sello_en(p: Vector2) -> String:
	for i in SELLOS.size():
		var c := Vector2(_cx(), Y_SELLO[i])
		if Rect2(c - CARA * 0.5 - Vector2(3, 3), CARA + Vector2(6, 6)).has_point(p):
			return SELLOS[i]
	return ""


func _apuntar(s: String) -> void:
	if s == _encima:
		return
	_encima = s
	# (playtest 15-oct: «sobre los sellos, la manito extendida, no la pluma»): encima de un sello, la mano abierta
	mouse_default_cursor_shape = Control.CURSOR_DRAG if s != "" else Control.CURSOR_ARROW
	if mesa and mesa.has_method("apuntar_sello"):
		mesa.apuntar_sello(s)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		_apuntar(_sello_en(ev.position) if fuera >= 0.95 else "")
		return
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	if ev.pressed:
		if fuera < 0.95 or mesa == null:
			return
		var s := _sello_en(ev.position)
		if s != "":
			accept_event()
			if not mesa.golpe_sello(s):   # (si se acepta, el sello baja cuando el sobre está debajo: lo pide la mesa)
				_sacudir(s)
	elif _apretado != "":
		var s := _apretado
		_apretado = ""
		create_tween().tween_method(func(v: float): _bajo[s] = v, 1.0, 0.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## El golpe: baja en un instante (anticipación mínima), queda apretado mientras el botón esté abajo.
func _golpe(s: String) -> void:
	_apretado = s
	create_tween().tween_method(func(v: float): _bajo[s] = v, 0.0, 1.0, 0.045).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Para pruebas y atajos: golpe y vuelta, sin ratón.
func golpe_y_vuelta(s: String) -> void:
	_golpe(s)
	var tw := create_tween()
	tw.tween_interval(0.14)
	tw.tween_method(func(v: float): _bajo[s] = v, 1.0, 0.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_apretado = ""


func _sacudir(s: String) -> void:
	Audio.play("negar", -4.0, 0.0)
	var tw := create_tween()
	for v in [0.25, -0.2, 0.15, 0.0]:
		tw.tween_method(func(x: float): _bajo[s] = x, _bajo[s], v, 0.04)


func _draw() -> void:
	# la barra: un riel de madera que sale de debajo del mueble, con una manilla de latón para tirarla
	var tabla := Rect2(6, Y_SELLO[0] - 22.0, ANCHO - 6.0, Y_SELLO[2] - Y_SELLO[0] + 44.0)
	Dibujo.caja(self, Rect2(tabla.position + Vector2(3, 4), tabla.size), Color(0, 0, 0, 0.38), 5.0)
	var m := Estilo.madera()
	if m:
		draw_texture_rect(m, tabla, true, Color(0.5, 0.33, 0.19))
	else:
		draw_rect(tabla, Color("5e3c20"))
	Dibujo.degradado_h(self, Rect2(tabla.position + Vector2(1, 1), Vector2(12, tabla.size.y - 2)), Color(1, 0.85, 0.6, 0.16), Color(1, 0.85, 0.6, 0.0))
	draw_rect(tabla, Color("2a1709"), false, 1.0)
	var mid := tabla.position.y + tabla.size.y * 0.5
	Dibujo.laton(self, Rect2(0, mid - 18, 8, 36), 3.0)     # la manilla
	draw_line(Vector2(4, mid - 12), Vector2(4, mid + 12), Color(0.3, 0.2, 0.05, 0.6), 1.0)
	for i in SELLOS.size():   # las ventanas caladas en la barra, bajo cada sello (por ahí baja la goma)
		var c := Vector2(_cx(), Y_SELLO[i])
		Dibujo.caja(self, Rect2(c - CARA * 0.5 - Vector2(3, 3), CARA + Vector2(6, 6)), Color(0, 0, 0, 0.45), 3.0)
	for i in SELLOS.size():
		var s: String = SELLOS[i]
		# los sellos siguen a la barra con un leve desfase al salir (el de arriba primero)
		var llega := clampf((fuera - 0.12 * i) / (1.0 - 0.24), 0.0, 1.0)
		var atraso := (1.0 - llega * llega * (3.0 - 2.0 * llega)) * 14.0
		_sello(s, Vector2(_cx() + atraso, Y_SELLO[i]), _bajo[s], _alto[s])


## Un sello de goma VISTO DESDE ARRIBA. `b`: 0..1 cuánto está apretado contra el papel (se aleja de la cámara: más
## chico, sombra pegada); `h`: 0..1 levantado por el ratón (más cerca: un poco más grande, sombra más lejos).
func _sello(s: String, c: Vector2, b: float, h: float) -> void:
	var tinta := Dibujo.color_lacre(s)
	var esc := 1.0 - 0.09 * b + 0.06 * h
	var so := Vector2(3.0, 4.5) * (1.0 - b) + Vector2(2.0, 3.0) * h
	draw_set_transform(c + so, 0.0, Vector2(esc, esc))
	Dibujo.caja(self, Rect2(-CARA * 0.5, CARA), Color(0, 0, 0, 0.34 * (1.0 - b * 0.6) * (1.0 - h * 0.3)), 4.0)
	draw_set_transform(c, 0.0, Vector2(esc, esc))
	# la goma entintada asoma apenas por el borde del taco
	Dibujo.caja(self, Rect2(-CARA * 0.5, CARA), tinta.darkened(0.3), 3.5)
	# el taco: madera con veta, biselado (luz arriba a la izquierda, sombra abajo a la derecha)
	var t := Rect2(-CARA * 0.5 + Vector2(1.5, 1.5), CARA - Vector2(3, 3))
	var mad := Estilo.madera()
	if mad:
		draw_texture_rect(mad, t, true, Color(0.82, 0.58, 0.36))
	else:
		draw_rect(t, Color("9a6c40"))
	Dibujo.degradado_h(self, t, Color(1, 0.9, 0.72, 0.12), Color(0, 0, 0, 0.14))
	draw_line(t.position + Vector2(0.5, 0.5), Vector2(t.end.x - 0.5, t.position.y + 0.5), Color(1, 0.92, 0.75, 0.6), 1.0)
	draw_line(t.position + Vector2(0.5, 0.5), Vector2(t.position.x + 0.5, t.end.y - 0.5), Color(1, 0.92, 0.75, 0.4), 1.0)
	draw_line(Vector2(t.position.x + 0.5, t.end.y - 0.5), t.end - Vector2(0.5, 0.5), Color(0.12, 0.06, 0.02, 0.6), 1.0)
	draw_line(Vector2(t.end.x - 0.5, t.position.y + 0.5), t.end - Vector2(0.5, 0.5), Color(0.12, 0.06, 0.02, 0.5), 1.0)
	draw_rect(t.grow(0.5), Color("2a1709"), false, 0.8)
	# la etiqueta de papel en el taco, abajo, con la palabra que estampa en su tinta
	var et := Rect2(Vector2(-20, 5.5), Vector2(40, 7.5))
	draw_rect(Rect2(et.position + Vector2(0.4, 0.6), et.size), Color(0, 0, 0, 0.25))
	draw_rect(et, Color("f1e8cf"))
	var fb: Font = Estilo.fuente(Estilo.F_UI_NEGRITA)
	if fb:
		draw_string(fb, Vector2(et.position.x, et.position.y + 6.0), tr(ROTULO[s]), HORIZONTAL_ALIGNMENT_CENTER, et.size.x, 6, tinta.darkened(0.1))
	if h > 0.01:   # el elegido: un hilo de su tinta alrededor de la etiqueta
		draw_rect(et.grow(1.0), Color(tinta, 0.75 * h), false, 0.8)
	# el pomo torneado, desde arriba: la base ancha, sus anillos y la cúpula con el brillo de la lámpara
	var pc := Vector2(0, -4.5)
	draw_circle(pc + Vector2(1.0, 1.6), 10.0, Color(0, 0, 0, 0.32))
	draw_circle(pc, 9.6, Color("4a2a14"))                       # la base
	draw_arc(pc, 9.6, 0.0, TAU, 32, Color("2a1709"), 0.8, true)
	draw_circle(pc, 7.6, Color("8a5a30"))                       # el anillo torneado
	draw_arc(pc, 7.6, PI * 1.0, PI * 1.6, 12, Color(1, 0.85, 0.6, 0.45), 0.7, true)
	for k in 7:   # la cúpula: del borde oscuro al centro claro, corrida hacia la luz
		var u := k / 6.0
		draw_circle(pc + Vector2(-1.2, -1.4) * u, 6.2 * (1.0 - 0.6 * u), Color("5e3820").lerp(Color("dcaa70"), u))
	draw_circle(pc + Vector2(-2.3, -2.6), 1.5, Color(1, 0.96, 0.86, 0.7))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
