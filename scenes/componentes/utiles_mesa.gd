extends Control
## EL ABRECARTAS, en el cuero junto a los otros útiles (sin bandejita), con su cinta.
##
## Cómo se usa (lo que hacen los juegos de oficina que se sienten bien: el gesto va por un RIEL, no a
## mano alzada): al agarrarlo, la hoja se encaja sola en la esquina izquierda del borde de arriba del
## sobre. Desde ahí solo puede avanzar hacia la derecha por ese borde: el ratón tira y la hoja lo sigue
## con un poco de resistencia (el papel frena), nunca retrocede y nunca se sale de la línea. Se suelta
## y vuelve a la bandeja; el corte queda donde llegó y al agarrarlo de nuevo se encaja en ese punto.
## Mientras se sostiene, el cursor del sistema desaparece: se ve el abrecartas entero en la mano.
##
## No decide nada: le pregunta a la mesa (`util_toca`, `rect_corte`) y le avisa cuánto cortó (`util_cortar`).
## Este nodo es la bandeja (va DEBAJO de la carta abierta). El abrecartas en la mano lo dibuja `mano`,
## otro nodo de esta misma clase que la mesa pone encima de todo.

const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const Estilo := preload("res://scenes/componentes/estilo.gd")

const BANDEJA := Rect2(12, 174, 120, 29)          # coordenadas de la mesa: suelto, entre la nota y los otros útiles
const REPOSO := Vector2(39, 189)                   # dónde descansa la punta
const LARGO := 66.0
const ABRE_RECT := Rect2(Vector2(-1, -3.6), Vector2(70, 7.25))   # (19-oct) la pintura nueva (280×29): la punta al centro del alto
const ANG_CORTE := PI + 0.42                       # en el corte: la punta adelante, el mango atrás y arriba
const VEL_MAX := 460.0                             # px/s: más rápido que esto el papel no deja (21-oct: más fluido)
const RESORTE := 18.0                              # qué tan pegada sigue la hoja al ratón

## La pose del abrecartas: un objeto (no un diccionario) para que los tweens puedan animarla.
class Pose extends RefCounted:
	var punta := Vector2.ZERO
	var ang := 0.0
	var alza := 0.0


var mesa: Control = null
var es_mano := false                 # true: este nodo solo dibuja lo que está en la mano
var bandeja: Control = null          # (en el nodo mano) la bandeja de la que lee el estado

var pose := Pose.new()
var en_mano := false
var encajado := false                # la hoja ya está en la ranura (terminó de encajarse)
var _x_meta := 0.0                   # hasta dónde tira el ratón (coordenadas de la mesa)
var _ancla := 0.0                    # al encajarse: cuánto separa el ratón de la punta (el gesto es relativo:
                                     # la hoja no salta hasta donde estaba el ratón)
var _vel := 0.0                      # px/s a los que avanza la hoja ahora (para el temblor y el sonido)
# (Esteban: al hacer clic no debe aparecer junto al sobre): el ACERCAMIENTO GUIADO. Agarrado,
# el abrecartas recorre un camino fijo (un arco) desde donde reposa hasta la ranura; cuánto avanza lo decide
# el ratón al subir hacia el sobre (como el corte: riel, no mano alzada). Al llegar, encaja con un golpecito.
var acercando := false
var _hov := 0.0                       # al pasar el cursor se levanta un poco (como la lupa y el marcador)
var _hov_antes := false
var _s := 0.0                        # 0..1: avance por el camino
var _desde := Vector2.ZERO           # de dónde parte la punta
var _hasta := Vector2.ZERO           # la ranura
var _raton0 := Vector2.ZERO          # dónde estaba el ratón al agarrarlo
var _t := 0.0
var _vuelta: Tween


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # (19-oct) la pintura nueva viene grande
	if es_mano:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 30
		return
	position = BANDEJA.position
	size = BANDEJA.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	pose.punta = REPOSO
	pose.ang = 0.0


