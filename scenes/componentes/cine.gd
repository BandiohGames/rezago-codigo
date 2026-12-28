extends Control
## CINE: un momento de película a pantalla completa. Franjas negras arriba y abajo, y frases que
## aparecen una a una (suben un poco mientras se aclaran). Avanza sola con el tiempo de lectura;
## un clic acelera (termina la frase o pasa a la siguiente). Al final se desvanece y avisa.
##
##   var c := Cine.new([{"texto": "Villa Las Golondrinas.", "estilo": "titulo"}, ...], "negro")
##   add_child(c);  c.terminado.connect(...)
##
## Fondos: "negro" · "velo" (negro translúcido sobre el escritorio) · "amanecer" (cielo que se
## aclara detrás de los techos del barrio). Estilos de frase: "titulo", "normal", "firma", "chico".

signal terminado

const Estilo := preload("res://scenes/componentes/estilo.gd")
const BASE := Vector2(640, 360)
const FRANJA := 34.0

var _lineas: Array
var _fondo := "negro"
var _auto := true
var _caja: Control   # donde aparece la frase (una a la vez, siempre en el mismo lugar)
var _franjas: Array[ColorRect] = []
var _cielo: Control
var _i := -1
var _tw: Tween
var _avanzar: SceneTreeTimer
var _saliendo := false


