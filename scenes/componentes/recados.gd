extends Control
## LOS RECADOS DE TITO (PROPUESTA_TITO.md): Tito no aparece en un cuadro; aparece su MANGA. El brazo del
## uniforme entra por el borde de arriba de la mesa, deja uno o más recados escritos a mano (lápiz pasta azul, su
## letra: la misma de la planilla del final) y se va. Un clic en el recado de arriba lo lleva al PINCHE (el clavo
## de la repisa), donde se juntan los de la noche para releerlos; con el último, avisa `cerrado`.
##
## Hace de «panel» para el escritorio (tiene `cerrado` y `salir()`): mientras hay recados sobre la mesa, la mesa
## espera (el saco no llega, los útiles no se toman), igual que con cualquier ventana.
##
##   var r := Recados.new(["Buenas noches, joven.", "…"]);  r.pinche = Vector2(192, 338);  add_child(r)
##   (`traer = false`: aparecen desde el pinche, para releer; `carnet_en = 0`: tras el primero viene el carnet, una tarjeta
##   más del taco, que con el clic no va al pinche sino a la lata de recuerdos)

signal cerrado
signal sobre_menu(si: bool)       # el ratón entra o sale del botón «Menú» (que los recados tapan)
signal pide_menu                # clic en el botón «Menú» de la esquina (los recados tapan toda la mesa)
signal clavado(texto: String)   # un recado llegó al pinche
signal carnet_visto(id: String) # un objeto (el carnet, la flor de la Rosa) se dejó: va a la lata de recuerdos
signal lata_abrir               # el carnet llega a la lata: que levante la tapa
signal lata_cerrar              # ya cayó adentro: que se cierre

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")

const F_TITO := "res://art/fonts/kalam.ttf"   # la letra de Tito (Kalam, Indian Type Foundry, OFL)
const C_PASTA := Color("1e3a8c")              # lápiz pasta azul
const CENTRO := Vector2(350, 162)             # el centro del secante
const ESCALA_MANGA := 1.6                     # la manga pintada (64×260) a tamaño de mesa
const BufandaTito := preload("res://scenes/componentes/bufanda_tito.gd")
const ALTO_MANGA := 260.0                     # lo que mide de alto la manga pintada (px de diseño); el ancho sale de su imagen
const DEDOS := Vector2(0.503, 0.99)           # dónde quedan las yemas, como fracción de la imagen (ancho, alto)

var pinche := Vector2(192, 338)
var traer := true
var espera := 0.0      # antes de que baje la manga (el citófono suena primero)
## (19-oct) La manga no baja hasta que esto dé true: entre noches, la fecha en negro y el fundido duran más que
## `espera`, y la manga bajaba y se iba con la pantalla todavía negra (no se veía nunca)
var esperar_a: Callable
var carnet_en := -1    # el carnet va como una tarjeta MÁS, justo después del recado con este número
var objetos: Array = []   # (19-oct) otros objetos para la lata, igual que el carnet: [[tras el recado n.º, id del recuerdo]]
var lata := Vector2(594, 205)   # a dónde se lleva el carnet al dejarlo: la lata de recuerdos (no el pinche)

var _textos: Array = []
var _notas: Array = []
var _manga: Control = null
var _ocupado := true
var _fin := false
var _tw: Tween
var _orden: Array = []      # historial: los recados en el orden en que llegaron (0 = el primero de la noche)
var _actual := 0            # historial: el que está arriba del taco (al abrir, el último que dejó Tito)


func _init(textos: Array) -> void:
	_textos = textos


