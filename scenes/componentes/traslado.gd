extends Control
## EL TRASLADO (PROPUESTA_TRANSICIONES.md): lo que tocas es lo que llega. La libreta o el mapa salen de su
## lugar en la columna, viajan en un arco hasta el atril (creciendo y enderezándose, con la sombra que se aleja
## mientras van en el aire), se asientan con un pequeño rebote y se ABREN ahí: la libreta gira la tapa sobre el lomo;
## el mapa se despliega en acordeón, panel por panel, y después baja la mitad de abajo. Cerrar es el mismo camino al
## revés, hasta su lugar.
##
## Lo que se anima es una FOTO en vivo de la interfaz real (la libreta o el mapa de verdad, dibujados en un
## SubViewport): al terminar de abrir, la interfaz pasa al atril tal cual; al cerrar, se saca del atril y se dibuja
## igual. Así no se toca su lógica (clics, scroll, chinches). Un clic durante el traslado lo termina al tiro.
##
##   var t := Traslado.new();  t.que = "mapa";  t.abrir = true;  t.contenido = panel;  t.desde = …;  t.hasta = …
##   t.al_terminar = func(c): …;  add_child(t)

signal termino

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")

var que := "libreta"
var abrir := true
var contenido: Control
var desde := Rect2()          # dónde está el objeto en la columna (px del escritorio)
var giro_desde := -0.1        # cómo está girado ahí
var hasta := Rect2()          # el hueco del atril, donde la interfaz queda abierta
var tema: Theme
var escala_pantalla := 1.0
var retraso := 0.0
var lapiz_desde := Vector2.ZERO   # libreta: dónde está el lápiz en la columna (su centro); ZERO = al lado del objeto
var al_terminar: Callable

var viaje := 0.0:             # 0 = en su lugar de la columna, 1 = en el atril
	set(v):
		viaje = v
		queue_redraw()
var apertura := 0.0:          # 0 = cerrada / plegado, 1 = abierta / desplegado
	set(v):
		_sonar_pliegues(apertura, v)
		apertura = v
		queue_redraw()
var asiento := 0.0:           # el rebote al apoyarse en el atril
	set(v):
		asiento = v
		queue_redraw()

var _vp: SubViewport
var _raiz: Control
var _foto: Texture2D
var _tw: Tween
var _listo := false
var _esperando := false   # durante el `retraso` no se dibuja: mientras tanto el objeto sigue en su lugar (lo dibuja su ícono)


