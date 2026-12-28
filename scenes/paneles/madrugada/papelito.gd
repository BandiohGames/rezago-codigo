extends Control
const Chinche := preload("res://scenes/paneles/madrugada/chinche.gd")
const Pila := preload("res://scenes/paneles/madrugada/pila.gd")
## Un papel arrancado del cuaderno de la Nena, clavado con una chinche al CANTO DE LA REPISA de arriba y
## colgando por delante de la mercadería: lo que ella dice.
## V5 (Esteban: "flota aparte, como un PNG sobrepuesto con Paint"; la transición y la chinche no se
## sentían naturales). Lo que faltaba para que se vea DEL lugar:
##   · estar clavado a algo que existe (el canto de madera de la repisa), no a la nada;
##   · recibir la luz de la tienda (tibio y más oscuro abajo, `modulate` del panel) y proyectar su sombra
##     sobre lo de atrás, más lejos abajo (el papel cuelga separado de los productos), con la orilla de arriba
##     arrancada del cuaderno y una esquina que se levanta;
##   · cambiar como se cambia de verdad: la Nena clava cada nota NUEVA ENCIMA de la anterior. La chinche sale,
##     la hoja nueva llega desde adelante (más grande, con la sombra lejos) y se asienta sobre las viejas, que
##     quedan debajo asomando por los bordes (`Pila`), y la chinche entra de golpe atravesándolas.
## Todo evaluado en cada cuadro (`_process`), con el resorte del golpe en subpasos fijos (estable).

const Estilo := preload("res://scenes/componentes/estilo.gd")


const SACAR := 0.10       # la chinche sale
const LLEGA0 := 0.05      # la hoja nueva empieza a llegar…
const LLEGA1 := 0.31      # …y se asienta
const GOLPE := 0.36       # la chinche termina de entrar
const PUNTA := Vector2(0, 7)   # la chinche, respecto del centro de arriba del papel

var chinche: Chinche
var pila: Pila
var _t := -1.0
var _cambio: Callable
var _cambiada := true
var _llega := 1.0         # 0..1: la hoja nueva llegando
var _rebote := 0.0
var _rebote_v := 0.0
var _base_pos := Vector2.ZERO
var _base_rot := 0.0
var _rot_hoja := 0.0      # cada hoja queda un pelito distinta (asoman las de abajo)
var _listo := false
var _n := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pivot_offset = Vector2(size.x / 2.0, 0) + PUNTA
	_base_pos = position
	_base_rot = rotation
	_listo = true
	if pila:   # ya hay un par de notas viejas debajo
		pila.agregar(_base_pos, _base_rot + 0.03, Vector2(2, 1), size, pivot_offset)
		pila.agregar(_base_pos, _base_rot - 0.025, Vector2(-1, 2), size, pivot_offset)

func punta_global() -> Vector2:
	return _base_pos + pivot_offset

func reclavar(cambiar: Callable) -> void:
	_cambio = cambiar
	if _t >= 0.0 and _t < LLEGA0 + 0.5 * (LLEGA1 - LLEGA0) and not _cambiada:
		return                 # la hoja aún no llega: solo cambia lo que va a decir
	if _t >= 0.0 and _t < LLEGA1 * 0.6:
		_cambio.call()         # llegando: escribe encima, sin otra vuelta
		return
	_t = 0.0
	_cambiada = false
	set_process(true)

func _process(delta: float) -> void:
	if not _listo:
		return
	var alza := 0.0
	var aplasta := chinche.aplasta if chinche else 0.0
	if _t >= 0.0:
		var antes := _t
		_t += delta
		# la chinche: sale (suave, sin rebote), espera en la mano y entra acelerando
		if _t < SACAR:
			var u := _t / SACAR
			alza = maxf(chinche.alza if chinche else 0.0, 1.0 - pow(1.0 - u, 3))
		elif _t < LLEGA1:
			alza = 1.0
		else:
			var u := clampf((_t - LLEGA1) / (GOLPE - LLEGA1), 0.0, 1.0)
			alza = 1.0 - u * u * u
		# la hoja: la vieja pasa a la pila y la nueva llega desde adelante
		if _t >= LLEGA0 and not _cambiada:
			_cambiada = true
			if pila:
				pila.agregar(position, rotation, Vector2.ZERO, size, pivot_offset)
			_n += 1
			_rot_hoja = [0.0, 0.022, -0.016, 0.012, -0.024][_n % 5]
			Audio.play("papel", -9.0, 0.12)
			if _cambio.is_valid():
				_cambio.call()
		if _t >= LLEGA0:
			var u := clampf((_t - LLEGA0) / (LLEGA1 - LLEGA0), 0.0, 1.0)
			_llega = 1.0 - pow(1.0 - u, 4)     # entra rápido y se asienta despacio
		if antes < GOLPE and _t >= GOLPE:
			alza = 0.0
			aplasta = 1.0
			_rebote_v = 60.0
			Audio.play("alfiler", -2.0, 0.08)
			Audio.play("papel_tap", -8.0, 0.15)
			if pila:
				pila.golpe()
		if _t >= GOLPE:
			_t = -1.0
			_llega = 1.0
	var pasos := ceili(delta / (1.0 / 240.0))
	var dt := delta / float(maxi(pasos, 1))
	for _i in pasos:
		_rebote_v += (-_rebote * 900.0 - _rebote_v * 26.0) * dt
		_rebote += _rebote_v * dt
	aplasta = maxf(aplasta - delta * 7.0, 0.0)
	# la hoja que llega: viene desde adelante y abajo (más grande, girada), y se apoya en la pila
	var e := 1.0 - _llega
	position = _base_pos + Vector2(9.0 * e, 16.0 * e + _rebote * 0.04)
	rotation = _base_rot + _rot_hoja + 0.07 * e
	scale = Vector2.ONE * (1.0 + 0.07 * e)
	modulate.a = clampf(_llega * 2.2, 0.0, 1.0)
	_altura = e
	if chinche:
		chinche.alza = alza
		chinche.aplasta = aplasta
		chinche.position = punta_global() + Vector2(0, _rebote * 0.04)
		chinche.queue_redraw()
	queue_redraw()
	if _t < 0.0 and absf(_rebote) < 0.01 and absf(_rebote_v) < 0.05 and aplasta <= 0.0:
		_rebote = 0.0
		_rebote_v = 0.0
		position = _base_pos
		scale = Vector2.ONE
		modulate.a = 1.0
		_altura = 0.0
		if chinche:
			chinche.position = punta_global()
		set_process(false)