func _process(d: float) -> void:
	_t += d
	queue_redraw()
	if es_mano:
		return
	# Aparece y desaparece CON los otros útiles (cuando hay carta en la mesa) y se apaga como
	# ellos cuando no sirve (ya cortado); al pasar el cursor levita un poco, como ellos
	visible = mesa != null and mesa.carta_id != ""
	var sirve: bool = mesa != null and mesa.util_toca("abrecartas")
	modulate.a = 1.0 if (sirve or en_mano) else 0.4
	var encima := not en_mano and sirve and _toca(mesa.get_local_mouse_position()) if mesa else false
	if encima != _hov_antes:
		_hov_antes = encima
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if encima else Control.CURSOR_ARROW
		if encima:
			Audio.play("hover", 0.0, 0.12)
	_hov = lerpf(_hov, 1.0 if encima else 0.0, 1.0 - exp(-d * 16.0))
	if en_mano and acercando and mesa:
		_acercar(d)
		return
	if not (en_mano and encajado and mesa):
		_vel = 0.0
		return
	# la hoja sigue al ratón por el riel: con resorte (no salta), con tope de velocidad (el papel
	# frena) y solo hacia adelante
	var r: Rect2 = mesa.rect_corte()
	_x_meta = maxf(_x_meta, mesa.get_local_mouse_position().x - _ancla)
	var x := pose.punta.x
	var paso := clampf((minf(_x_meta, r.end.x + 3.0) - x) * RESORTE * d, 0.0, VEL_MAX * d)
	_vel = lerpf(_vel, paso / maxf(d, 0.001), 0.3)
	x += paso
	# tiembla un poco al avanzar: la hoja va rasgando fibras
	var temblor := sin(_t * 70.0) * 0.35 * clampf(_vel / VEL_MAX, 0.0, 1.0)
	pose.punta = Vector2(x, r.position.y + temblor)
	pose.ang = ANG_CORTE - 0.06 * clampf(_vel / VEL_MAX, 0.0, 1.0)   # se inclina hacia atrás al empujar
	if paso > 0.0:
		mesa.util_cortar(x, _vel)


## ¿El ratón está sobre el abrecartas en reposo? (`p` en coordenadas de la mesa)
func _toca(p: Vector2) -> bool:
	var b := REPOSO + Vector2(LARGO, 0)
	return Geometry2D.get_closest_point_to_segment(p, REPOSO, b).distance_to(p) < 9.0


func _gui_input(ev: InputEvent) -> void:
	if mesa == null:
		return
	var p: Vector2 = mesa.get_local_mouse_position()
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed and not en_mano and _toca(p):
			accept_event()
			if not mesa.util_toca("abrecartas"):
				_sacudir()
				return
			agarrar()
		elif not ev.pressed and en_mano:
			accept_event()
			soltar()