## El amanecer del final (PROPUESTA_FINAL.md F-C): el cielo se aclara detrás del barrio de verdad. Las capas
## están pintadas por `herramientas/pintar_amanecer.py` (cordillera, siluetas con materia, filo de contraluz, ventanas,
## canal, niebla y el resplandor del sol); aquí solo se mezclan según `t` y se mueve la niebla. Sin anillos ni
## polígonos planos (Esteban).
class Amanecer extends Control:
	const Y_CAPA := 160.0   # la capa del barrio empieza aquí y mide 200 de alto
	const SOL_X := 435.0
	var t := 0.0:   # 0 = noche, 1 = mañana
		set(v):
			t = v
			queue_redraw()
	var _reloj := 0.0
	var _tx: Dictionary = {}
	var lluvia := false   # el final malo: no sale el sol; cielo gris y llueve
	var nublado := false  # el agridulce: amanece, pero entre nubes

	## Cuánto se apaga el amanecer hacia el gris: 0 = cálido, 0.6 = nublado (agridulce), 1 = lluvia (malo).
	func _gris() -> float:
		return 1.0 if lluvia else (0.6 if nublado else 0.0)

	func _ready() -> void:
		for n in ["lejos", "barrio", "borde", "ventanas_a", "ventanas_b", "canal", "niebla", "sol", "humo", "nubes"]:
			_tx[n] = load("res://art/objetos/amanecer_%s.png" % n)

	func _process(d: float) -> void:
		_reloj += d
		queue_redraw()

	func _capa(n: String, col: Color, dx: float = 0.0) -> void:
		var tx: Texture2D = _tx.get(n)
		if tx:
			draw_texture_rect(tx, Rect2(dx, Y_CAPA, size.x, 200.0), false, col)

	func _draw() -> void:
		var h := size.y
		# el cielo: cuatro tonos de arriba a abajo (degradé por vértice, sin bandas)
		var g := _gris()
		var c0 := Color("0b1222").lerp(Color("7a98c2").lerp(Color("5c6470"), g), t)
		var c1 := Color("141a2e").lerp(Color("c3b3c4").lerp(Color("737a84"), g), t)
		var c2 := Color("1d1b2a").lerp(Color("eab07c").lerp(Color("858890"), g), t)
		var c3 := Color("2a2026").lerp(Color("f7d9a0").lerp(Color("979893"), g), t)
		var cortes := [0.0, 0.42, 0.66, 0.8]
		var cols := [c0, c1, c2, c3]
		for k in 3:
			var y0: float = h * cortes[k]
			var y1: float = h * cortes[k + 1]
			draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]),
				PackedColorArray([cols[k], cols[k], cols[k + 1], cols[k + 1]]))
		draw_rect(Rect2(0, h * 0.8, size.x, h * 0.2), c3)
		# las últimas estrellas, que se apagan
		if t < 0.6 and g < 0.9:   # con lluvia no hay estrellas (nublado: menos)
			var rng := RandomNumberGenerator.new()
			rng.seed = 1996
			for i in 46:
				var p := Vector2(rng.randf() * size.x, rng.randf() * h * 0.5)
				var parpadeo := 0.75 + 0.25 * sin(_reloj * rng.randf_range(0.8, 2.2) + i)
				draw_circle(p, rng.randf_range(0.35, 0.8), Color(1, 0.97, 0.9, (1.0 - t / 0.6) * 0.7 * parpadeo))
		# el sol sale detrás de la cordillera
		var sol: Texture2D = _tx.get("sol")
		if sol:
			var centro := Vector2(SOL_X, lerpf(250.0, 158.0, smoothstep(0.15, 1.0, t)))
			var tam := Vector2(200, 200) * lerpf(1.6, 1.25, t)
			draw_texture_rect(sol, Rect2(centro - tam / 2.0, tam), false, Color(1, 0.86, 0.62, smoothstep(0.05, 0.5, t) * lerpf(1.0, 0.08, g)))
		# las nubes, delante del sol (en el cálido no hay)
		var nubes: Texture2D = _tx.get("nubes")
		if nubes and g > 0.0:
			var dn := fmod(_reloj * 3.0, size.x)
			var cn := Color("3a4258").lerp(Color("c9c3bd").lerp(Color("8a8e95"), g), t)
			for dx in [dn - size.x, dn]:
				draw_texture_rect(nubes, Rect2(dx, 0, size.x, 230), false, Color(cn.r, cn.g, cn.b, lerpf(0.55, 1.0, g)))
		var bruma := Color("1a2036").lerp(Color("c99a86").lerp(Color("6e7279"), g), t)   # la cordillera, lavada por la luz
		_capa("lejos", Color(bruma.r, bruma.g, bruma.b, 1.0))
		var deriva := fmod(_reloj * 2.2, size.x)
		var niebla := Color("6f7a92").lerp(Color("f4dcc0").lerp(Color("b4b8bc"), g), t)
		_capa("niebla", Color(niebla.r, niebla.g, niebla.b, 0.35 + 0.2 * t), deriva - size.x)
		_capa("niebla", Color(niebla.r, niebla.g, niebla.b, 0.35 + 0.2 * t), deriva)
		var sil := Color("080a10").lerp(Color("2e211f").lerp(Color("23252a"), g), t)
		_capa("barrio", sil)
		_capa("humo", Color(niebla.r, niebla.g, niebla.b, 0.25 + 0.3 * t), sin(_reloj * 0.4) * 1.5)
		_capa("borde", Color(1.0, 0.78, 0.5, smoothstep(0.2, 0.8, t) * lerpf(0.9, 0.12, g)))
		var dia := 1.0 - 0.75 * smoothstep(0.7, 1.0, t)   # de día ya no se nota la luz de las ventanas
		_capa("ventanas_a", Color(1, 1, 1, 0.95 * dia))
		_capa("ventanas_b", Color(1, 1, 1, smoothstep(0.2, 0.55, t) * dia))
		# el canal: el cielo dado vuelta, más oscuro, con el reflejo de las casas y los brillos del sol
		var orilla := 292.0
		draw_polygon(PackedVector2Array([Vector2(0, orilla), Vector2(size.x, orilla), Vector2(size.x, h), Vector2(0, h)]),
			PackedColorArray([c3.darkened(0.35), c3.darkened(0.35), c1.darkened(0.5), c1.darkened(0.5)]))
		var luz_agua := lerpf(0.3, 1.0, t)   # de noche, las piedras y los brillos casi no se ven
		_capa("canal", Color(luz_agua, 0.85 * luz_agua, 0.62 * luz_agua, 0.6 + 0.4 * t), sin(_reloj * 0.7) * 0.8)
		var atras := fposmod(-deriva * 0.6 + size.x * 0.3, size.x)   # la de adelante va al revés, más lenta
		_capa("niebla", Color(niebla.r, niebla.g, niebla.b, 0.2 + 0.15 * t), atras)
		_capa("niebla", Color(niebla.r, niebla.g, niebla.b, 0.2 + 0.15 * t), atras - size.x)
		if lluvia:   # la lluvia: gotas en diagonal, cada una a su ritmo (posición fija por semilla + el reloj)
			var rng := RandomNumberGenerator.new()
			rng.seed = 7
			for k in 220:
				var vel := rng.randf_range(380.0, 520.0)
				var x := fposmod(rng.randf() * size.x - _reloj * vel * 0.18, size.x + 20.0) - 10.0
				var y := fposmod(rng.randf() * h + _reloj * vel, h)
				var largo := rng.randf_range(6.0, 11.0)
				draw_line(Vector2(x, y), Vector2(x - largo * 0.18, y + largo), Color(0.82, 0.86, 0.92, rng.randf_range(0.12, 0.3)), 0.6, true)