var _altura := 0.0   # 0 = apoyada en la pila; 1 = en el aire, cerca (la sombra se aleja)

func _draw() -> void:
	dibujar_hoja(self, size, 1.0 + 2.5 * _altura, _n)

## Una hoja de cuaderno colgando: sombra (más lejos abajo: cuelga separada de lo de atrás), la orilla de
## arriba arrancada, renglones, margen, luz de arriba a la izquierda y una esquina de abajo levantada.
static func dibujar_hoja(ci: CanvasItem, tam: Vector2, lejos: float, semilla: int) -> void:
	var forma := PackedVector2Array()
	var x := 0.0
	var i := 0
	while x < tam.x:   # la orilla arrancada: dientecitos irregulares (fijos por hoja)
		forma.append(Vector2(x, 1.2 + float(absi(hash(semilla * 31 + i)) % 7) * 0.22))
		x += 2.6
		i += 1
	forma.append(Vector2(tam.x, 1.0))
	forma.append(Vector2(tam.x - 1.0, tam.y - 5.0))
	forma.append(Vector2(tam.x - 7.0, tam.y))          # la esquina que se levanta
	forma.append(Vector2(0.5, tam.y - 1.0))
	# la sombra: corrida y más blanda abajo
	for k in 4:
		var sombra := PackedVector2Array()
		for q in forma:
			var t := q.y / tam.y
			sombra.append(q + Vector2(0.8 + 2.4 * t, 1.0 + 4.5 * t) * lejos + Vector2(k, k) * 0.7)
		ci.draw_colored_polygon(sombra, Color(0, 0, 0, 0.075))
	ci.draw_colored_polygon(forma, Color("f3ead2"))
	var g := Estilo.grano_papel()
	if g:
		var uvs := PackedVector2Array()
		for q in forma:
			uvs.append((q + Vector2(37, 11) * float(semilla % 5)) / g.get_size())
		ci.draw_polygon(forma, PackedColorArray([Color(1, 1, 1, 0.85)]), uvs, g)
	for r in range(1, int(tam.y / 12.0)):   # los renglones del cuaderno
		ci.draw_line(Vector2(3, 7 + r * 12.0), Vector2(tam.x - 3, 7 + r * 12.0), Color(0.45, 0.6, 0.8, 0.26), 1.0)
	ci.draw_line(Vector2(11, 2), Vector2(11, tam.y - 1), Color(0.85, 0.3, 0.3, 0.28), 1.0)   # el margen rojo
	# la luz: de arriba a la izquierda (la ampolleta); abajo, en la penumbra de la repisa
	for k in 8:
		var t := k / 7.0
		ci.draw_rect(Rect2(0, tam.y * (0.45 + 0.55 * t), tam.x, tam.y * 0.55 / 7.0 + 0.5), Color(0.25, 0.15, 0.05, 0.016 * k))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(tam.x - 7.0, tam.y), Vector2(tam.x - 1.0, tam.y - 5.0), Vector2(tam.x - 6.0, tam.y - 4.0)]), Color("e4d8bc"))   # el revés de la esquina
	ci.draw_circle(Vector2(tam.x / 2.0, 0) + PUNTA, 0.8, Color(0, 0, 0, 0.35))   # el hoyito

## La chinche clavada en `punta` (sin animación): para el mapa y otros papeles.
static func dibujar_chinche(ci: CanvasItem, punta: Vector2, alza: float, aplasta: float, escala: float = 1.0) -> void:
	Chinche.dibujar(ci, punta, alza, aplasta, escala)