func _ready() -> void:
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# lo que Tito deja, en el orden en que se lee: sus recados y, si toca, el carnet (una tarjeta más, tras el recado `carnet_en`)
	var piezas: Array = []
	for k in _textos.size():
		piezas.append({"texto": str(_textos[k]), "carnet": false})
		if k == carnet_en:
			piezas.append({"texto": "", "carnet": true, "recuerdo": "carnet_tito"})
		for o in objetos:
			if int(o[0]) == k:
				piezas.append({"texto": "", "carnet": true, "recuerdo": str(o[1])})
	# de abajo hacia arriba: el primero que se lee queda encima
	for i in range(piezas.size() - 1, -1, -1):
		var n := Recado.new()
		n.texto = str(piezas[i]["texto"])
		n.semilla = i * 7 + 3
		n.carnet = bool(piezas[i]["carnet"])
		n.recuerdo = str(piezas[i].get("recuerdo", ""))
		n.preparar()
		var giro: float = [-0.035, 0.03, -0.015, 0.045][i % 4]
		n.rotation = giro
		n.pivot_offset = n.size / 2.0
		n.position = CENTRO - n.size / 2.0 + Vector2((i % 3 - 1) * 7.0, i * 5.0)
		n.set_meta("lugar", n.position)
		n.set_meta("escala", 1.0)
		n.set_meta("i", i)
		n.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				if traer:
					_dejar()
				else:
					_t_clic_nota = Time.get_ticks_msec()
					_clic_historial(n)
				accept_event()
			elif not traer and _rueda(ev):
				accept_event())
		if not traer:   # historial: el que se puede tocar se levanta un poco al pasar el mouse
			n.mouse_entered.connect(func(): _alzar(n, true))
			n.mouse_exited.connect(func(): _alzar(n, false))
		add_child(n)
		_notas.append(n)   # el último de la lista es el de arriba
	if _notas.is_empty():
		_terminar.call_deferred()
		return
	if traer:
		_bajar_con_manga()
	else:
		_orden = _notas.duplicate()
		_orden.sort_custom(func(a, b): return int(a.get_meta("i")) < int(b.get_meta("i")))
		_actual = _orden.size() - 1
		_hojear_destinos()
		_ordenar_capas()   # (A-13) el último arriba DESDE el primer cuadro: antes se veía el primero y luego se reordenaban
		_desde_pinche()
		create_tween().tween_property(self, "_penumbra", 1.0, 0.4)