func _ready() -> void:
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	# la foto en vivo: la interfaz real, en un lienzo aparte, a la resolución de la pantalla
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.size = Vector2i((hasta.size * escala_pantalla).ceil())
	_vp.size_2d_override = Vector2i(hasta.size.ceil())
	_vp.size_2d_override_stretch = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	add_child(_vp)
	_raiz = Control.new()
	_raiz.theme = tema
	_raiz.size = hasta.size
	_vp.add_child(_raiz)
	if contenido.get_parent():
		contenido.get_parent().remove_child(contenido)
	contenido.position = Vector2.ZERO
	contenido.size = hasta.size
	_raiz.add_child(contenido)
	contenido.size = hasta.size
	_foto = _vp.get_texture()
	if que == "libreta":
		_crear_lapiz.call_deferred()
		lapiz_t = 0.0 if abrir else 1.0
		var tl := create_tween()
		if retraso > 0.0:
			tl.tween_interval(retraso)
		if abrir:
			tl.tween_interval(0.05)
			tl.tween_property(self, "lapiz_t", 0.6, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tl.tween_property(self, "lapiz_t", 1.0, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)   # rueda y se frena
		else:
			tl.tween_property(self, "lapiz_t", 0.6, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tl.tween_property(self, "lapiz_t", 0.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	viaje = 0.0 if abrir else 1.0
	apertura = 0.0 if abrir else 1.0
	_listo = true
	_tw = create_tween()
	if retraso > 0.0:
		_esperando = true
		_tw.tween_interval(retraso)
		_tw.tween_callback(func():
			_esperando = false
			queue_redraw())
	if abrir:
		_tw.tween_callback(Audio.play.bind("papel", -10.0, 0.1))   # lo toma de la columna
		_tw.tween_property(self, "viaje", 1.0, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_tw.tween_callback(Audio.play.bind("cuero_tap" if que == "libreta" else "papel_tap", -4.0, 0.08))
		_tw.tween_property(self, "asiento", 1.0, 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_tw.tween_property(self, "asiento", 0.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if que == "libreta":
			# Grabaciones reales: el roce del cuero y la tapa que cae (Ultra-Edward, CC0)
			_tw.tween_callback(Audio.play.bind("libreta_abre", -2.0, 0.04))
			_tw.tween_property(self, "apertura", 1.0, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		else:
			# En dos gestos: baja la portada; un respiro; se abre el acordeón. El sonido: un mapa de
			# verdad desplegándose (Breviceps, CC0), que dura lo mismo que los dos gestos
			_tw.tween_callback(Audio.play.bind("mapa_abre", -3.0, 0.04))   # (Brokenphono, «Paper Unfolding Refolding», CC0)
			_tw.tween_property(self, "apertura", 0.4, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_tw.tween_interval(0.05)
			_tw.tween_property(self, "apertura", 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		if que == "libreta":
			_tw.tween_property(self, "apertura", 0.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_tw.tween_callback(Audio.play.bind("libreta_cierra", -3.0, 0.05))   # la tapa que se cierra (qubodup, CC0)
		else:
			_tw.tween_callback(Audio.play.bind("mapa_cierra", -4.0, 0.04))   # el papel que se vuelve a doblar (Brokenphono, CC0)
			_tw.tween_property(self, "apertura", 0.4, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_tw.tween_property(self, "apertura", 0.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tw.tween_property(self, "viaje", 0.0, 0.58).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_tw.tween_callback(Audio.play.bind("cuero_tap" if que == "libreta" else "papel_tap", -10.0, 0.08))
	_tw.tween_callback(_terminar)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		accept_event()
		terminar_ya()


## Lo termina en el acto (un clic, Esc, o porque empieza otro).
func terminar_ya() -> void:
	if not _listo:
		return
	if _tw and _tw.is_valid():
		_tw.kill()
	_terminar()


func _terminar() -> void:
	if not _listo:
		return
	_listo = false
	if contenido and is_instance_valid(contenido) and contenido.get_parent() == _raiz:
		_raiz.remove_child(contenido)
	if al_terminar.is_valid():
		al_terminar.call(contenido)
	termino.emit()
	queue_free()


# ======================================================================= el dibujo

## Dónde está y cómo está el objeto en este momento del viaje: {centro, escala (Vector2), giro, alto}.
func _pose(tam_final: Vector2, centro_final: Vector2) -> Dictionary:
	var e := viaje
	var alto := sin(PI * e) * 22.0                       # cuánto se levanta de la mesa en el camino
	var centro := desde.get_center().lerp(centro_final, e) + Vector2(0, -alto * 0.9)
	var esc := (desde.size / tam_final).lerp(Vector2.ONE, e)
	esc *= 1.0 + 0.05 * sin(PI * e)                      # un poco más grande en el aire (más cerca)
	esc *= Vector2(1.0 + 0.025 * asiento, 1.0 - 0.03 * asiento)   # al apoyarse, se aplasta apenas
	return {"centro": centro, "esc": esc, "giro": lerpf(giro_desde, 0.0, e), "alto": alto}


func _draw() -> void:
	if not _listo or _esperando:
		return
	# En la columna, el objeto está bajo la luz del cuarto (~18 % más oscuro, medido); en el atril, no: el color
	# pasa de uno al otro durante el viaje, sin salto
	var en_columna := Color(0.824, 0.796, 0.88) if que == "libreta" else Color(0.733, 0.672, 0.709)   # (medido en cada ícono)
	var luz := en_columna.lerp(Color.WHITE, smoothstep(0.0, 1.0, viaje))
	if not modulate.is_equal_approx(luz):
		modulate = luz
	if que == "libreta":
		_libreta()
	else:
		_mapa()


## La sombra del objeto en la mesa: cuando está en el aire, se corre y se ablanda.
func _sombra(r: Rect2, alto: float) -> void:
	var off := Vector2(3.0, 4.0) + Vector2(1.0, 1.4) * alto * 0.5
	for i in 4:
		var g := i * (1.0 + alto * 0.12)
		draw_rect(Rect2(r.position + off - Vector2(g, g), r.size + Vector2(g, g) * 2.0), Color(0, 0, 0, (0.13 - i * 0.025) * (1.0 - alto / 40.0)))


# ---------------------------------------------------------------- la libreta

## La libreta (Esteban: «se abre como un cofre; la tapa empieza mucho más abajo de lo que se ve en la
## interfaz, como si el lápiz y la cinta estuvieran dentro»). El libro es solo la parte de la interfaz que es libro
## (todo menos el pie, donde se apoya el lápiz y cuelga la cinta: `PIE_LIBRETA`). La tapa gira 180° sobre el LOMO
## (a la izquierda), como un libro y no como una tapa de baúl: se angosta hacia el lomo con su canto a la vista, pasa
## de canto y cae del otro lado mostrando su revés (el cartón forrado), que después se desvanece; la hoja de abajo
## sale de la penumbra. El lápiz y la cinta aparecen al pie a medida que se abre.
const PIE_LIBRETA := 14.0   # = PanelLibreta.PIE
const INCLINA := 0.05       # cuánto sube hacia la cámara el borde libre al girar (apenas: es una tapa de libro)


func _libreta() -> void:
	var W := hasta.size.x
	var Hb := hasta.size.y - PIE_LIBRETA
	var libro := Vector2(W, Hb)
	var p := _pose(libro, hasta.position + libro / 2.0)
	var esc: Vector2 = p["esc"]
	var base := Transform2D(p["giro"], p["centro"]).scaled_local(esc)
	draw_set_transform_matrix(base)
	var r := Rect2(-libro / 2.0, libro)
	_sombra(r, p["alto"])
	# el canto de las hojas (el grosor del bloque), a la derecha y abajo. (Esteban: «el grosor se mantiene
	# y luego desaparece, porque no está en la interfaz») es la vista de costado del libro mientras va inclinado en el
	# aire; al asentarse plano en el atril se ve desde arriba y ya no asoma: calza exacto con la libreta de la interfaz
	canto_libreta(self, W, Hb, (1.0 - smoothstep(0.35, 1.0, viaje)) if apertura <= 0.0 else 0.0)
	# (Esteban: «la tapa simplemente desaparece; que se entienda que dio la vuelta y está detrás de las
	# hojas») 1.º la tapa gira sobre el lomo y cae a la izquierda, mostrando su revés; 2.º sigue dando la vuelta: se
	# angosta hacia el lomo y se mete por DEBAJO del bloque de hojas (como queda la libreta abierta en la interfaz)
	var f := clampf(apertura / 0.62, 0.0, 1.0)
	var vuelta := clampf((apertura - 0.62) / 0.38, 0.0, 1.0)
	var ang := PI * f + PI * 0.5 * smoothstep(0.0, 1.0, vuelta)
	var co := cos(ang)
	var si := sin(ang)
	if vuelta > 0.0:   # la tapa pasando por detrás: a la izquierda del lomo, cada vez más angosta y en sombra
		var xl := -W / 2.0 + W * co
		var osc := 1.0 - 0.55 * vuelta
		var lomo0 := Vector2(-W / 2.0, -Hb / 2.0)
		var lomo1 := Vector2(-W / 2.0, Hb / 2.0)
		_poli([Vector2(xl, -Hb / 2.0 + 2.0 * vuelta), lomo0, lomo1, Vector2(xl, Hb / 2.0 - 2.0 * vuelta)],
			[Color("cbb98e") * Color(osc, osc, osc), Color("d9c9a2") * Color(osc * 0.8, osc * 0.8, osc * 0.8), Color("c9b78d") * Color(osc * 0.8, osc * 0.8, osc * 0.8), Color("bba97f") * Color(osc, osc, osc)])
		draw_line(Vector2(xl, -Hb / 2.0 + 2.0 * vuelta), Vector2(xl, Hb / 2.0 - 2.0 * vuelta), Color(0.16, 0.09, 0.03, 0.8), 2.0)   # su canto
		_poli([Vector2(-W / 2.0 - 8.0, -Hb / 2.0), lomo0, lomo1, Vector2(-W / 2.0 - 8.0, Hb / 2.0)],   # la sombra donde se mete
			[Color(0, 0, 0, 0), Color(0, 0, 0, 0.35 * vuelta), Color(0, 0, 0, 0.35 * vuelta), Color(0, 0, 0, 0)])
	if apertura > 0.0:
		# la libreta abierta (la interfaz real, sin el pie) y, debajo, el pie con el lápiz y la cinta, que aparecen
		var fs := _foto.get_size()
		var k_libro := Hb / hasta.size.y
		draw_texture_rect_region(_foto, r, Rect2(Vector2.ZERO, Vector2(fs.x, fs.y * k_libro)))
		# la cinta: se desenrolla hacia abajo (sale de entre las hojas a medida que se abre la tapa)
		var baja := smoothstep(0.45, 0.9, apertura)
		if baja > 0.0:
			var cx := 17.0 + (W - 26.0) * 0.7   # = PanelLibreta: la cinta, al 70 % de la hoja
			var cr := Rect2(cx - 7.0, Hb - 3.0, 14.0, (PIE_LIBRETA + 3.0) * baja)
			var px := fs / hasta.size
			draw_texture_rect_region(_foto, Rect2(Vector2(-W / 2.0, -Hb / 2.0) + cr.position, cr.size), Rect2(cr.position * px, cr.size * px))
		# la penumbra bajo la tapa (mientras no pasó de canto) y su sombra sobre la hoja, que se va al abrirse
		if co > 0.0:
			var borde := -W / 2.0 + W * co
			var oscuro := Color(0.08, 0.05, 0.03, 0.5 * co)
			_poli([r.position, Vector2(borde, r.position.y), Vector2(borde, r.end.y), Vector2(r.position.x, r.end.y)], [oscuro, oscuro, oscuro, oscuro])
		var sombra := 0.32 * sin(PI * clampf(f * 1.3, 0.0, 1.0))
		if sombra > 0.01:
			var x0 := -W / 2.0 + W * maxf(co, 0.0)
			var largo := 10.0 + 40.0 * si
			_poli([Vector2(x0, r.position.y), Vector2(minf(x0 + largo, r.end.x), r.position.y), Vector2(minf(x0 + largo, r.end.x), r.end.y), Vector2(x0, r.end.y)],
				[Color(0, 0, 0, sombra), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, sombra)])
	var t := Transform2D(Vector2(co, -INCLINA * si), Vector2(0, 1), Vector2(-W / 2.0 * (1.0 - co), -INCLINA * si * W / 2.0))
	var e0 := t * Vector2(W / 2.0, -Hb / 2.0)
	var e1 := t * Vector2(W / 2.0, Hb / 2.0)
	if co > 0.02:   # la tapa, de frente: se angosta hacia el lomo
		if apertura > 0.0:   # el canto del cartón en el borde libre
			_poli([e0, e1, e1 + Vector2(2.0 * si, 3.0 * si), e0 + Vector2(2.0 * si, 3.0 * si)], [Color("3a200c"), Color("2a1608"), Color("2a1608"), Color("3a200c")])
		draw_set_transform_matrix(base * t)
		tapa_libreta(self, W, Hb, 0.1 * sin(PI * apertura))
	elif co < -0.02 and vuelta <= 0.0:   # pasó de canto: cae del otro lado del lomo y se ve su revés (cartón forrado)
		var a := 1.0
		if a > 0.01:
			var lomo0 := Vector2(-W / 2.0, -Hb / 2.0)
			var lomo1 := Vector2(-W / 2.0, Hb / 2.0)
			var luz := 0.12 * si   # mientras va levantada agarra la luz
			_poli([lomo0, e0, e1, lomo1], [Color("d9c9a2").lightened(luz) * Color(1, 1, 1, a), Color("cbb98e").lightened(luz) * Color(1, 1, 1, a),
				Color("bba97f") * Color(1, 1, 1, a), Color("c9b78d") * Color(1, 1, 1, a)])
			draw_polyline(PackedVector2Array([lomo0, e0, e1, lomo1]), Color(0.25, 0.14, 0.06, 0.6 * a), 1.2)
			_poli([e0, e1, e1 + Vector2(-2.0 * si, 3.0 * si), e0 + Vector2(-2.0 * si, 3.0 * si)], [Color(0.23, 0.13, 0.05, a), Color(0.16, 0.09, 0.03, a), Color(0.16, 0.09, 0.03, a), Color(0.23, 0.13, 0.05, a)])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_poner_lapiz()


## El lápiz acompaña a la libreta (Esteban: «una sombra rectangular detrás; que no pase de una versión
## a otra»): es EL MISMO lápiz en el ícono, en el viaje y en la interfaz (`PanelLibreta.Lapiz`, el hexágono de verdad);
## aquí solo cambian su lugar, su giro y su tamaño. Sale parado al lado de la libreta, viaja un pelito detrás de ella
## girando hasta quedar acostado, y se apoya al pie, justo donde lo deja la interfaz.
const LAPIZ_ESC_ICONO := 0.255
const LAPIZ_GIRO_ICONO := PI / 2.0 + 0.1
var _lapiz_n: Control = null
## (Esteban: «se mueve con demasiada velocidad») el lápiz tiene su propio tiempo, más pausado que el viaje
## de la libreta: sale con ella, baja tranquilo y termina de rodar mientras se abre la tapa.
var lapiz_t := 0.0:
	set(v):
		lapiz_t = v
		_poner_lapiz()


func _crear_lapiz() -> void:
	var L: GDScript = load("res://scenes/paneles/libreta.gd")
	_lapiz_n = L.Lapiz.new()
	_lapiz_n.mouse_filter = Control.MOUSE_FILTER_IGNORE

	add_child(_lapiz_n)
	_lapiz_n.set_process(false)   # sin su física de rodar
	_poner_lapiz()


## (Esteban: «pasa desapercibido, como si desapareciera de un lugar y apareciera en otro») el lápiz va por
## AFUERA de la libreta: se levanta de la columna, baja por la derecha del atril girando hasta quedar acostado, se
## apoya en el pie y RUEDA hasta su lugar (sus caras giran de verdad). Llega un poco antes que la tapa se abra.
func _poner_lapiz() -> void:
	if _lapiz_n == null:
		return
	_lapiz_n.visible = not _esperando
	var Hb := hasta.size.y - PIE_LIBRETA
	var med: Vector2 = _lapiz_n.size / 2.0
	var final := hasta.position + Vector2(14.0, Hb - 1.0) + med   # PanelLibreta._acomodar: el lápiz en (14, alto − 1)
	var inicio := lapiz_desde if lapiz_desde != Vector2.ZERO else desde.position + Vector2(desde.size.x + 7.0, desde.size.y * 0.5)
	var esquina := Vector2(hasta.end.x - med.x * 0.55, final.y)   # donde toca el pie, a la derecha
	var u := lapiz_t
	var a := smoothstep(0.0, 1.0, clampf(u / 0.6, 0.0, 1.0))      # 1.º: baja por la derecha (en el aire)
	var b := smoothstep(0.0, 1.0, clampf((u - 0.6) / 0.4, 0.0, 1.0))   # 2.º: rueda por el pie
	var c := Vector2.ZERO
	if u < 0.6:
		var ctrl := Vector2(maxf(inicio.x, esquina.x) + 30.0, inicio.y + (esquina.y - inicio.y) * 0.35)
		c = inicio.lerp(ctrl, a).lerp(ctrl.lerp(esquina, a), a) + Vector2(0, -sin(PI * a) * 14.0)
	else:
		c = esquina.lerp(final, b)
	_lapiz_n.scale = Vector2.ONE * lerpf(LAPIZ_ESC_ICONO, 1.0, a) * (1.0 + 0.06 * sin(PI * a))
	_lapiz_n.rotation = lerpf(LAPIZ_GIRO_ICONO, -0.035, a)
	_lapiz_n.position = c - med
	# al rodar, sus caras giran: un número entero de vueltas (así llega igual a como lo deja la interfaz)
	var R: float = _lapiz_n.R
	var vueltas := roundf(esquina.distance_to(final) / (TAU * R))
	_lapiz_n.phi = -TAU * vueltas * (1.0 - b) if u >= 0.6 else -TAU * vueltas
	_lapiz_n.queue_redraw()
	if u >= 0.6 and not _rodo:
		_rodo = true
		Audio.play("madera_down", -14.0, 0.15)   # toca el atril
	elif u < 0.6:
		_rodo = false


var _rodo := false


## LA TAPA DE LA LIBRETA, una sola para el ícono y el traslado (Esteban: «al final de la transición no
## calza con el ícono: el grosor aparece de golpe y la etiqueta se agranda de golpe»). Todo en proporción al tamaño del
## libro (la referencia es el ícono: 44 × 38), así en chico es exactamente el ícono y en grande, la misma tapa con más
## detalle (lo que no cabe en chico, como «CORREOS» y el barrio a máquina, aparece de a poco al crecer).
## `W`, `H`: el tamaño del libro; se dibuja centrado en el origen.
static func tapa_libreta(ci: CanvasItem, W: float, H: float, luz: float = 0.0) -> void:
	var u := W / 44.0
	var v := H / 38.0
	var r := Rect2(-W / 2.0, -H / 2.0, W, H)
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(W / 2.0, -H / 2.0), r.end, Vector2(-W / 2.0, H / 2.0)]),
		PackedColorArray([Color("7a4a26").lightened(luz), Color("5e3519").lightened(luz), Color("3e220f").lightened(luz * 0.5), Color("55301a").lightened(luz)]))
	var grano := Estilo.grano_papel()
	var detalle := smoothstep(70.0, 170.0, W)   # 0 en el ícono, 1 en el atril
	if grano and detalle > 0.0:
		ci.draw_texture_rect(grano, r, true, Color(1, 1, 1, 0.5 * detalle))
	ci.draw_rect(r, Color("2a160a"), false, maxf(1.0, u * 0.8))
	ci.draw_rect(Rect2(r.position, Vector2(6.0 * u, H)), Color(0, 0, 0, 0.25))   # el lomo
	for i in 6:   # la costura del lomo
		ci.draw_line(Vector2(-15.5 * u, (-16.0 + i * 6.4) * v), Vector2(-15.5 * u, (-13.5 + i * 6.4) * v), Color(0.95, 0.8, 0.55, 0.35), maxf(0.8, u * 0.6))
	var k := 6.0 * minf(u, v)   # los esquineros de latón
	for c in [[-1, -1], [1, -1], [-1, 1], [1, 1]]:
		var o := Vector2(c[0] * W / 2.0, c[1] * H / 2.0)
		ci.draw_colored_polygon(PackedVector2Array([o, o + Vector2(-c[0] * k, 0), o + Vector2(0, -c[1] * k)]), Color("c9a24a"))
		ci.draw_line(o + Vector2(-c[0] * k, 0), o + Vector2(0, -c[1] * k), Color("8a6a1e"), maxf(0.5, u * 0.4))
	# el filete dorado
	var oro := Color(0.85, 0.7, 0.35)
	ci.draw_rect(Rect2(-14.5 * u, -15.5 * v, 35.0 * u, 31.0 * v), Color(oro, 0.55), false, maxf(0.6, u * 0.6))
	ci.draw_rect(Rect2(-13.5 * u, -14.5 * v, 33.0 * u, 29.0 * v), Color(oro, 0.3 * detalle), false, maxf(0.4, u * 0.3))
	# «CORREOS» en oro: en chico, una raya dorada; al crecer, las letras
	var maq := Estilo.fuente(Estilo.F_MAQUINA)
	ci.draw_line(Vector2(-7.0 * u, -12.5 * v), Vector2(11.0 * u, -12.5 * v), Color(oro, 0.8 * (1.0 - detalle)), 1.4 * v)
	if maq and detalle > 0.0:
		var tc := Rect2(-9.0 * u, -14.3 * v, 22.0 * u, 3.6 * v)
		Dibujo.texto_centrado(ci, maq, "C O R R E O S", Rect2(tc.position + Vector2(0.12, 0.15) * u, tc.size), int(2.5 * v), Color(0, 0, 0, 0.45 * detalle))
		Dibujo.texto_centrado(ci, maq, "C O R R E O S", tc, int(2.5 * v), Color(oro, detalle))
	# la etiqueta de Eliseo: papel, marco a tinta, «Ruta 14», una raya y (en grande) el barrio a máquina
	var et := Rect2(-10.0 * u, -8.0 * v, 25.0 * u, 15.0 * v)
	ci.draw_rect(Rect2(et.position + Vector2(0.25, 0.35) * u, et.size), Color(0, 0, 0, 0.3))
	ci.draw_rect(et, Color("efe5c8"))
	if grano and detalle > 0.0:
		ci.draw_texture_rect(grano, et, true, Color(1, 1, 1, detalle))
	ci.draw_rect(Rect2(-9.0 * u, -7.0 * v, 23.0 * u, 13.0 * v), Color(0.11, 0.23, 0.43, 0.6), false, maxf(0.5, u * 0.35))
	var fe := Estilo.fuente(Estilo.F_ELISEO)
	if fe:
		ci.draw_string(fe, Vector2(et.position.x, 0.5 * v - 1.0 * v * detalle), TranslationServer.translate("Ruta 14"), HORIZONTAL_ALIGNMENT_CENTER, et.size.x, Dibujo.tam_que_cabe(fe, TranslationServer.translate("Ruta 14"), 19.0 * u, int(round(7.0 * v))), Color("1c3a6e"))   # (27-oct) «Маршрут 14» / «Route 14» se salían del marco
	ci.draw_line(Vector2(-5.0 * u, (3.2 - 0.6 * detalle) * v), Vector2(10.0 * u, (3.2 - 0.6 * detalle) * v), Color(0.3, 0.27, 0.24, 0.6), maxf(0.6, u * 0.12))
	if maq and detalle > 0.0:
		Dibujo.texto_centrado(ci, maq, TranslationServer.translate("Villa Las Golondrinas"), Rect2(et.position.x, 3.3 * v, et.size.x, 1.6 * v), int(1.35 * v), Color(0.18, 0.16, 0.14, detalle))
		Dibujo.texto_centrado(ci, maq, TranslationServer.translate("E. Fuentes · desde 1966"), Rect2(et.position.x, 4.85 * v, et.size.x, 1.15 * v), int(1.0 * v), Color(0.3, 0.27, 0.24, detalle))


## El canto de las hojas de la libreta cerrada (su grosor, a la derecha y abajo), en la misma proporción del ícono.
## `k` 1 = como en el ícono; 0 = no asoma (plana en el atril, vista desde arriba).
static func canto_libreta(ci: CanvasItem, W: float, H: float, k: float = 1.0) -> void:
	if k <= 0.01:
		return
	var u := W / 44.0 * k
	var v := H / 38.0 * k
	ci.draw_polygon(PackedVector2Array([Vector2(W / 2.0, -H / 2.0 + 2.0 * v), Vector2(W / 2.0 + 3.0 * u, -H / 2.0 + 4.0 * v), Vector2(W / 2.0 + 3.0 * u, H / 2.0 + 2.0 * v), Vector2(W / 2.0, H / 2.0)]),
		PackedColorArray([Color("d9cba4"), Color("b9a984"), Color("a8987a"), Color("cfc09a")]))
	ci.draw_polygon(PackedVector2Array([Vector2(-W / 2.0, H / 2.0), Vector2(W / 2.0, H / 2.0), Vector2(W / 2.0 + 3.0 * u, H / 2.0 + 2.0 * v), Vector2(-W / 2.0 + 3.0 * u, H / 2.0 + 2.0 * v)]),
		PackedColorArray([Color("cfc09a"), Color("cfc09a"), Color("a8987a"), Color("a8987a")]))
	for i in 4:
		var y := H / 2.0 + (0.4 + i * 0.4) * v
		ci.draw_line(Vector2(-W / 2.0 + 3.0 * u * (0.4 + i * 0.2), y), Vector2(W / 2.0 + 2.4 * u, y), Color(0.5, 0.4, 0.25, 0.35), maxf(0.4, v * 0.3))


# ---------------------------------------------------------------- el mapa

## El mapa (Esteban eligió «plano y limpio»: todo visto desde arriba, sin 3D falso). Un plano de reparto
## doblado: tres paneles (uno debajo del otro) y la mitad de abajo doblada hacia arriba, por delante, con la portada
## impresa en su revés. Una sola función (`dibujar_mapa`) lo dibuja en el ícono y en el traslado.
##   · Doblado: la portada, los dobleces marcados en el canto (finos, a la derecha y abajo) y la esquina de abajo a la
##     derecha levantada como una oreja (al pasar el mouse se levanta más).
##   · Al abrir: 1) la portada se voltea hacia abajo (se angosta hacia el doblez y del otro lado aparece la mitad de
##     abajo del mapa); 2) los paneles salen deslizándose hacia la derecha, cada uno desde debajo del anterior, con la
##     sombra del de encima. Al cerrar, al revés.
const PANELES := 3
const ICONO_MAPA_ALTO := 44.0   # el alto del mapa doblado en su ícono


## El tamaño del mapa doblado en su ícono (un panel de ancho y media hoja de alto) para un mapa de proporción
## `ancho_sobre_alto` (la de la interfaz).
static func tam_icono_mapa(ancho_sobre_alto: float) -> Vector2:
	return Vector2(ICONO_MAPA_ALTO * 2.0 * ancho_sobre_alto / PANELES, ICONO_MAPA_ALTO)


## `o`: el rincón de arriba a la izquierda; `pw` el ancho de un panel y `ph` media hoja. `flap` 0..1: cuánto se volteó
## la portada; `sale` 0..1: cuánto salieron los paneles; `oreja` 0..1: cuánto se levanta la esquina (solo doblado).
static func dibujar_mapa(ci: CanvasItem, foto: Texture2D, o: Vector2, pw: float, ph: float, flap: float, sale: float, oreja: float = 0.25) -> void:
	var kf := cos(PI * clampf(flap, 0.0, 1.0))   # >0: la portada todavía encima; <0: la mitad de abajo ya colgando
	var alto := ph + ph * maxf(-kf, 0.0)          # cuánto mide ahora (media hoja, o hasta la hoja entera)
	var fs := foto.get_size() if foto else Vector2.ONE
	# 2) los paneles que salen: el 3 (más abajo) va montado sobre el 2, que sale de debajo del 1
	var s1 := smoothstep(0.0, 1.0, clampf(sale / 0.6, 0.0, 1.0))
	var s2 := smoothstep(0.0, 1.0, clampf((sale - 0.4) / 0.6, 0.0, 1.0))
	if sale > 0.0 and foto:
		var x1 := o.x + pw * s1
		var x2 := x1 + pw * s2
		for i in [2, 1]:
			var x: float = x2 if i == 2 else x1
			var r := Rect2(x, o.y, pw, ph * 2.0)
			ci.draw_rect(Rect2(r.position + Vector2(1.5, 2.0), r.size), Color(0, 0, 0, 0.18))
			ci.draw_texture_rect_region(foto, r, Rect2(Vector2(fs.x * i / PANELES, 0), Vector2(fs.x / PANELES, fs.y)))
		# la sombra que el panel de encima hace sobre el que sale, y el pliegue cuando ya está afuera
		for borde in [[o.x + pw, x1, s1], [x1 + pw, x2, s2]]:
			var bx: float = borde[0]
			var hasta_x: float = borde[1] + pw
			if hasta_x - bx > 0.5:
				var w := minf(10.0, hasta_x - bx)
				ci.draw_polygon(PackedVector2Array([Vector2(bx, o.y), Vector2(bx + w, o.y), Vector2(bx + w, o.y + ph * 2.0), Vector2(bx, o.y + ph * 2.0)]),
					PackedColorArray([Color(0, 0, 0, 0.28 * (1.0 - borde[2])), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.28 * (1.0 - borde[2]))]))
			if borde[2] > 0.98:
				ci.draw_line(Vector2(bx, o.y), Vector2(bx, o.y + ph * 2.0), Color(0.35, 0.27, 0.15, 0.25), 1.0)
	# el primer panel: la mitad de arriba siempre a la vista
	if foto:
		ci.draw_texture_rect_region(foto, Rect2(o, Vector2(pw, ph)), Rect2(Vector2.ZERO, Vector2(fs.x / PANELES, fs.y * 0.5)))
	# 1) la mitad de abajo: doblada encima (se ve la portada) o colgando (se ve el mapa)
	var bisagra := o.y + ph
	if kf > 0.01:
		if flap > 0.0:   # lo que va quedando a la vista, en penumbra mientras la portada lo tapa
			var sombra := Color(0, 0, 0, 0.35 * kf)
			ci.draw_rect(Rect2(o, Vector2(pw, ph * (1.0 - kf))), sombra)
		ci.draw_set_transform_matrix(_actual * Transform2D(Vector2(1, 0), Vector2(0, kf), Vector2(o.x, bisagra - ph * kf)))
		_portada(ci, Rect2(Vector2.ZERO, Vector2(pw, ph)), 1.0 - kf)
		ci.draw_set_transform_matrix(_actual)
		if flap <= 0.0:   # doblado: los dobleces en el canto y la oreja
			_canto_doblado(ci, Rect2(o, Vector2(pw, ph)), oreja)
	elif kf < -0.01 and foto:
		var luz := 1.0 - 0.4 * (1.0 + kf)   # más oscura mientras va de canto
		ci.draw_texture_rect_region(foto, Rect2(Vector2(o.x, bisagra), Vector2(pw, -ph * kf)), Rect2(Vector2(0, fs.y * 0.5), Vector2(fs.x / PANELES, fs.y * 0.5)), Color(luz, luz, luz))
	if absf(kf) < 0.999 and flap > 0.0:   # el doblez: una línea de luz que se va al aplanarse
		ci.draw_line(Vector2(o.x, bisagra), Vector2(o.x + pw, bisagra), Color(1, 0.97, 0.88, 0.5 * (1.0 - absf(kf)) + 0.1), 1.2)
	if flap >= 1.0:
		ci.draw_line(Vector2(o.x, bisagra), Vector2(o.x + pw + pw * (s1 + s2), bisagra), Color(0.35, 0.27, 0.15, 0.18), 1.0)


## Los dobleces en el canto del mapa doblado (a la derecha: el acordeón; abajo: el doblez de la mitad), finos, y la
## esquina de abajo a la derecha levantada (su revés claro y la sombra que hace).
static func _canto_doblado(ci: CanvasItem, r: Rect2, oreja: float) -> void:
	var g := maxf(0.6, r.size.x * 0.012)
	ci.draw_line(Vector2(r.end.x, r.position.y + 1.0), Vector2(r.end.x, r.end.y - 1.0), Color(0.3, 0.22, 0.12, 0.55), g)
	ci.draw_line(Vector2(r.end.x - g * 1.6, r.position.y + 2.0), Vector2(r.end.x - g * 1.6, r.end.y - 2.0), Color(1, 0.97, 0.88, 0.45), g)
	ci.draw_line(Vector2(r.position.x + 1.0, r.end.y), Vector2(r.end.x - 1.0, r.end.y), Color(0.3, 0.22, 0.12, 0.55), g)
	ci.draw_line(Vector2(r.position.x + 2.0, r.end.y - g * 1.6), Vector2(r.end.x - 2.0, r.end.y - g * 1.6), Color(1, 0.97, 0.88, 0.45), g)
	var t := r.size.x * (0.06 + 0.1 * clampf(oreja, 0.0, 1.0))
	var e := r.end
	ci.draw_colored_polygon(PackedVector2Array([e + Vector2(-t, 0), e + Vector2(0, -t), e + Vector2(-t * 0.2, t * 0.15)]), Color(0, 0, 0, 0.25))
	ci.draw_colored_polygon(PackedVector2Array([e + Vector2(-t, 0), e + Vector2(0, -t), e]), Color("d6c9a6"))   # lo que deja ver: la hoja de abajo
	ci.draw_colored_polygon(PackedVector2Array([e + Vector2(-t, 0), e + Vector2(0, -t), e + Vector2(-t, -t)]), Color("e6dcc2"))   # el revés
	ci.draw_line(e + Vector2(-t, 0), e + Vector2(0, -t), Color(0.35, 0.27, 0.15, 0.5), 0.8)


## (draw_set_transform_matrix reemplaza la transformación; para componer, se guarda la que está puesta)
static var _actual := Transform2D()


## La portada: papel crema, la banda azul de Correos con «PLANO DE REPARTO», una viñeta del barrio (calles, canal, la
## plaza y una chinche, dibujada como en los planos de reparto, no el mapa de verdad) y abajo el nombre del barrio.
static func _portada(ci: CanvasItem, r: Rect2, levantada: float) -> void:
	var w := r.size.x
	var h := r.size.y
	var papel := Color("ece2c8").lightened(0.08 * levantada)
	ci.draw_rect(r, papel)
	var g := Estilo.grano_papel()
	if g:
		ci.draw_texture_rect(g, r, true, Color(1, 1, 1, 0.8))
	ci.draw_rect(Rect2(0, 0, w, h * 0.24), Color("23406e"))
	ci.draw_rect(Rect2(0, h * 0.24, w, h * 0.012), Color("c9a24a"))
	var maq := Estilo.fuente(Estilo.F_MAQUINA)
	var tam := maxi(3, int(round(h * 0.075)))
	if maq:
		Dibujo.texto_centrado(ci, maq, TranslationServer.translate("PLANO"), Rect2(0, h * 0.03, w, h * 0.1), tam + 2, Color(0.95, 0.92, 0.84))
		Dibujo.texto_centrado(ci, maq, TranslationServer.translate("DE REPARTO"), Rect2(0, h * 0.12, w, h * 0.09), maxi(3, tam - 1), Color(0.85, 0.82, 0.74))
	# la viñeta
	var v := Rect2(w * 0.12, h * 0.33, w * 0.76, h * 0.4)
	ci.draw_rect(v, Color("f3ead2"))
	ci.draw_rect(v, Color(0.3, 0.25, 0.18, 0.6), false, maxf(0.5, w * 0.008))
	var calle := Color("9a7a4a")
	var gr := maxf(0.6, w * 0.022)
	ci.draw_line(v.position + Vector2(0, v.size.y * 0.35), v.position + Vector2(v.size.x, v.size.y * 0.3), calle, gr)
	ci.draw_line(v.position + Vector2(0, v.size.y * 0.72), v.position + Vector2(v.size.x, v.size.y * 0.75), calle, gr)
	ci.draw_line(v.position + Vector2(v.size.x * 0.38, 0), v.position + Vector2(v.size.x * 0.42, v.size.y), calle, gr)
	var canal := PackedVector2Array()
	for k in 7:
		canal.append(v.position + Vector2(v.size.x * (0.8 + 0.04 * sin(k * 1.4)), v.size.y * k / 6.0))
	ci.draw_polyline(canal, Color("5e8fbd"), gr * 1.4)
	ci.draw_rect(Rect2(v.position + v.size * Vector2(0.06, 0.45), v.size * Vector2(0.24, 0.2)), Color("a8c48a"))
	ci.draw_circle(v.position + v.size * Vector2(0.55, 0.5), maxf(0.8, w * 0.035), Color("c0392b"))
	# abajo, el barrio
	var mano := Estilo.fuente(Estilo.F_MANO)
	if mano:
		Dibujo.texto_centrado(ci, mano, TranslationServer.translate("Villa Las Golondrinas"), Rect2(0, h * 0.77, w, h * 0.09), maxi(3, tam), Color("2a2a2a"))
	if maq:
		Dibujo.texto_centrado(ci, maq, TranslationServer.translate("Ruta 14 · 1996"), Rect2(0, h * 0.87, w, h * 0.08), maxi(3, tam - 2), Color(0.25, 0.25, 0.25))
	ci.draw_rect(r, Color(0.4, 0.3, 0.18, 0.45), false, maxf(0.5, w * 0.008))
	# al levantarse, la portada agarra la luz
	if levantada > 0.0:
		ci.draw_rect(r, Color(1, 0.92, 0.75, 0.08 * levantada))


func _mapa() -> void:
	var pw := hasta.size.x / PANELES
	var ph := hasta.size.y / 2.0
	var flap := smoothstep(0.0, 1.0, clampf(apertura / 0.4, 0.0, 1.0))
	var sale := clampf((apertura - 0.4) / 0.6, 0.0, 1.0)
	var paquete := Vector2(pw, ph)
	var p := _pose(paquete, hasta.position + paquete / 2.0)
	var base := Transform2D(p["giro"], p["centro"]).scaled_local(p["esc"])
	draw_set_transform_matrix(base)
	_actual = base
	var o := -paquete / 2.0
	var alto := ph + ph * maxf(-cos(PI * flap), 0.0)
	_sombra(Rect2(o, Vector2(pw, alto)), p["alto"])
	dibujar_mapa(self, _foto, o, pw, ph, flap, sale)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Un sonido de papel por cada doblez que se abre o se cierra (en el mapa), y el de la tapa (en la libreta).
func _sonar_pliegues(antes: float, ahora: float) -> void:
	if true:   # Las grabaciones de mapa_abre / mapa_cierra ya traen cada doblez
		return
	for umbral in [0.03, 0.22, 0.45, 0.72]:   # la portada se levanta y cae; sale un panel, sale el otro
		if (antes < umbral and ahora >= umbral) or (antes > umbral and ahora <= umbral):
			Audio.play("papel" if umbral in [0.03, 0.45, 0.72] else "papel_tap", -7.0, 0.12)


func _poli(pts: Array, cols: Array) -> void:
	draw_polygon(PackedVector2Array(pts), PackedColorArray(cols))