func _init(lineas: Array, fondo: String = "negro", auto: bool = true) -> void:
	_lineas = lineas
	_fondo = fondo
	_auto = auto
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = BASE
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 60

	var negro := ColorRect.new()
	negro.color = Color(0, 0, 0, 1.0)   # (Esteban: «negro puro, no transparente»; el "velo" solo quita las franjas)
	negro.size = BASE
	negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(negro)
	if fondo == "amanecer":
		var a := Amanecer.new()
		a.size = BASE
		a.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(a)
		_cielo = a
	# (Esteban: «se mueven raro, como con un temblor»): antes las frases se apilaban en un VBox que se
	# recentraba con cada una que entraba o salía (todo saltaba). Ahora va UNA frase a la vez, quieta, en un lugar
	# fijo: la anterior se desvanece y la nueva aparece (fundido cruzado, como los subtítulos de una película).
	# En el amanecer, la frase va en el cielo, sobre la cordillera; en el negro, al centro.
	_caja = Control.new()
	if fondo == "amanecer":   # (A-25) abajo, al centro: sobre el agua del canal, debajo de las casas y del kiosco (no los tapa)
		_caja.position = Vector2(40, 264.0)
		_caja.size = Vector2(560, BASE.y - FRANJA - 264.0 - 4.0)
	else:
		_caja.position = Vector2(70, FRANJA + 10.0)
		_caja.size = Vector2(500, BASE.y - FRANJA * 2.0 - 20.0)
	_caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_caja)
	for arriba in [true, false]:
		var f := ColorRect.new()
		f.color = Color.BLACK
		f.size = Vector2(BASE.x, FRANJA)
		f.position = Vector2(0, -FRANJA if arriba else BASE.y)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.visible = _fondo != "velo"   # (Esteban: al cerrar el turno las franjas de cine no encajaban): solo un velo
		add_child(f)
		_franjas.append(f)


