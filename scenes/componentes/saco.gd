extends Control
## EL SACO (bloque 4,; hoja de ruta §3.3, GDD §6): al empezar la noche, la correspondencia común se
## reparte por calle en el cajón, y las cartas raras se apartan a la bandeja de ENTRADA para leerlas con calma.
## Relajado y sin reloj: equivocarse no descuenta (el sobre vuelve y se intenta de nuevo); paga por cada
## sobre puesto bien al primer intento. Se arrastra el sobre a su calle (o clic en la calle, o teclas 1-5); las
## raras se arrastran hasta la ENTRADA (o clic en la ENTRADA, o tecla 0).
##
## Rehecho con Esteban:
##  · a la izquierda, la PILA ordenada de lo que trajo el saco: el de arriba es el sobre de verdad, idéntico al
##    que después se ve en grande, y debajo asoman los cantos de los demás, con volumen y la luz de la lámpara;
##  · a la derecha, el CAJÓN POR CALLE (`cajon_calles.gd`): el de PARA ENVIAR, con un separador por calle;
##  · lo común es variado; lo raro trae el timbre violeta de NO ENTREGADA del cartero de la ruta;
## · vuelta: LLEGA cuando se cierra lo que dice Tito (el cajón entra deslizándose y la pila cae sobre el
##    secante sobre a sobre), el primer sobre lo levanta el jugador de la pila, y al terminar el cajón se va
##    empujado hacia la derecha. El orden de la pila es al azar cada vez (`barajar`).
##
## Ocupa el lugar de la mesa. Los sobres los arma `Juego.sobres_del_saco()`; al terminar avisa con
## `terminado` y el escritorio llama a `Juego.terminar_saco()`.

signal apartada(carta_id: String)      # sale volando hacia la ENTRADA (la bandeja ya le hace lugar, oculta)
signal aterrizo(carta_id: String)      # llegó a su lugar en el montón de la ENTRADA
signal aviso(texto: String)
signal terminado(sobres: int, aciertos: int)

const SobreVisual := preload("res://scenes/componentes/sobre_visual.gd")
const CajonCalles := preload("res://scenes/componentes/cajon_calles.gd")
const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")

const SOBRE_TAM := Vector2(150, 98)
const SOBRE_POS := Vector2(100, 84)
const CAJON_X := 262.0                       # el cajón por calles: su ancho y dónde termina abajo
const CAJON_W := 118.0
const CAJON_PIE := 264.0
const CAJON_TECHO := 8.0                     # hasta dónde puede crecer hacia arriba (el borde de la mesa)
const MANO_CAJON := 0.48                     # (tester: «los espacios eran muy juntos»): el sobre en la mano se achica
                                             # sobre el cajón, para que no tape las calles
const PILA := 0.56                           # la escala de los sobres de la pila
const PILA_BASE := Vector2(7, 226)           # la esquina de abajo a la izquierda de la pila
const CANTO := 1.8                           # cuánto asoma el canto de cada sobre de abajo
const CAE_CADA := 0.045                      # la cascada de la llegada: cada cuánto cae el siguiente sobre
const CAE_DURA := 0.2                        # y lo que tarda cada uno en caer

var sobres: Array = []
var sectores: Array = []          # [{ id, nombre, color, simbolo }] los que existen esta noche
var bandeja_global := Rect2()     # la bandeja de ENTRADA del escritorio (ahí se sueltan las cartas raras)
## ¿Hay que esperar? (mientras Tito habla, el saco todavía no llega a la mesa)
var espera: Callable
## La pose (global) de una carta en el montón de la ENTRADA: { centro, angulo, ancho } (la da la bandeja).
var pose_entrada: Callable
var _i := 0
var _aciertos := 0
var _fallo_este := false
var _en_mano := false             # el sobre `_i` ya salió de la pila y está en la mesa, en grande
var _visual: Control              # el sobre que se está mirando, en grande
var _arriba: Control              # el de arriba de la pila, igual que se verá en grande
var _cajon: Control
var _caj := Rect2()               # dónde queda el cajón (mide lo que necesitan las calles de la noche)
var _arrastrando := false
var _agarre := Vector2.ZERO
var _esc_mano := 1.0              # la escala del sobre arrastrado (se achica sobre el cajón)
var _ocupado := false
var _bajo := ""                   # la calle (o "bandeja") bajo el sobre que se arrastra: se ilumina
var _reloj := 0.0
var _luz: Control
var _llegada := -1.0              # -1 = todavía no llega; luego, segundos desde que empezó a llegar
var _sonados := 0                 # cuántos sobres de la cascada ya sonaron al caer
var _ayudas := 0.0                # la opacidad de las ayudas (aparecen al llegar, se van al terminar)
## La mesa: el saco va encima y la sigue (al abrir la libreta o el mapa, la mesa se corre a la izquierda).
var sigue: Control = null