## La manga baja con el atado de recados, lo deja sobre el secante y se va.
func _bajar_con_manga() -> void:
	var arriba: Control = _notas.back()
	var dedos_en: Vector2 = arriba.get_meta("lugar") + Vector2(arriba.size.x * 0.5, 4)
	_manga = Manga.new()
	add_child(_manga)
	_manga.poner_dedos(dedos_en + Vector2(0, -360))
	for n in _notas:
		n.position = n.get_meta("lugar") + Vector2(0, -360)
	move_child(_manga, get_child_count() - 1)
	var m: WeakRef = weakref(_manga)   # (si el panel se cierra a medio camino, la manga ya no está)
	while esperar_a.is_valid() and not esperar_a.call():
		await get_tree().process_frame
		if not is_inside_tree():
			return
	var mover := func(p: Vector2) -> void:
		if m.get_ref():
			m.get_ref().poner_dedos(p)
	var tw := create_tween()
	_tw = tw
	tw.tween_interval(espera)
	tw.tween_callback(Audio.play.bind("papel", -8.0, 0.1))
	tw.set_parallel()
	tw.tween_method(func(y: float): mover.call(Vector2(dedos_en.x, y)), dedos_en.y - 360, dedos_en.y, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for n in _notas:
		tw.tween_property(n, "position", n.get_meta("lugar"), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(Audio.play.bind("papel_tap", -6.0))
	tw.tween_interval(0.15)
	tw.tween_method(func(y: float): mover.call(Vector2(dedos_en.x - (y - dedos_en.y) * 0.05, y)), dedos_en.y, dedos_en.y - 380, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		if m.get_ref():
			m.get_ref().queue_free()
		_manga = null
		_ocupado = false)


## Para releer: los recados salen del pinche y se despliegan sobre la mesa.
func _desde_pinche() -> void:
	var tw := create_tween().set_parallel()
	for k in _notas.size():
		var n: Control = _notas[k]
		n.position = pinche - n.size / 2.0
		n.scale = Vector2.ONE * 0.15
		tw.tween_property(n, "position", n.get_meta("lugar"), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(k * 0.05)
		tw.tween_property(n, "scale", Vector2.ONE * float(n.get_meta("escala")), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(k * 0.05)
		tw.tween_property(n, "rotation", float(n.get_meta("giro", n.rotation)), 0.45).set_delay(k * 0.05)
	tw.chain().tween_callback(func():
		_ocupado = false
		_ordenar_capas())
	Audio.play("papel", -6.0)


## Un clic: el de arriba se va al pinche (se ensarta en el clavo), y queda el siguiente.
func _dejar() -> void:
	if _ocupado or _notas.is_empty():
		return
	var n: Control = _notas.pop_back()
	_al_pinche(n, 0.42)
	if _notas.is_empty():
		_ocupado = true
		get_tree().create_timer(1.65 if n.carnet else 0.45).timeout.connect(_terminar)   # (el carnet tarda más: la lata se abre y se cierra)


## (18-oct) El carnet se guarda en la lata: llega por encima de su boca mientras la tapa se levanta, cae adentro
## (se achica y se pierde en la sombra) y la tapa se cierra con su golpecito de lata. Recién ahí es un recuerdo.
func _a_la_lata(n: Control) -> void:
	var id: String = n.recuerdo   # (la tarjeta se libera antes del final)
	Audio.play("papel_tap", -4.0)
	lata_abrir.emit()
	var boca := lata + Vector2(0, -22)
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.set_parallel()
	tw.tween_property(n, "position", boca - n.size / 2.0, 0.65)
	tw.tween_property(n, "scale", Vector2.ONE * 0.3, 0.65)
	tw.tween_property(n, "rotation", 0.0, 0.65)
	tw.chain().tween_interval(0.12)   # un instante sobre la boca abierta
	tw.set_parallel(false)
	tw.tween_property(n, "position", lata + Vector2(0, 8) - n.size / 2.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(n, "scale", Vector2.ONE * 0.2, 0.28)
	tw.parallel().tween_property(n, "modulate:a", 0.0, 0.2).set_delay(0.12)   # se pierde adentro, en la sombra
	tw.tween_callback(func():
		Audio.play("papel_tap", -12.0, 0.1)
		lata_cerrar.emit()
		n.queue_free())
	tw.tween_interval(0.45)   # lo que tarda la tapa en cerrarse
	tw.tween_callback(func(): carnet_visto.emit(id))


func _al_pinche(n: Control, dur: float) -> void:
	if n.carnet:
		_a_la_lata(n)
		return
	Audio.play("papel_tap", -4.0)
	var destino := lata if n.carnet else pinche   # el carnet se guarda en la lata de recuerdos; los recados, en el pinche
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(n, "position", destino - n.size / 2.0, dur * (1.5 if n.carnet else 1.0))
	tw.tween_property(n, "scale", Vector2.ONE * (0.25 if n.carnet else 0.12), dur * (1.5 if n.carnet else 1.0))
	tw.tween_property(n, "rotation", n.rotation + (0.2 if n.carnet else 0.5), dur * (1.5 if n.carnet else 1.0))
	tw.chain().tween_callback(func():
		if n.carnet:
			Audio.play("metal_tap", -10.0, 0.1)   # cae a la lata
			carnet_visto.emit(n.recuerdo)
		else:
			clavado.emit(n.texto)
		n.queue_free())


## HISTORIAL (Esteban: «que el último que nos dejó sea el primero a la vista, pasar uno a la vez de
## manera cómoda»): se hojea como un taco de papeles. Al abrir, el ÚLTIMO recado de la noche queda arriba, grande, al
## centro; debajo se asoman los bordes de los anteriores (se ve cuántos quedan). Un clic en él (o la rueda, o las
## flechas) lo pasa a la pila de la izquierda y deja a la vista el anterior; un clic en esa pila (o la rueda al revés)
## lo trae de vuelta. Un clic en la mesa, clic derecho o Esc: todos de vuelta al pinche.
const TACO := Vector2(378, 158)      # el centro del recado de arriba del taco
const PILA_VISTOS := Vector2(232, 196)
const ESCALA_VISTOS := 0.5


## Mientras se hojea, el resto del escritorio queda en penumbra (como cuando uno se acerca a leer).
var _penumbra := 0.0:
	set(v):
		_penumbra = v
		queue_redraw()


func _draw() -> void:
	if _penumbra > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.015, 0.01, 0.32 * _penumbra))


func _hojear_destinos() -> void:
	for idx in _orden.size():
		var n: Control = _orden[idx]
		if idx <= _actual:   # en el taco: el de arriba entero; los de abajo, corridos (se asoman sus bordes)
			var d := mini(_actual - idx, 6)
			n.set_meta("lugar", TACO + Vector2(d * 3.5, d * 3.2) - n.size / 2.0)
			n.set_meta("escala", 1.0)
			n.set_meta("giro", [-0.012, 0.02, -0.03, 0.015][idx % 4] if d > 0 else 0.0)
		else:                # ya hojeados: chicos, a la izquierda, el último que pasó arriba
			var d := mini(idx - _actual - 1, 5)
			n.set_meta("lugar", PILA_VISTOS + Vector2(-d * 2.0, d * 2.4) - n.size / 2.0)
			n.set_meta("escala", ESCALA_VISTOS)
			n.set_meta("giro", [-0.08, -0.03, -0.11, -0.05][idx % 4])


## El orden de dibujo: abajo la pila de los vistos (el más nuevo al fondo), arriba el taco (el más viejo al fondo).
func _ordenar_capas() -> void:
	if _fin or _orden.any(func(x): return not is_instance_valid(x)) or _notas.is_empty():
		return   # ya se cerró (los recados van o están en el pinche)
	var capas: Array = []
	for idx in range(_orden.size() - 1, _actual, -1):
		capas.append(_orden[idx])
	for idx in range(0, _actual + 1):
		capas.append(_orden[idx])
	for n in capas:
		move_child(n, get_child_count() - 1)
	for idx in _orden.size():   # solo se tocan el de arriba del taco y el de arriba de la pila
		var n: Control = _orden[idx]
		var tocable := idx == _actual or idx == _actual + 1
		n.mouse_filter = Control.MOUSE_FILTER_STOP if tocable else Control.MOUSE_FILTER_IGNORE
		n.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if tocable else Control.CURSOR_ARROW


func _colocar(dur: float = 0.32) -> void:
	if _fin:
		return
	_hojear_destinos()
	for n in _orden:   # lo que estaba haciendo el cursor (levantarse) se termina: ahora manda el movimiento
		_cortar_alzado(n)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for n in _orden:
		tw.tween_property(n, "position", n.get_meta("lugar"), dur)
		tw.tween_property(n, "scale", Vector2.ONE * float(n.get_meta("escala")), dur)
		tw.tween_property(n, "rotation", float(n.get_meta("giro")), dur)


## +1: el de arriba pasa a la pila de los vistos (se ve el anterior). −1: vuelve el último que se pasó.
func _pasar(dir: int) -> void:
	if _ocupado:
		return
	var nuevo := _actual - dir
	if nuevo < 0 or nuevo > _orden.size() - 1:
		_empujon(_orden[_actual])   # no hay más: el papel apenas se mueve
		return
	var moviendo: Control = _orden[_actual if dir > 0 else nuevo]
	_actual = nuevo
	move_child(moviendo, get_child_count() - 1)   # el que viaja, por encima mientras viaja
	_colocar()
	Audio.play("papel_tap", -6.0, 0.12)
	get_tree().create_timer(0.33).timeout.connect(_ordenar_capas)


## (A-13) Seguir girando la rueda en el último recado lo sacudía cada vez desde donde iba y se desviaba sin parar: ahora
## cada empujón parte y termina en su giro de reposo, y no se apilan.
var _tw_empujon: Tween

func _empujon(n: Control) -> void:
	if _tw_empujon and _tw_empujon.is_valid():
		return   # todavía se está acomodando del anterior
	var r := float(n.get_meta("giro", 0.0))
	n.rotation = r
	_tw_empujon = create_tween()
	_tw_empujon.tween_property(n, "rotation", r + 0.02, 0.07).set_trans(Tween.TRANS_SINE)
	_tw_empujon.tween_property(n, "rotation", r - 0.01, 0.09).set_trans(Tween.TRANS_SINE)
	_tw_empujon.tween_property(n, "rotation", r, 0.09).set_trans(Tween.TRANS_SINE)


func _clic_historial(n: Control) -> void:
	var idx := _orden.find(n)
	if idx == _actual:
		_pasar(1)
	elif idx == _actual + 1:
		_pasar(-1)


func _rueda(ev: InputEvent) -> bool:
	if not (ev is InputEventMouseButton and ev.pressed):
		return false
	if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_pasar(1)
		return true
	if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
		_pasar(-1)
		return true
	return false


## (A-14) Al pasar el mouse el papel se levanta apenas: crece un poco, se endereza un poco y sube un pelo, con una
## sola animación por recado (la siguiente reemplaza a la anterior) y la misma suavidad que el resto de la mesa.
func _alzar(n: Control, si: bool) -> void:
	if _ocupado or n.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		return
	_cortar_alzado(n)
	var base: Vector2 = n.get_meta("lugar")
	var esc: float = float(n.get_meta("escala"))
	var giro: float = float(n.get_meta("giro", 0.0))
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector2.ONE * esc * (1.04 if si else 1.0), 0.2)
	tw.tween_property(n, "position", base + (Vector2(0, -3) if si else Vector2.ZERO), 0.2)
	tw.tween_property(n, "rotation", giro * (0.4 if si else 1.0), 0.2)
	n.set_meta("tw_alzado", tw)


func _cortar_alzado(n: Control) -> void:
	var t = n.get_meta("tw_alzado", null)
	if t is Tween and t.is_valid():
		t.kill()


var _t_clic_nota := -10000   # (26-oct, Esteban: «con doble clic las notas se cierran») el 2.º clic, ya sobre el fondo, no las cierra

const RECT_MENU := Rect2(596, 2, 42, 18)
var _sobre_menu := false

func _poner_sobre_menu(si: bool) -> void:
	if si == _sobre_menu:
		return
	_sobre_menu = si
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if si else Control.CURSOR_ARROW
	sobre_menu.emit(si)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT or what == NOTIFICATION_EXIT_TREE:
		_poner_sobre_menu(false)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		_poner_sobre_menu(RECT_MENU.has_point(ev.position))
		return
	if not ev is InputEventMouseButton or not ev.pressed:
		return
	if ev.button_index == MOUSE_BUTTON_LEFT and RECT_MENU.has_point(ev.position):   # (también al traerlos: son obligatorios, pero el menú no)
		accept_event()
		pide_menu.emit()
		return
	if traer:
		return
	if ev.button_index == MOUSE_BUTTON_LEFT and Time.get_ticks_msec() - _t_clic_nota < 450:
		accept_event()
		return
	if _rueda(ev):
		accept_event()
		return
	if ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:   # en la mesa: todos al pinche
		accept_event()
		salir()


func _unhandled_key_input(ev: InputEvent) -> void:
	if traer or not ev.is_pressed():
		return
	if ev.is_action_pressed("ui_right") or ev.is_action_pressed("ui_down") or ev.is_action_pressed("ui_accept"):
		_pasar(1)
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("ui_left") or ev.is_action_pressed("ui_up"):
		_pasar(-1)
		get_viewport().set_input_as_handled()


## Esc o cerrar desde afuera: todos al pinche, rápido.
func salir() -> void:
	if _fin:
		return
	if _tw and _tw.is_valid():
		_tw.kill()
	if _manga:
		_manga.queue_free()
		_manga = null
	if _penumbra > 0.0:
		create_tween().tween_property(self, "_penumbra", 0.0, 0.25)
	var orden := _notas.duplicate()
	orden.sort_custom(func(a, b): return int(a.get_meta("i")) < int(b.get_meta("i")))
	_notas.clear()
	for n in orden:
		n.modulate = Color.WHITE
		_al_pinche(n, 0.28)
	_ocupado = true
	get_tree().create_timer(0.3).timeout.connect(_terminar)


func _terminar() -> void:
	if _fin:
		return
	_fin = true
	cerrado.emit()
	queue_free()


# ======================================================================= piezas

## Un recado: una hoja de talonario arrancada, con las líneas celestes y la letra de Tito en lápiz pasta azul.
class Recado extends Control:
	const ANCHO := 196.0
	const TAM := 13
	var texto := ""
	var semilla := 0
	var carnet := false   # (18-oct) esta tarjeta es un objeto para la lata (el carnet de Tito…), no un recado: solo el dibujo
	var recuerdo := "carnet_tito"   # cuál: su dibujo es el mismo de la lata
	var _lineas: Array = []
	var _arriba := 12.0
	## El carnet es el MISMO dibujo del recuerdo de la lata (`art/recuerdos/carnet_tito.png`). Con `preload`: una textura
	## que se carga por primera vez dentro de un `_draw` sale en blanco.
	const TEX_CARNET := preload("res://art/recuerdos/carnet_tito.png")
	const TAM_CARNET := Vector2(176, 117)   # del ancho de los recados, en la proporción del dibujo (3:2)
	const TEX_OBJETO := {"carnet_tito": TEX_CARNET, "geranio": preload("res://art/recuerdos/geranio.png")}

	func _tex() -> Texture2D:
		return TEX_OBJETO.get(recuerdo, TEX_CARNET)

	func preparar() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if carnet:
			var t := _tex()
			size = Vector2(TAM_CARNET.x, TAM_CARNET.x * t.get_size().y / t.get_size().x)   # del ancho del carnet, en su proporción
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			return
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # el grano del papel en mosaico (si no, raya)
		var f := Estilo.fuente(F_TITO)
		_lineas = _partir(f, texto, TAM, ANCHO - 38.0) if f else [[[texto.replace("*", ""), false]]]
		_arriba = 12.0
		var alto := _arriba + 14.0 + _lineas.size() * 17.0 + 14.0
		size = Vector2(ANCHO, maxf(alto, 70.0))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if carnet:
			draw_texture_rect(_tex(), Rect2(r.position + Vector2(2.4, 3.2), r.size), false, Color(0, 0, 0, 0.3))   # su sombra en la mesa
			if recuerdo == "carnet_tito":   # (26-oct) su canto: el mismo dibujo más oscuro, corrido hacia todos lados (y más hondo abajo)
				draw_texture_rect(_tex(), Rect2(r.position + Vector2(0, 2.0), r.size), false, Color(0.6, 0.55, 0.45))
				for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(-0.7, 0.7), Vector2(0.7, 0.7)]:
					draw_texture_rect(_tex(), Rect2(r.position + d * 0.8, r.size), false, Color(0.84, 0.78, 0.64))
			draw_texture_rect(_tex(), r, false)
			return
		Dibujo.papel(self, r, Color("f3ecd4"), semilla, "arrancada", 0.3)
		for k in range(1, int((size.y - _arriba - 4) / 17.0) + 1):   # las líneas del talonario
			var y := _arriba + k * 17.0
			draw_line(Vector2(6, y), Vector2(size.x - 6, y), Color(0.45, 0.6, 0.8, 0.22), 0.6)
		draw_line(Vector2(22, 4), Vector2(22, size.y - 3), Color(0.8, 0.35, 0.35, 0.22), 0.6)   # el margen
		var f := Estilo.fuente(F_TITO)
		if f == null:
			return
		# (playtest 15-oct M-4: «lo importante, subrayado»): lo que en los datos va entre *asteriscos*, Tito lo subraya
		# con el mismo lápiz pasta: DOBLE, dos trazos finos en paralelo, y cada uno CONTINUO de punta a punta del tramo
		# subrayado del renglón (sin cortes entre palabras)
		var esp := f.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, TAM).x
		for k in _lineas.size():
			var y := _arriba + (k + 1) * 17.0 - 3.0
			var x := 28.0
			var tramo := Vector2(-1, -1)   # (desde, hasta) del tramo subrayado que se va juntando
			for par in _lineas[k]:
				var w: String = par[0]
				var ancho_w := f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM).x
				draw_string(f, Vector2(x, y), w, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM, C_PASTA)
				if par[1]:
					tramo = Vector2(x if tramo.x < 0.0 else tramo.x, x + ancho_w)
				elif tramo.x >= 0.0:
					_subrayar(tramo, y, k)
					tramo = Vector2(-1, -1)
				x += ancho_w + esp
			if tramo.x >= 0.0:
				_subrayar(tramo, y, k)

	## Dos trazos finos y paralelos bajo el tramo (x desde, x hasta) del renglón k, cada uno de una sola pasada.
	func _subrayar(tramo: Vector2, y: float, k: int) -> void:
		var n := maxi(int((tramo.y - tramo.x) / 6.0), 2)
		for capa in 2:
			var trazo := PackedVector2Array()
			for i in n + 1:
				var u := float(i) / n
				var px := lerpf(tramo.x - 1.0, tramo.y + 1.5, u)
				trazo.append(Vector2(px, y + 2.3 + capa * 1.9 + sin(u * 3.2 + k * 1.3 + capa * 0.6) * 0.35))
			draw_polyline(trazo, Color(C_PASTA, 0.85), 0.55, true)

	## Las palabras de `t` en líneas de `ancho`: [[[palabra, subrayada], ...], ...]. Lo que va entre *asteriscos* se
	## subraya (los asteriscos no se escriben).
	static func _partir(f: Font, t: String, tam: int, ancho: float) -> Array:
		var out: Array = []
		var linea: Array = []
		var largo := 0.0
		var esp := f.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		var dentro := false
		for crudo in t.split(" "):
			var w := crudo
			var empieza := w.begins_with("*")
			if empieza:
				dentro = true
			var sub := dentro
			if w.ends_with("*") or w.ends_with("*.") or w.ends_with("*,"):
				dentro = false
			w = w.replace("*", "")
			var aw := f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
			if not linea.is_empty() and largo + esp + aw > ancho:
				out.append(linea)
				linea = []
				largo = 0.0
			largo += (esp if not linea.is_empty() else 0.0) + aw
			linea.append([w, sub])
		if not linea.is_empty():
			out.append(linea)
		return out