func _ready() -> void:
	modulate.a = 0.0
	var amanecer := _cielo != null
	# (auditoría 17-oct, A-26) lo de antes era un corte de medio segundo. Ahora: fundido a negro lento, un respiro en negro
	# y el cielo entra DESDE el negro, despacio; las franjas de cine bajan con él y la primera frase espera a que haya cielo
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 1.6 if amanecer else 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if amanecer:
		_cielo.modulate.a = 0.0
		tw.tween_interval(0.7)
		tw.tween_property(_cielo, "modulate:a", 1.0, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_property(_franjas[0], "position:y", 0.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_property(_franjas[1], "position:y", BASE.y - FRANJA, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_interval(0.8)
	else:
		tw.parallel().tween_property(_franjas[0], "position:y", 0.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_franjas[1], "position:y", BASE.y - FRANJA, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_siguiente)
	if _cielo:   # el cielo se aclara durante todo el texto (en su propio tween: no hace esperar a las frases)
		var total := 0.0
		for l in _lineas:
			total += _tiempo(l)
		create_tween().tween_property(_cielo, "t", 1.0, maxf(total + 4.0, 6.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


static func _tiempo(l: Dictionary) -> float:
	# (Esteban: «demasiado rápidos, que se lea sin acelerarse»): las guías de subtítulos (Netflix, BBC) ponen el
	# techo en ~17 caracteres por segundo para adultos y ~13 para niños. Esto es texto literario que se lee con calma
	# y con fundidos: 12 caracteres por segundo, más 1,5 s para que la frase aparezca y se asiente. Un clic adelanta.
	if l.has("dura"):   # una frase corta que no necesita el mínimo (el «05:30» del cierre)
		return float(l["dura"])
	return clampf(1.5 + str(l["texto"]).length() / 12.0, 3.5, 12.0) + float(l.get("pausa", 0.0))


func _siguiente() -> void:
	if _saliendo:
		return
	_i += 1
	if _i >= _lineas.size():
		_salir()
		return
	var l: Dictionary = _lineas[_i]
	var lab := Label.new()
	lab.text = tr(str(l["texto"]))
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.size = _caja.size
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if _fondo == "amanecer" else VERTICAL_ALIGNMENT_CENTER   # abajo: si son tres líneas, crece hacia arriba
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match str(l.get("estilo", "normal")):
		"titulo":
			Estilo.poner_fuente(lab, Estilo.F_MAQUINA, 16)
			lab.add_theme_color_override("font_color", Color("f1e3c0"))
		"firma":
			Estilo.poner_fuente(lab, Estilo.F_ELISEO, 17)
			lab.add_theme_color_override("font_color", Color("f0cf8e"))
		"chico":
			Estilo.poner_fuente(lab, Estilo.F_MAQUINA, 8)
			lab.add_theme_color_override("font_color", Color(0.88, 0.8, 0.62, 0.85))
		_:
			Estilo.poner_fuente(lab, Estilo.F_ELISEO, 12 if _fondo == "amanecer" else 14)
			lab.add_theme_color_override("font_color", Color("e6dbbe"))
	# sombra oscura y difusa: se lee igual sobre el negro que sobre el cielo que se aclara
	lab.add_theme_color_override("font_shadow_color", Color(0.05, 0.03, 0.02, 0.55))
	lab.add_theme_constant_override("shadow_offset_x", 0)
	lab.add_theme_constant_override("shadow_offset_y", 1)
	lab.add_theme_constant_override("shadow_outline_size", 2)
	lab.modulate.a = 0.0
	_caja.add_child(lab)
	# la de antes se va (sin moverse) y, cuando ya casi no está, aparece la nueva en el mismo lugar
	var espera := 0.0
	for h in _caja.get_children():
		if h == lab or h.has_meta("yendo"):
			continue
		h.set_meta("yendo", true)
		var tw_h := create_tween()
		tw_h.tween_property(h, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw_h.tween_callback(h.queue_free)
		espera = 0.4
	_tw = create_tween()
	_tw.tween_interval(espera)
	_tw.tween_property(lab, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if str(l.get("estilo", "")) == "titulo":
		Audio.play("tecla", -16.0, 0.2)
	if _auto:
		_avanzar = get_tree().create_timer(_tiempo(l))
		var este := _i
		_avanzar.timeout.connect(func():
			if este == _i:
				_siguiente())


func _gui_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	if _tw and _tw.is_running():
		_tw.custom_step(10.0)   # termina de aparecer la frase
	else:
		_siguiente()


func _salir() -> void:
	if _saliendo:
		return
	_saliendo = true
	var lento := _cielo != null   # (A-26) el amanecer se va despacio, a negro
	var tw := create_tween().set_parallel(true)
	tw.tween_interval(1.2 if lento else 0.6)
	tw.chain().tween_property(self, "modulate:a", 0.0, 1.8 if lento else 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(_franjas[0], "position:y", -FRANJA, 1.8 if lento else 0.9)
	tw.parallel().tween_property(_franjas[1], "position:y", BASE.y, 1.8 if lento else 0.9)
	tw.chain().tween_callback(func():
		terminado.emit()
		queue_free())


## Saltarse todo (Esc).
func saltar() -> void:
	_salir()