func _init(lista: Array, noche: int) -> void:
	sobres = lista
	for s in Datos.barrio.get("sectores", []):
		if int(s.get("noche_desde", 1)) <= noche:
			sectores.append(s)
	mouse_filter = Control.MOUSE_FILTER_STOP


## El orden de la pila, al azar cada vez que se abre el saco (Esteban: «que nunca sea el mismo orden y
## que las raras no queden juntas»): el primero siempre es común (para aprender el cajón) y nunca van dos cartas
## raras seguidas.
static func barajar(lista: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var comunes := lista.filter(func(x): return x["tipo"] == "comun")
	var raras := lista.filter(func(x): return x["tipo"] != "comun")
	for arr in [comunes, raras]:
		for k in range(arr.size() - 1, 0, -1):
			var j := rng.randi_range(0, k)
			var t = arr[k]
			arr[k] = arr[j]
			arr[j] = t
	var huecos: Array = []   # después de cada común (nunca antes de la primera)
	for k in comunes.size():
		huecos.append(k)
	for k in range(huecos.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var t = huecos[k]
		huecos[k] = huecos[j]
		huecos[j] = t
	var elegidos := huecos.slice(0, mini(raras.size(), huecos.size()))
	var out: Array = []
	var r := 0
	for k in comunes.size():
		out.append(comunes[k])
		if k in elegidos and r < raras.size():
			out.append(raras[r])
			r += 1
	while r < raras.size():   # (si hubiera más raras que comunes)
		out.append(raras[r])
		r += 1
	return out


func _ready() -> void:
	_cajon = CajonCalles.new(sectores)
	var alto: float = CajonCalles.alto_para(sectores.size(), CAJON_PIE - CAJON_TECHO)
	_caj = Rect2(CAJON_X, CAJON_PIE - alto, CAJON_W, alto)
	# el cajón entra y sale por el borde derecho de la mesa, por debajo del marco: va en un recorte del tamaño
	# de la mesa (el saco entero no recorta: la carta rara se arrastra hasta la ENTRADA, fuera de la mesa)
	var recorte := Control.new()
	recorte.clip_contents = true
	recorte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	recorte.size = Vector2(size.x - 8.0, size.y)
	add_child(recorte)
	_cajon.position = Vector2(size.x + 10.0, _caj.position.y)   # todavía fuera de la mesa
	_cajon.size = _caj.size
	recorte.add_child(_cajon)
	_luz = Control.new()   # la luz de la lámpara sobre la pila (encima del sobre de arriba)
	_luz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_luz.draw.connect(_dibujar_luz_pila)
	_arriba = SobreVisual.new()
	_arriba.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arriba.size = SOBRE_TAM
	_arriba.scale = Vector2(PILA, PILA)
	_arriba.sombra = false   # (la sombra de la pila la pone la pila entera)
	_arriba.visible = false
	add_child(_arriba)
	add_child(_luz)
	_luz.size = size
	_visual = SobreVisual.new()
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual.size = SOBRE_TAM
	_visual.visible = false
	add_child(_visual)


func _process(d: float) -> void:
	_reloj += d
	if sigue and is_instance_valid(sigue):
		position = sigue.position
	if _llegada < 0.0:
		if not espera.is_valid() or not espera.call():
			_llegar()
		return
	if _llegada < _fin_cascada() + 0.1:
		_llegada += d
		var cayeron := int(floor((_llegada - CAE_DURA * 0.8) / CAE_CADA)) + 1
		while _sonados < mini(cayeron, sobres.size()):   # cada sobre que toca el secante
			if _sonados % 3 == 0 or _sonados == sobres.size() - 1:
				Audio.play("papel_tap", -14.0 + (4.0 if _sonados == sobres.size() - 1 else 0.0), 0.15)
			_sonados += 1
		_armar_pila()
	if _arrastrando or _bajo != "" or (not _en_mano and _llegada >= 0.0) or _ayudas < 1.0:
		queue_redraw()
	if _arrastrando:   # sobre el cajón, el sobre se achica alrededor del puntero (suave)
		var m := get_local_mouse_position()
		var meta := MANO_CAJON if _caj.grow(12.0).has_point(m) else 1.0
		if absf(_esc_mano - meta) > 0.002:
			_esc_mano = lerpf(_esc_mano, meta, 1.0 - exp(-d * 16.0))
			_visual.scale = Vector2(_esc_mano, _esc_mano)
			_visual.position = m - _agarre * _esc_mano
	if _cajon:   # la calle bajo el sobre en la mano se abre para recibirlo
		var c := ""
		if _en_mano and not _ocupado:
			c = _bajo if _arrastrando else destino_en(get_local_mouse_position())
		_cajon.abrir_calle("" if c == "bandeja" else c)


# ------------------------------------------------------------------ llegar y irse

func _fin_cascada() -> float:
	return (sobres.size() - 1) * CAE_CADA + CAE_DURA


## Llega a la mesa: el cajón entra deslizándose desde la derecha (con un rebote chico al frenar) y la pila cae
## sobre el secante sobre a sobre. Después se espera a que el jugador levante el primero.
func _llegar() -> void:
	_llegada = 0.0
	_sonados = 0
	var tw := create_tween()
	tw.tween_interval(0.12)
	tw.tween_property(_cajon, "position:x", _caj.position.x, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(Audio.play.bind("madera_down", -12.0, 0.08)).set_delay(0.3)
	tw.parallel().tween_property(self, "_ayudas", 1.0, 0.4).set_delay(0.3)
	Audio.play("papel", -10.0, 0.1)
	_armar_pila()


## Si algo pide repartir antes de que termine la llegada (teclas, pruebas), se termina de golpe.
func _completar_llegada() -> void:
	if _llegada < 0.0:
		_llegar()
	_llegada = _fin_cascada() + 1.0
	_sonados = sobres.size()
	_cajon.position.x = _caj.position.x
	_ayudas = 1.0
	_armar_pila()


func _terminar() -> void:
	_ocupado = true
	_visual.visible = false
	_arriba.visible = false
	var n := sobres.filter(func(x): return x["tipo"] == "comun").size()
	aviso.emit(tr("Saco repartido: %d sobres, %d al primer intento. Ahora, las cartas de la ENTRADA.") % [n, _aciertos])
	# se va: el cajón, empujado hacia la derecha (arranca lento, se va rápido), y las ayudas se apagan
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_callback(Audio.play.bind("madera_down", -12.0, 0.08))
	tw.tween_property(_cajon, "position:x", size.x + 10.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "_ayudas", 0.0, 0.3)
	tw.tween_callback(func(): terminado.emit(n, _aciertos))


# ------------------------------------------------------------------ cómo se ve cada sobre

## Viste un SobreVisual con el aspecto del sobre `s` del saco. Es la ÚNICA forma de vestirlos: la pila, el que
## se mira en grande y el que queda de pie en el cajón son el mismo dibujo.
static func vestir(v: Control, s: Dictionary, idx: int) -> void:
	v.titulo = ""
	v.marcas = []
	v.marcas_tinta = []
	v.secundario = ""
	if s["tipo"] == "carta":   # una de las raras: su propio sobre, su letra, su papel y su timbre de NO ENTREGADA
		var c := Juego.carta(str(s["carta"]))
		v.aplicar(c)
		v.fuente = Estilo.fuente_carta(c)
		v.tinta = Color(Estilo.tinta(c["letra"]))
		v.principal = str(c.get("sobre", {}).get("frente", "")).replace(" / ", "\n")
		return
	var id := "saco_%d_%d" % [Juego.noche, int(s.get("n", idx))]
	match str(s.get("clase", "cuenta")):
		"carta":   # una carta a mano, de algún pariente en otra ciudad: estampilla y matasellos de allá
			v.aplicar({"id": id, "plantilla": "carta_manuscrita", "sobre": {"matasellos": str(s.get("matasellos", ""))}})
			var letra := str(s.get("letra", "redonda_azul_prolija"))
			v.fuente = Estilo.fuente_carta({"letra": letra, "plantilla": "carta_manuscrita"})
			v.tinta = Color(Estilo.tinta(letra))
			v.principal = "%s\n%s" % [s["nombre"], s["direccion"]]   # (sin «Villa Las Golondrinas»: se confundía con la avenida)
		"kraft":   # sobre de papel café con la etiqueta a máquina
			v.aplicar({"id": id, "plantilla": "oficio", "sobre": {}})
			v.kraft = true
			v.empresa = TranslationServer.translate(str(s.get("membrete", "")))
			v.papel = Color(["c9a46c", "c2a070", "cfae78"][absi(id.hash()) % 3])
			v.fuente = Estilo.F_MAQUINA
			v.tinta = Color("2b2b33")
			v.principal = "%s\n%s" % [s["nombre"], s["direccion"]]
		_:         # una cuenta de ventanita
			v.aplicar({"id": id, "plantilla": "oficio", "sobre": {}})
			v.ventana = true
			v.empresa = TranslationServer.translate(str(s.get("membrete", "")))
			v.papel = Color(["f1eee6", "eeeae0", "f3efe4", "e9e4d8", "e8ecee"][absi(v.empresa.hash()) % 5])
			v.fuente = Estilo.F_MAQUINA
			v.tinta = Color("2b2b33")
			v.principal = "%s\n%s" % [s["nombre"], s["direccion"]]


## El papel de un sobre (para los cantos que asoman en la pila).
static func papel_de(s: Dictionary, idx: int) -> Color:
	if s["tipo"] == "carta":
		return SobreVisual.parametros(Juego.carta(str(s["carta"])))["papel"]
	match str(s.get("clase", "cuenta")):
		"carta":
			return SobreVisual.parametros({"id": "saco_%d_%d" % [Juego.noche, int(s.get("n", idx))], "plantilla": "carta_manuscrita"})["papel"]
		"kraft":
			return Color("c6a16a")
	return Color("efebe2")


# ------------------------------------------------------------------ la pila y el sobre en la mano

## El índice del sobre de arriba de la pila, y cuántos quedan en ella.
func _tope() -> int:
	return _i + (1 if _en_mano else 0)


func _en_pila() -> int:
	return maxi(sobres.size() - _tope(), 0)


## Dónde está (arriba a la izquierda) el sobre de arriba de la pila, si quedan `n` en ella.
func _pos_arriba(n: int) -> Vector2:
	return PILA_BASE + Vector2(0, -SOBRE_TAM.y * PILA - maxf(n - 1, 0) * CANTO)


## Cuánto le falta a un sobre de la pila para terminar de caer en la llegada (b = 0 el de más abajo):
## [progreso 0..1, desplazamiento hacia arriba].
func _caida(b: int) -> Vector2:
	if _llegada < 0.0:
		return Vector2(0.0, 0.0)
	var e := clampf((_llegada - b * CAE_CADA) / CAE_DURA, 0.0, 1.0)
	return Vector2(e, -38.0 * (1.0 - e) * (1.0 - e))


## La pila: el sobre de arriba, de verdad; los cantos de los de abajo los dibuja `_draw`.
func _armar_pila() -> void:
	var n := _en_pila()
	var c := _caida(n - 1)
	_arriba.visible = n > 0 and c.x > 0.0
	if _arriba.visible:
		vestir(_arriba, sobres[_tope()], _tope())
		_arriba.pivot_offset = Vector2.ZERO
		_arriba.rotation = 0.0
		_arriba.position = _pos_arriba(n) + Vector2(0, c.y)
		_arriba.modulate.a = clampf(c.x * 3.0, 0.0, 1.0)
		_arriba.queue_redraw()
	queue_redraw()
	if _luz:
		_luz.queue_redraw()


## El sobre de arriba de la pila pasa a la mesa, en grande: sale del mismo lugar y con el mismo tamaño.
func _levantar(de_golpe := false) -> void:
	if _en_mano or _i >= sobres.size():
		return
	var desde := _pos_arriba(_en_pila())
	_en_mano = true
	_fallo_este = false
	vestir(_visual, sobres[_i], _i)
	_visual.modulate.a = 1.0
	_visual.visible = true
	_visual.pivot_offset = Vector2.ZERO
	_visual.queue_redraw()
	if de_golpe:
		_visual.position = SOBRE_POS
		_visual.scale = Vector2.ONE
	else:
		_visual.position = desde
		_visual.scale = Vector2(PILA, PILA)
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_visual, "position", SOBRE_POS, 0.26)
		tw.tween_property(_visual, "scale", Vector2.ONE, 0.26)
		Audio.play("papel", -8.0, 0.1)
	_armar_pila()


## Soltar el sobre en un destino: una calle ("A".."E") o "bandeja".
func soltar_en(destino: String) -> void:
	if _llegada < _fin_cascada():
		_completar_llegada()
	if _ocupado or _i >= sobres.size():
		return
	if not _en_mano:   # (con teclas, sin haberlo levantado antes)
		_levantar(true)
	var s: Dictionary = sobres[_i]
	var bien: bool = (s["tipo"] == "carta" and destino == "bandeja") or (s["tipo"] == "comun" and destino == s["sector"])
	if not bien:
		_rechazar(s, destino)
		return
	if s["tipo"] == "comun" and not _fallo_este:
		_aciertos += 1
	_ocupado = true
	var idx := _i
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	if destino == "bandeja":   # vuela a SU lugar en el montón de la ENTRADA: posición, giro y tamaño exactos
		var id := str(s["carta"])
		Juego.saco_apartadas.append(id)
		apartada.emit(id)   # la bandeja ya la cuenta, pero oculta hasta que aterrice
		var pose: Dictionary = pose_entrada.call(id) if pose_entrada.is_valid() else {}
		var centro := _a_local(pose["centro"]) if not pose.is_empty() else _a_local(bandeja_global.get_center())
		var ancho: float = (float(pose["ancho"]) / get_global_transform().get_scale().x) if not pose.is_empty() else 56.0
		var ang: float = float(pose.get("angulo", 0.0))
		var esc := ancho / SOBRE_TAM.x
		# el giro va sobre el centro del sobre: se pasa el pivote al centro sin que salte
		var c0: Vector2 = _visual.position + SOBRE_TAM * 0.5 * _visual.scale
		_visual.pivot_offset = SOBRE_TAM * 0.5
		_visual.position = c0 - SOBRE_TAM * 0.5
		var medio := (c0 + centro) * 0.5 + Vector2(0, -26)   # un arco: se levanta y cae en el montón
		var vuelo := func(t: float) -> void:
			var a := c0.lerp(medio, t)
			var b2 := medio.lerp(centro, t)
			_visual.position = a.lerp(b2, t) - SOBRE_TAM * 0.5
		tw.set_trans(Tween.TRANS_SINE)
		tw.tween_method(vuelo, 0.0, 1.0, 0.36)
		tw.tween_property(_visual, "scale", Vector2(esc, esc), 0.36)
		tw.tween_property(_visual, "rotation", ang, 0.36)
		Audio.play("papel", -8.0, 0.08)
		tw.chain().tween_callback(func():
			_visual.visible = false
			_visual.rotation = 0.0
			_visual.pivot_offset = Vector2.ZERO
			Audio.play("papel_tap", -5.0, 0.08)
			aterrizo.emit(id)
			_siguiente())
	else:   # vuela hasta la pose de entrada de su calle (derecho, del ancho de leer) y ahí lo toma el cajón
		var esc: float = _cajon.ancho_llegada() / SOBRE_TAM.x
		var centro := _a_local(_cajon.llegada(destino))
		tw.tween_property(_visual, "position", centro - SOBRE_TAM * esc * 0.5, 0.24)
		tw.tween_property(_visual, "scale", Vector2(esc, esc), 0.24)
		tw.tween_property(_visual, "rotation", 0.0, 0.24)
		Audio.play("papel_tap", -10.0, 0.1)
		tw.chain().tween_callback(func():
			_visual.visible = false
			_cajon.agregar(destino, func(v): vestir(v, s, idx))
			get_tree().create_timer(0.2).timeout.connect(func(): Audio.play("papel", -9.0, 0.1))
			_siguiente())


func _siguiente() -> void:
	_ocupado = false
	_en_mano = false
	_i += 1
	if _i >= sobres.size():
		_terminar()
		return
	_levantar()   # el siguiente sale solo de la pila (solo el primero lo levanta el jugador)


func _rechazar(s: Dictionary, destino: String) -> void:
	_fallo_este = true
	Audio.play("negar", -8.0, 0.0)
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(_visual, "position", SOBRE_POS, 0.12)
	for k in 3:
		tw.tween_property(_visual, "position:x", SOBRE_POS.x + (4.0 if k % 2 == 0 else -4.0), 0.04)
	tw.tween_property(_visual, "position:x", SOBRE_POS.x, 0.04)
	if s["tipo"] == "carta":
		aviso.emit(tr("Esa trae el timbre violeta de NO ENTREGADA, joven: el cartero de la ruta no la pudo repartir. Arrástrela a la ENTRADA, pa' leerla con calma."))
	elif destino == "bandeja":
		aviso.emit(tr("Esa no trae el timbre violeta: es correo de todos los días. Va a su calle, en el cajón."))
	else:
		var sec := _sector(str(s["sector"]))
		aviso.emit(tr("Esa calle no es. %s va en la %s.") % [str(s["direccion"]).rsplit(" ", true, 1)[0], sec.get("id", "?")])


# ------------------------------------------------------------------ las manos

func _a_local(g: Vector2) -> Vector2:
	return get_global_transform().affine_inverse() * g


func _rect_pila() -> Rect2:
	var n := _en_pila()
	return Rect2(_pos_arriba(n), Vector2(SOBRE_TAM.x * PILA, SOBRE_TAM.y * PILA + maxf(n - 1, 0) * CANTO))


func _gui_input(ev: InputEvent) -> void:
	if _ocupado or _i >= sobres.size() or _llegada < 0.0:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			if not _en_mano:
				if _rect_pila().has_point(ev.position):
					if _llegada < _fin_cascada():
						_completar_llegada()
					_levantar()
			elif Rect2(_visual.position, SOBRE_TAM * _visual.scale).has_point(ev.position):
				_arrastrando = true
				_esc_mano = _visual.scale.x
				_agarre = (ev.position - _visual.position) / _esc_mano
				Audio.play("papel", -12.0, 0.1)
			else:
				var d := destino_en(ev.position)
				if d != "":
					soltar_en(d)   # clic directo en la calle
		elif _arrastrando:
			_arrastrando = false
			var d := _destino_soltando(ev.position)
			_bajo = ""
			queue_redraw()
			if d != "":
				soltar_en(d)
			else:
				var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(_visual, "position", SOBRE_POS, 0.15)
				tw.tween_property(_visual, "scale", Vector2.ONE, 0.15)
		accept_event()
	elif ev is InputEventMouseMotion and _arrastrando:
		_visual.position = ev.position - _agarre * _esc_mano
		_bajo = _destino_soltando(ev.position)
		accept_event()


## Un clic en la bandeja de ENTRADA (Esteban: «si en las calles se puede con un clic, en la ENTRADA también»):
## la ENTRADA está fuera de la mesa, así que el clic lo recibe el escritorio y lo pasa aquí. Con un sobre en la mano,
## va a la ENTRADA (si es común, se rechaza como siempre). Devuelve true si lo tomó.
func clic_entrada() -> bool:
	if _ocupado or _i >= sobres.size() or _llegada < 0.0 or not _en_mano:
		return false
	soltar_en("bandeja")
	return true


## Dónde caería el sobre si se suelta aquí: una calle del cajón, la ENTRADA, o nada.
func _destino_soltando(p: Vector2) -> String:
	var d := destino_en(p)
	if d == "" and bandeja_global.size.x > 0.0 and bandeja_global.grow(6.0).has_point(get_global_transform() * p):
		d = "bandeja"
	return d


func _unhandled_key_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo) or not is_visible_in_tree() or _llegada < 0.0:
		return
	var k: int = ev.keycode
	if k >= KEY_1 and k < KEY_1 + sectores.size():
		soltar_en(str(sectores[k - KEY_1]["id"]))
		get_viewport().set_input_as_handled()
	elif k == KEY_0:
		soltar_en("bandeja")
		get_viewport().set_input_as_handled()


func destino_en(p: Vector2) -> String:
	if _cajon == null:
		return ""
	return _cajon.seccion_en(p - _caj.position)


## La franja de una calle en el cajón (local del saco).
func rect_casillero(id: String) -> Rect2:
	var r: Rect2 = _cajon.rect_seccion(id)
	return Rect2(r.position + _caj.position, r.size)


func _sector(id: String) -> Dictionary:
	for s in sectores:
		if str(s["id"]) == id:
			return s
	return {}


# ------------------------------------------------------------------ el dibujo

## La luz de la lámpara sobre la pila (encima del sobre de arriba): cálida arriba a la izquierda, se apaga hacia
## abajo a la derecha. Así el de arriba no se ve pegado encima, sino parte del bloque.
func _dibujar_luz_pila() -> void:
	var n := _en_pila()
	if n <= 0 or _caida(n - 1).x < 1.0:
		return
	var a := _pos_arriba(n)
	var tam := SOBRE_TAM * PILA + Vector2(0, (n - 1) * CANTO)
	_luz.draw_polygon(PackedVector2Array([a, a + Vector2(tam.x, 0), a + tam, a + Vector2(0, tam.y)]),
		PackedColorArray([Color(1, 0.94, 0.78, 0.13), Color(1, 0.95, 0.85, 0.02), Color(0.05, 0.03, 0.0, 0.16), Color(0.1, 0.06, 0.02, 0.05)]))
	_luz.draw_line(a + Vector2(0.5, 0.6), a + Vector2(tam.x - 1.0, 0.6), Color(1, 0.97, 0.88, 0.35), 0.7)   # el filo de arriba, que mira a la lámpara


func _draw() -> void:
	# (Esteban: «la pila se ve súper plana»): un bloque de sobres con volumen. La cámara mira desde
	# arriba y un poco desde adelante, y la lámpara está arriba a la izquierda: de cada sobre de abajo se ve el canto
	# de adelante (su filo agarra luz y bajo él queda la rendija oscura) y un pelo del lado derecho, en sombra;
	# más abajo en la pila, más oscuro; el de arriba le hace sombra a los de abajo, y el bloque entero deja su
	# sombra blanda en el secante. Cada uno, un poco corrido y torcido: nadie los apila perfectos.
	var n := _en_pila()
	var tam := SOBRE_TAM * PILA
	var asentados := 0   # los que ya terminaron de caer (desde abajo): la sombra del bloque crece con ellos
	for b in n:
		if _caida(b).x >= 1.0:
			asentados = b + 1
	if asentados > 0:
		var base := _pos_arriba(n) + Vector2(0, (n - asentados) * CANTO)
		var alto_bloque := tam.y + (asentados - 1) * CANTO
		Dibujo.caja(self, Rect2(base + Vector2(3.0, 4.0), Vector2(tam.x + 1.0, alto_bloque)), Color(0, 0, 0, 0.34), 5.0)
		draw_rect(Rect2(base + Vector2(1.0, 1.5), Vector2(tam.x + 1.0, alto_bloque)), Color(0, 0, 0, 0.18))   # el contacto
	for j in range(n - 1, 0, -1):   # de abajo hacia arriba; el 0 es el de arriba (un SobreVisual)
		var idx := _tope() + j
		var c := _caida(n - 1 - j)
		if c.x <= 0.0:
			continue
		var pos := _pos_arriba(n) + Vector2(sin(idx * 2.1) * 1.4 + j * 0.12, j * CANTO + c.y)
		var giro := sin(idx * 1.37) * 0.014 + (1.0 - c.x) * 0.08 * sin(idx * 3.1)
		var papel := papel_de(sobres[idx], idx)
		var hondo := clampf(0.05 + j * 0.018, 0.05, 0.3)
		draw_set_transform(pos + tam * 0.5, giro, Vector2.ONE)
		var r := Rect2(-tam * 0.5, tam)
		if c.x < 1.0:   # mientras cae, su sombra se aleja en el secante
			draw_rect(Rect2(r.position + Vector2(2.0, 3.0 - c.y * 0.4), r.size), Color(0, 0, 0, 0.2 * c.x))
		var col := papel.darkened(hondo)
		col.a = clampf(c.x * 3.0, 0.0, 1.0)
		draw_rect(r, col)
		draw_rect(Rect2(r.end.x - 1.2, r.position.y, 1.2, r.size.y), papel.darkened(hondo + 0.22))            # el lado derecho, en sombra
		draw_line(Vector2(r.position.x + 0.5, r.end.y - 1.1), Vector2(r.end.x - 1.0, r.end.y - 1.1), papel.lightened(0.12).darkened(hondo * 0.5), 0.7)   # el filo con luz
		draw_line(Vector2(r.position.x, r.end.y - 0.2), Vector2(r.end.x, r.end.y - 0.2), Color(0.12, 0.08, 0.04, 0.55), 0.7)   # la rendija
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if n > 1 and _caida(n - 1).x >= 1.0:   # la sombra que el sobre de arriba deja sobre los de abajo
		var a := _pos_arriba(n)
		Dibujo.degradado_v(self, Rect2(a.x + 1.0, a.y + tam.y, tam.x, 3.5), Color(0, 0, 0, 0.32), Color(0, 0, 0, 0.0))
		Dibujo.degradado_h(self, Rect2(a.x + tam.x, a.y + 2.0, 2.0, tam.y), Color(0, 0, 0, 0.28), Color(0, 0, 0, 0.0))
	var fm: Font = Estilo.fuente(Estilo.F_MANO)
	if fm and _ayudas > 0.0:
		var al := _ayudas
		# (nada de texto flotando) cuántos quedan, en un papelito pegado al pie de la pila
		var q := tr("quedan %d") % maxi(sobres.size() - _i, 0)
		var wq := fm.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0
		var pq := Rect2(PILA_BASE.x + (tam.x - wq) / 2.0, PILA_BASE.y + 3.0, wq, 14.0)
		draw_rect(Rect2(pq.position + Vector2(0.8, 1.2), pq.size), Color(0, 0, 0, 0.25 * al))
		draw_rect(pq, Color(0.95, 0.91, 0.79, al))
		Dibujo.texto_centrado(self, fm, q, pq, 10, Color(0.25, 0.18, 0.1, al))
		var t := tr("Violeta NO ENTREGADA → a la ENTRADA.   Las demás → a su calle.   (teclas 1-%d · 0 = ENTRADA)") % sectores.size()
		draw_rect(Rect2(8, 268, 368, 18), Color(0.93, 0.88, 0.74, 0.9 * al))
		draw_string(fm, Vector2(8, 281), t, HORIZONTAL_ALIGNMENT_CENTER, 368, Dibujo.tam_que_cabe(fm, t, 362.0, 10, 6), Color(0.25, 0.18, 0.1, al))   # (27-oct) en alemán y ruso la línea se cortaba al final
	# la calle donde caería el sobre que se arrastra
	if _bajo != "" and _bajo != "bandeja":
		var r := rect_casillero(_bajo)
		draw_rect(r, Color(1, 0.9, 0.6, 0.12 + 0.05 * sin(_reloj * 8.0)))
		draw_rect(r, Color(1, 0.9, 0.6, 0.6), false, 1.0)
	# la ENTRADA (fuera de la mesa, arriba a la izquierda) se ilumina mientras se arrastra una carta
	if bandeja_global.size.x > 0.0:
		var e := Rect2(_a_local(bandeja_global.position), bandeja_global.size / get_global_transform().get_scale())
		if _bajo == "bandeja":   # (19-oct) solo con la carta encima: no se adelanta a decir adónde va (eso, el tutor)
			var a := 0.95
			draw_rect(e.grow(2.0), Color(1, 0.88, 0.55, a), false, 2.0)
			draw_rect(e.grow(4.0), Color(1, 0.88, 0.55, a * 0.35), false, 2.0)