## Se agarra: vuela hasta la ranura (donde quedó el corte) y se encaja con un golpecito.
func agarrar() -> void:
	if _vuelta:
		_vuelta.kill()
	en_mano = true
	encajado = false
	acercando = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	Audio.play("metal_tap", -10.0, 0.08)
	var r: Rect2 = mesa.rect_corte()
	_hasta = Vector2(r.position.x + r.size.x * mesa.progreso_corte(), r.position.y)
	_desde = pose.punta
	_raton0 = mesa.get_local_mouse_position()
	_s = 0.0
	_vuelta = create_tween()   # se levanta un poco de la mesa (en la mano)
	_vuelta.tween_property(pose, "alza", 0.45, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## (Esteban: «el corte guiado está bien, pero llegar hasta el inicio no debería ser guiado»): el abrecartas
## va LIBRE en la mano, siguiendo al ratón con un resorte suave; al acercarse a la esquina del corte se va girando
## hacia la pose de cortar, y cuando la punta llega cerca, la ranura lo "atrapa" (un imán corto) y encaja.
const IMAN := 28.0          # a esta distancia de la ranura, la atrapa (21-oct, tester: costaba empezar el corte)
const GIRA := 90.0          # desde esta distancia empieza a girar hacia la pose de corte
func _acercar(d: float) -> void:
	var raton: Vector2 = mesa.get_local_mouse_position() + Vector2(-4, 6)   # la punta, un poco por delante de los dedos
	var dist := raton.distance_to(_hasta)
	if dist < IMAN:   # el imán: la punta se va sola a la ranura
		raton = raton.lerp(_hasta, 1.0 - dist / IMAN)
	pose.punta = pose.punta.lerp(raton, 1.0 - exp(-d * 22.0))
	var g := clampf(1.0 - (pose.punta.distance_to(_hasta) - IMAN) / (GIRA - IMAN), 0.0, 1.0)
	pose.ang = lerp_angle(-0.35, ANG_CORTE, g * g * (3.0 - 2.0 * g))
	pose.alza = 0.5 - 0.15 * g
	if pose.punta.distance_to(_hasta) < 4.0:
		encajar()


## Termina el acercamiento de una vez: la hoja en la ranura, con su golpecito (también para las pruebas y
## el atajo de abrir de golpe).
func encajar() -> void:
	if not (en_mano and acercando):
		return
	acercando = false
	encajado = true
	_s = 1.0
	pose.punta = _hasta
	pose.ang = ANG_CORTE
	pose.alza = 0.35
	_x_meta = pose.punta.x
	_ancla = mesa.get_local_mouse_position().x - pose.punta.x
	Audio.play("papel_tap", -6.0, 0.05)
	Audio.play("metal_tap", -14.0, 0.05)
	pose.alza = 0.6   # el encaje: baja de golpe a la ranura (se ve el clic)
	var tw := create_tween()
	tw.tween_property(pose, "alza", 0.35, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Se suelta (o terminó de cortar): sale de la ranura hacia arriba y vuelve a la bandeja.
func soltar() -> void:
	if not en_mano:
		return
	en_mano = false
	encajado = false
	acercando = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _vuelta:
		_vuelta.kill()
	_vuelta = create_tween()
	_vuelta.tween_property(pose, "punta", pose.punta + Vector2(10, -14), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_vuelta.parallel().tween_property(pose, "alza", 1.0, 0.10)
	_volver()


func _volver() -> void:
	if _vuelta == null or not _vuelta.is_valid():
		_vuelta = create_tween()
	_vuelta.tween_property(pose, "punta", REPOSO, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_vuelta.parallel().tween_property(pose, "ang", 0.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_vuelta.parallel().tween_property(pose, "alza", 0.0, 0.30)
	_vuelta.tween_callback(Audio.play.bind("metal_tap", -12.0, 0.1))


## Cancelar (Esc, cambiar de carta): si está en la mano, vuelve a la bandeja.
func cancelar() -> void:
	if en_mano:
		en_mano = false
		encajado = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_volver()


func _sacudir() -> void:
	Audio.play("negar", -4.0, 0.0)
	var tw := create_tween()
	for dx in [2.5, -2.5, 1.5, 0.0]:
		tw.tween_property(pose, "punta", REPOSO + Vector2(dx, 0), 0.04)


# ------------------------------------------------------------------ pintar

func _draw() -> void:
	if es_mano:
		if bandeja == null or not bandeja.en_mano and bandeja.pose.alza <= 0.0:
			return
		var po: Pose = bandeja.pose
		if bandeja.acercando and bandeja.mesa:   # adónde va: la línea de «cortar aquí» a lo largo del borde de arriba
			# (19-oct, Esteban: «el simbolito se ve raro, línea gruesa, no se entiende»): la convención de siempre, rayitas
			# finas sueltas (no se pisan) que se apagan a lo largo del borde, y una puntita rellena al inicio que dice hacia
			# dónde se corta
			var h: Vector2 = bandeja._hasta
			var r: Rect2 = bandeja.mesa.rect_corte()
			var a := 0.5 + 0.2 * sin(_t * 4.0)
			var largo := r.end.x - h.x - 4.0
			var x := 7.0
			while x < largo:
				var t := x / largo
				draw_line(Vector2(h.x + x, h.y - 1.0), Vector2(h.x + minf(x + 3.0, largo), h.y - 1.0), Color(0.22, 0.18, 0.14, a * (1.0 - t * 0.85)), 0.8)
				x += 5.5
			draw_colored_polygon(PackedVector2Array([h + Vector2(0.5, -3.6), h + Vector2(5.0, -1.0), h + Vector2(0.5, 1.6)]), Color(0.22, 0.18, 0.14, a + 0.2))
		_util(po.punta, po.ang, po.alza, bandeja.encajado)
		return
	# (Esteban: la bandejita se veía sobrepuesta): sin caja. El abrecartas reposa directo en el cuero,
	# como la lupa y el marcador; cuando está en la mano queda la huella clara donde descansa (el cuero menos
	# gastado bajo él).
	Dibujo.cinta(self, tr("Abrecartas"), REPOSO - BANDEJA.position + Vector2(33, 11), 7, en_mano)   # su nombre, como los otros útiles
	var abre := Estilo.objeto("abrecartas")
	if en_mano or pose.alza > 0.0:
		var huella := Estilo.objeto("abrecartas_huella")   # (19-oct) su silueta: el cuero más oscuro y el filo claro
		if huella or abre:
			draw_set_transform(REPOSO - BANDEJA.position, 0.0, Vector2.ONE)
			if huella:
				draw_texture_rect(huella, ABRE_RECT, false)
			else:
				draw_texture_rect(abre, ABRE_RECT, false, Color(1, 0.95, 0.8, 0.05))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var punta := pose.punta - BANDEJA.position
	_util(punta + Vector2(0, -2.5 * _hov), pose.ang, 0.12 * _hov, false)
	if mesa and mesa.util_toca("abrecartas"):   # cuando sirve: un destello corre por la hoja cada ~3 s
		_destello(punta, pose.ang)


## La pista de que sirve (antes un resplandor redondo detrás): la luz de la lámpara corre por la
## hoja de acero, de la guarda a la punta, cada ~3 s, como cuando se mueve un metal bajo la luz.
func _destello(punta: Vector2, ang: float) -> void:
	var ciclo := fmod(_t, 3.0)
	if ciclo > 0.5:
		return
	var x := lerpf(38.0, 3.0, ciclo / 0.5)
	draw_set_transform(punta, ang, Vector2.ONE)
	for k in 4:
		var a := (0.55 - k * 0.12) * sin(ciclo / 0.5 * PI)
		draw_line(Vector2(x + k * 1.5, -1.1), Vector2(x + k * 1.5 + 2.0, 0.9), Color(1, 1, 0.95, maxf(a, 0.0)), 1.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Dibuja el abrecartas con la punta en `punta`, el cuerpo hacia `ang`. `alza`: 0 = apoyado, 1 = en el
## aire (sombra más lejos y difusa, un poco más grande). `dentro`: la punta metida en la ranura (los
## primeros píxeles de la hoja se ven a través del papel, apagados).
func _util(punta: Vector2, ang: float, alza: float, dentro: bool) -> void:
	var s := 1.0 + 0.12 * alza
	var off := Vector2(1.5 + 7.0 * alza, 2.0 + 10.0 * alza)
	var abre := Estilo.objeto("abrecartas")
	if abre:   # Pintado en relieve; la sombra es su misma silueta, más lejos y blanda en el aire
		var rr := ABRE_RECT
		for k in 2:
			draw_set_transform(punta + off + Vector2(k, k) * (0.4 + alza), ang, Vector2(s, s))
			draw_texture_rect(abre, rr, false, Color(0, 0, 0, (0.22 - 0.08 * alza) * (1.0 - k * 0.4)))
		draw_set_transform(punta, ang, Vector2(s, s))
		draw_texture_rect(abre, rr, false)
	else:
		draw_set_transform(punta + off, ang, Vector2(s, s))
		_forma(true)
		draw_set_transform(punta, ang, Vector2(s, s))
		_forma(false)
	if dentro:   # lo que va dentro del sobre: tapado por el papel de la tira
		draw_colored_polygon(PackedVector2Array([Vector2(-1, -3.5), Vector2(8, -3.5), Vector2(8, 3.5), Vector2(-1, 3.5)]), Color(0.91, 0.86, 0.75, 0.72))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _forma(sombra: bool) -> void:
	var som := Color(0, 0, 0, 0.28)
	# hoja de acero con filo y un vaceo, guarda de latón, mango de hueso con remaches
	var hoja := PackedVector2Array([Vector2(0, 0), Vector2(9, -2.6), Vector2(40, -2.4), Vector2(40, 2.4), Vector2(9, 2.6)])
	var guarda := Rect2(40, -4.0, 3.5, 8.0)
	var mango := PackedVector2Array([Vector2(43.5, -3.2), Vector2(62, -3.6), Vector2(66, -1.5), Vector2(66, 1.5), Vector2(62, 3.6), Vector2(43.5, 3.2)])
	if sombra:
		draw_colored_polygon(hoja, som)
		draw_rect(guarda, som)
		draw_colored_polygon(mango, som)
		return
	draw_polygon(hoja, PackedColorArray([Color("e8ecf0"), Color("f4f6f8"), Color("c9ced4"), Color("8a9098"), Color("a4aab2")]))
	draw_line(Vector2(9, -0.4), Vector2(38, -0.4), Color(1, 1, 1, 0.75), 0.8)      # el filo con luz
	draw_line(Vector2(12, 1.2), Vector2(38, 1.2), Color(0.35, 0.38, 0.42, 0.6), 0.6)
	draw_polyline(PackedVector2Array([Vector2(0, 0), Vector2(9, -2.6), Vector2(40, -2.4), Vector2(40, 2.4), Vector2(9, 2.6), Vector2(0, 0)]), Color("4a5058"), 0.7, true)
	Dibujo.laton(self, guarda, 0.8)
	draw_polygon(mango, PackedColorArray([Color("efe6cf"), Color("e2d6b8"), Color("c9bb98"), Color("b4a582"), Color("cfc2a2"), Color("e6dcc2")]))
	draw_polyline(PackedVector2Array([Vector2(43.5, -3.2), Vector2(62, -3.6), Vector2(66, -1.5), Vector2(66, 1.5), Vector2(62, 3.6), Vector2(43.5, 3.2)]), Color("6a5a3a"), 0.7, true)
	for x in [49.0, 58.0]:
		draw_circle(Vector2(x, 0), 1.1, Dibujo.LATON)
		draw_circle(Vector2(x - 0.3, -0.3), 0.4, Color(1, 1, 1, 0.7))
	draw_line(Vector2(45, -2.0), Vector2(63, -2.2), Color(1, 1, 1, 0.45), 0.7)
	# la veta del hueso: dos rayas finas y torcidas, apenas
	draw_polyline(PackedVector2Array([Vector2(45, 1.6), Vector2(51, 1.2), Vector2(56, 1.9), Vector2(61, 1.4)]), Color(0.55, 0.45, 0.28, 0.35), 0.5, true)
	draw_polyline(PackedVector2Array([Vector2(52, -1.0), Vector2(55, -1.4), Vector2(60, -0.9)]), Color(0.55, 0.45, 0.28, 0.25), 0.5, true)
	# el pomo de latón en la punta del mango
	var pomo := PackedVector2Array([Vector2(65.5, -1.9), Vector2(67.8, -1.2), Vector2(68.4, 0), Vector2(67.8, 1.2), Vector2(65.5, 1.9)])
	draw_polygon(pomo, PackedColorArray([Dibujo.LATON_CLARO, Dibujo.LATON, Dibujo.LATON, Dibujo.LATON_OSCURO, Dibujo.LATON_OSCURO]))
	# la guarda con sus dos anillos, y el vaceo de la hoja (la canaleta del medio, en sombra)
	draw_line(Vector2(41.2, -3.6), Vector2(41.2, 3.6), Color(0.3, 0.2, 0.05, 0.5), 0.5)
	draw_line(Vector2(42.4, -3.6), Vector2(42.4, 3.6), Color(1, 0.95, 0.7, 0.5), 0.5)
	draw_line(Vector2(14, 0.35), Vector2(36, 0.35), Color(0.45, 0.48, 0.52, 0.55), 0.7)
	draw_line(Vector2(1.5, -0.2), Vector2(6, -1.4), Color(1, 1, 1, 0.8), 0.5)   # la punta, con un brillo