## La manga de Tito (`herramientas/pintar_manga.py`), con su sombra en la mesa. `poner_dedos` la ubica por la yema
## de los dedos (lo que sujeta el papel).
class Manga extends Control:
	var _tex: Texture2D
	## (D3) un recado doblado entre los dedos: el que trae para el pinche (los dedos lo tapan un poco)
	var papelito := false:
		set(v):
			papelito = v
			queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		# (19-oct) si le regalaste la bufanda (D-9), la lleva puesta: la punta le cae sobre el brazo (desde la noche
		# siguiente a comprarla, cuando ya se la dejaron en la silla)
		var bufanda = Juego.compras.get("bufanda")
		var con_bufanda: bool = bufanda != null and (not (bufanda is int) or int(bufanda) < Juego.noche)
		_tex = Estilo.objeto("manga_tito")
		var proporcion: float = _tex.get_width() / float(_tex.get_height()) if _tex else 0.25
		size = Vector2(ALTO_MANGA * proporcion, ALTO_MANGA) * ESCALA_MANGA
		if con_bufanda:   # (21-oct) la bufanda es suya, no va pintada en la manga: cuelga del hombro y se mueve con el brazo
			var b := BufandaTito.new()
			b.size = size   # (un Control sin tamaño no se dibuja)
			add_child(b)
			b.armar(size.y / BufandaTito.ALTO_IMAGEN)

	func _dedos() -> Vector2:
		return DEDOS * size

	func poner_dedos(p: Vector2) -> void:
		position = p - _dedos()
		queue_redraw()

	func _draw() -> void:
		if _tex == null:
			return
		var r := Rect2(Vector2.ZERO, size)
		draw_texture_rect(_tex, Rect2(r.position + Vector2(9, 14), r.size), false, Color(0, 0, 0, 0.28))   # la sombra
		if papelito:   # como los del pinche: papel claro con tres renglones de lápiz pasta
			draw_set_transform(_dedos() + Vector2(0, 7), -0.18, Vector2.ONE)
			var p := Rect2(-14, -10, 28, 20)
			draw_rect(Rect2(p.position + Vector2(1.5, 2.5), p.size), Color(0, 0, 0, 0.25))
			draw_rect(p, Color("f3ecd4"))
			for k in 3:
				draw_line(p.position + Vector2(4, 9 + k * 4), p.position + Vector2([22, 18, 20][k], 9 + k * 4), Color(0.12, 0.23, 0.55, 0.45), 0.7)
			draw_set_transform(Vector2.ZERO)
		draw_texture_rect(_tex, r, false)


## El PINCHE de la repisa: un clavo sobre una base de madera, con los recados de la noche ensartados. Un clic los
## despliega para releerlos.
class Pinche extends Button:
	var cuantos := 0:
		set(v):
			cuantos = v
			disabled = v == 0
			queue_redraw()
	## (D3) los de arriba que Tito dejó durante la noche y todavía no se leen: brillan un poco
	var nuevos := 0:
		set(v):
			nuevos = v
			set_process(v > 0)
			tooltip_text = tr("Tito dejó un recado nuevo") if v > 0 else tr("Los recados de Tito de esta noche")
			queue_redraw()
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _ready() -> void:
		set_process(nuevos > 0)
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = tr("Los recados de Tito de esta noche")
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		for k in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(k, StyleBoxEmpty.new())
		disabled = cuantos == 0
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		pivot_offset = size / 2.0

	# (Esteban: «se supone que los papeles se clavan, pero se ven por detrás del clavo»): el clavo
	# ATRAVIESA los recados. Se dibuja por tramos: la base y el clavo hasta el primer papel; cada papel con su
	# agujero (el roto alrededor, la sombra del clavo); y arriba del último, la punta que asoma. Al pasar el mouse
	# los papeles se levantan un poco, como si alguien los hojeara.
	func _draw() -> void:
		var c := Vector2(size.x / 2.0, size.y - 5.0)
		var hover := is_hovered() and not disabled
		var n := mini(cuantos, 7)
		var alto := 29.0
		# la base: un disco de madera torneado, visto un poco desde arriba (canto y cara)
		draw_set_transform(c + Vector2(2, 3), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 12.5, Color(0, 0, 0, 0.32))
		draw_set_transform(c + Vector2(0, 1.6), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 12.0, Color("3e2716"))
		draw_set_transform(c, 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 12.0, Color("6b4528"))
		draw_circle(Vector2(-2.0, -2.2), 8.5, Color("7d5532"))
		draw_arc(Vector2.ZERO, 11.4, PI * 1.05, PI * 1.75, 16, Color(1, 0.85, 0.6, 0.25), 1.0)
		draw_set_transform(Vector2.ZERO)
		# el clavo, desde la base hasta donde empieza el primer papel
		var y_primero := c.y - 5.0
		_clavo(c, Vector2(c.x, y_primero))
		# los recados ensartados, de abajo hacia arriba
		var y := y_primero
		for k in n:
			var lev := (1.6 + k * 0.6) if hover else 0.0
			y = c.y - 5.0 - k * 2.3 - lev
			var g: float = [-0.28, 0.2, -0.06, 0.32, -0.18, 0.12, -0.3][k]
			var desv := Vector2([2.0, -3.0, 1.0, -1.5, 3.0, -2.0, 0.5][k], 0)
			draw_set_transform(Vector2(c.x, y) + desv, g, Vector2(1.0, 0.5))
			var r := Rect2(Vector2(-12, -9) - desv, Vector2(24, 17))
			draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(0, 0, 0, 0.16))
			draw_rect(r, Color("f3ecd4").darkened(0.035 * (n - 1 - k)))
			if k >= n - nuevos:   # el nuevo: un borde de luz tibia que respira, sin aros
				var a := 0.35 + 0.3 * sin(_t * 3.0)
				draw_rect(r, Color(1.0, 0.97, 0.85, 0.25 * a))
				draw_rect(r.grow(0.6), Color(1.0, 0.82, 0.45, a), false, 1.2)
			draw_line(r.position + Vector2(3, 5), r.position + Vector2(19, 5), Color(0.12, 0.23, 0.55, 0.45), 0.7)
			draw_line(r.position + Vector2(3, 9), r.position + Vector2(15, 9), Color(0.12, 0.23, 0.55, 0.45), 0.7)
			draw_line(r.position + Vector2(3, 13), r.position + Vector2(17, 13), Color(0.12, 0.23, 0.55, 0.35), 0.7)
			# el agujero: el papel roto y hundido alrededor del clavo, con el clavo pasando por el medio
			var h := -desv
			for a in 5:
				var ang := a * TAU / 5.0 + k
				draw_line(h, h + Vector2(cos(ang), sin(ang)) * 3.2, Color(0.55, 0.48, 0.36, 0.7), 0.6)
			draw_circle(h, 2.0, Color(0.72, 0.65, 0.5))
			draw_circle(h, 1.1, Color("8d949b"))
			draw_set_transform(Vector2.ZERO)
		# la punta que asoma por encima del último papel (o el clavo entero si no hay ninguno)
		var desde := Vector2(c.x, y - (0.0 if n > 0 else 0.0))
		_clavo(desde, Vector2(c.x, c.y - alto), true)

	func _clavo(a: Vector2, b: Vector2, punta: bool = false) -> void:
		if a.y <= b.y:
			return
		draw_line(a + Vector2(1.1, 0.6), b + Vector2(1.1, 0.6), Color(0, 0, 0, 0.3), 2.0)   # su sombra
		draw_line(a, b, Color("8d949b"), 2.0)
		draw_line(a + Vector2(-0.55, 0), b + Vector2(-0.55, 1.5), Color("e9edf0"), 0.6)    # el brillo
		if punta:
			draw_colored_polygon(PackedVector2Array([b + Vector2(-1.0, 0), b + Vector2(1.0, 0), b + Vector2(0, -3.2)]), Color("b4bac0"))
