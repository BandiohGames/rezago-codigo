extends Control
## LOS HILOS ROJOS del fundamento: de lo encontrado en la carta a su ojal en la ficha del destino,
## con una comba blanda y su sombra; el que se está tendiendo va de la carta al ratón. Al atar uno, la comba
## se tensa con un rebote.

const PantallaMadrugada := preload("res://scenes/paneles/madrugada_almacen.gd")
const Estilo := preload("res://scenes/componentes/estilo.gd")


var esc: Node
var _habia := false   # había algo dibujado: hay que limpiar una vez más al irse la carta
var _t := 0.0
var _cuerdas: Dictionary = {}   # "p" (la que se está tendiendo) o "c0"/"c1" (atadas) -> Cuerda
const ANCHO := 2.7   # (Esteban: «un poquito más de grosor»; antes 1,6)

## Un HILO de verdad, con su CARRETE y una MANO en la punta. Lo que se juntó:
##   · como hilo: casi no pesa y el aire lo frena mucho (se mueve lento, amortiguado, sin latigazos); no se
##     estira (muchas pasadas de restricción, que solo TIRAN, nunca empujan); sin ángulos (alisado);
##   · tiene un LARGO de verdad (antes se estiraba y encogía solo, como elástico):
##       - si la mano se aleja más que el largo, el hilo se TENSA (queda recto) y recién entonces el carrete
##         suelta más, con resistencia: el hilo tira de la mano y la deja un pelo atrás del cursor;
##       - si la mano se acerca, sobra hilo: queda FLOJO y cuelga; el carrete lo va recogiendo de a poco
##         hasta que queda justo y vuelve a tensarse;
## · la punta va EXACTA en el cursor (cualquier retraso estresa); el resto del hilo la sigue;
##   · paso fijo de 1/120 s: igual de estable a cualquier velocidad de cuadros.
class Cuerda:
	const N := 22
	const PASO := 1.0 / 120.0
	const AIRE := 0.96          # por paso (a 120 por segundo): freno fuerte del aire, sin latigazo; cae ~80 px/s
	const PESO := 400.0         # gravedad efectiva (px/s²)
	const RIGIDEZ := 0.12       # alisado entre vecinos (sin ángulos)
	const RECOGE := 42.0        # px/s que recoge cuando sobra
	const JUSTO := 1.004        # recoge hasta quedar apenas más largo que la distancia (casi tenso)
	var con_mano := true        # el que se está tendiendo; el atado tiene sus dos puntas fijas
	var pts: Array = []
	var prev: Array = []
	var largo := 0.0
	var tension := 0.0          # 0 flojo .. 1 tenso (para dibujarlo)
	var mano := Vector2.INF     # la punta que lleva el cursor
	## (playtest 15-oct: «el hilo queda encima de la barra de abajo»): el borde de abajo de la mesa. El hilo flojo
	## cuelga con su peso, pero se apoya en el canto de la mesa: no cae sobre la barra de la radio y el teléfono
	var piso := INF
	var _acum := 0.0

	func iniciar(a: Vector2, b: Vector2, flojo: float = 1.15) -> void:
		pts.clear()
		prev.clear()
		for i in N:
			var t := float(i) / (N - 1)
			var p := a.lerp(b, t) + Vector2(0, sin(t * PI) * 6.0)
			pts.append(p)
			prev.append(p)
		largo = maxf(a.distance_to(b), 6.0) * flojo
		mano = b

	func paso(a: Vector2, b: Vector2, dt: float) -> void:
		if pts.size() != N:
			iniciar(a, b)
		_acum = minf(_acum + dt, PASO * 8.0)
		while _acum >= PASO:
			_acum -= PASO
			var h := b
			mano = b
			var dist := a.distance_to(h)
			if dist > largo:   # tenso: el carrete suelta lo que haga falta (la punta no se queda atrás)
				largo += dist - largo
			else:              # flojo: el carrete recoge de a poco hasta que queda justo
				largo = maxf(largo - RECOGE * PASO, maxf(dist * JUSTO, 6.0))
			tension = lerpf(tension, clampf((a.distance_to(h) / largo - 0.97) / 0.03, 0.0, 1.0), 0.15)
			_un_paso(a, h)

	func _un_paso(a: Vector2, b: Vector2) -> void:
		pts[0] = a
		pts[N - 1] = b
		for i in range(1, N - 1):
			var p: Vector2 = pts[i]
			var v: Vector2 = (p - prev[i]) * AIRE
			prev[i] = p
			# tenso, el hilo casi no cuelga (la tensión le gana al peso); flojo, cuelga con todo su peso
			pts[i] = p + v + Vector2(0, PESO * (1.0 - 0.85 * tension)) * PASO * PASO
		var seg := largo / float(N - 1)
		for k in 16:   # casi inextensible: solo tira cuando se estira, nunca empuja (de ida y de vuelta: converge)
			for j in range(N - 1):
				var i := j if k % 2 == 0 else N - 2 - j
				var pa: Vector2 = pts[i]
				var pb: Vector2 = pts[i + 1]
				var d := pb - pa
				var l := d.length()
				if l < 0.001 or l <= seg:
					continue
				var corr := d * (1.0 - seg / l) * 0.5
				if i > 0:
					pts[i] = pa + corr
				if i + 1 < N - 1:
					pts[i + 1] = pb - corr
		for i in range(1, N - 1):   # un pelo de rigidez: sin ángulos
			var medio: Vector2 = (pts[i - 1] + pts[i + 1]) * 0.5
			pts[i] = (pts[i] as Vector2).lerp(medio, RIGIDEZ)
		for i in range(1, N - 1):   # el canto de la mesa: ahí se apoya
			if (pts[i] as Vector2).y > piso:
				pts[i] = Vector2(pts[i].x, piso)
				prev[i] = Vector2(prev[i].x, minf(prev[i].y, piso))

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # la textura del hilo se repite a lo largo

var _recoge: Dictionary = {}   # el hilo soltado que el carrete recoge: { a, b, t }
var _oculto: Dictionary = {}   # clave -> true si su alfiler quedó del otro lado del sobre
## Dónde se amarra el hilo al alfiler del cursor: bajo la cabeza, no en la punta de la aguja (el cursor
## está inclinado: la punta abajo a la izquierda, la cabeza arriba a la derecha).
const ENGANCHE := Vector2(5.6, -7.4)

## Se soltó el hilo que se tendía: su punta vuelve a la carta (el carrete lo recoge) y desaparece.
func recoger(a: Vector2) -> void:
	if not _cuerdas.has("p"):
		return
	var c: Cuerda = _cuerdas["p"]
	_cuerdas["r"] = c
	_cuerdas.erase("p")
	_recoge = {"a": a, "b": c.mano, "t": 0.0}

## (auditoría 17-oct, A-2) Se quita el k-ésimo hilo atado: el carrete lo recoge desde el ojal hacia la carta y los
## que venían después ocupan su lugar. `a`: dónde estaba atado en la carta; `de`: el ojal; `total`: cuántos había.
func quitar(k: int, a: Vector2, de: Vector2, total: int) -> void:
	var clave := "c%d" % k
	if _cuerdas.has(clave) and a.x != INF:
		_cuerdas["r"] = _cuerdas[clave]
		_recoge = {"a": a, "b": de, "t": 0.0}
	_cuerdas.erase(clave)
	for j in range(k + 1, total):
		if _cuerdas.has("c%d" % j):
			_cuerdas["c%d" % (j - 1)] = _cuerdas["c%d" % j]
			_cuerdas.erase("c%d" % j)


## El hilo que se estaba tendiendo pasa a ser el k-ésimo atado (sigue el mismo hilo: no salta).
func atar(k: int) -> void:
	if _cuerdas.has("p"):
		_cuerdas["c%d" % k] = _cuerdas["p"]
		_cuerdas.erase("p")
	if _cuerdas.has("c%d" % k):
		_cuerdas["c%d" % k].con_mano = false   # atado: el carrete recoge lo que sobra y queda justo


func _process(d: float) -> void:
	_t += d
	var hay: bool = esc != null and esc.carta_en_mesa != ""
	if not hay:
		_cuerdas.clear()
	if hay or _habia:   # (antes, al sellar, el último dibujo quedaba congelado encima de todo)
		_simular(minf(d, 0.05))
		queue_redraw()
	_habia = hay

## Las puntas de cada hilo: { clave: [desde, hasta] }.
func _puntas() -> Dictionary:
	var out := {}
	if esc == null or esc.carta_en_mesa == "":
		return out
	var f: Array = Juego.estados[esc.carta_en_mesa]["fundamento"]
	var k := 0
	for cruce in f:
		if not "|" in str(cruce):
			continue
		var info: Dictionary = esc.ancla_hilo_info(str(cruce).get_slice("|", 0))
		if (info["pos"] as Vector2).x != INF and not info.get("tapado", false):   # (tapado: bajo el sobre traído)
			out["c%d" % k] = [info["pos"], esc.ojal_hilo(k)]
			_oculto["c%d" % k] = info.get("bajo", Rect2())
		k += 1
	if not esc._hilo_a.is_empty():
		var ap: Dictionary = esc.ancla_pendiente()
		out["p"] = [ap["pos"], get_global_mouse_position() + ENGANCHE]
		_oculto["p"] = ap.get("bajo", Rect2())
	if not _recoge.is_empty():   # el que se recoge: su punta vuelve a la carta en un cuarto de segundo
		var t: float = _recoge["t"]
		out["r"] = [_recoge["a"], (_recoge["b"] as Vector2).lerp(_recoge["a"], t * t * (3.0 - 2.0 * t))]
	return out

func _simular(dt: float) -> void:
	if not _recoge.is_empty():
		_recoge["t"] = minf(float(_recoge["t"]) + dt / 0.28, 1.0)
		if _recoge["t"] >= 1.0:
			_recoge = {}
	var puntas := _puntas()
	for clave in _cuerdas.keys():
		if not puntas.has(clave):
			_cuerdas.erase(clave)
	for clave in puntas:
		if not _cuerdas.has(clave):
			var c := Cuerda.new()
			c.con_mano = clave in ["p", "r"]
			c.iniciar(puntas[clave][0], puntas[clave][1], 1.15 if clave == "p" else 1.02)
			_cuerdas[clave] = c
		_cuerdas[clave].piso = esc._mesa.get_global_rect().end.y - 4.0 if esc and esc._mesa else INF
		_cuerdas[clave].paso(puntas[clave][0], puntas[clave][1], dt)

func _draw() -> void:
	if esc == null or esc.carta_en_mesa == "" or esc._panel != null or not esc._mesa.hilos_visibles():
		return
	for clave in _cuerdas:
		_hilo(_cuerdas[clave].pts, _cuerdas[clave].tension, clave.begins_with("c"), _oculto.get(clave, Rect2()), clave == "p")
	if esc._hilo_a.is_empty() and esc._mesa.hilo_en_mano():   # paso 1: dónde se puede atar
		# (nada de aros que laten): una PUNTADA EN CRUZ del mismo hilo, que respira apenas
		var pulso := 0.5 + 0.5 * sin(_t * 4.0)
		for p in esc._mesa.marcas_para_hilo():
			var a := 3.2
			draw_circle(p + Vector2(0.6, 0.9), 3.6, Color(0, 0, 0, 0.08))
			_cinta(PackedVector2Array([p + Vector2(-a, -a), p + Vector2(a, a)]), ANCHO * 0.8, Color(1, 1, 1, 0.55 + 0.45 * pulso))
			_cinta(PackedVector2Array([p + Vector2(a, -a), p + Vector2(-a, a)]), ANCHO * 0.8, Color(1, 1, 1, 0.55 + 0.45 * pulso))

## Un hilo de algodón rojo: sombra blanda en la mesa, el hilo con su brillo y la torsión de las hebras;
## en la punta de la carta, el ALFILER de oficina (el mismo del mapa).
func _hilo(pts: Array, tension: float = 0.0, atado: bool = false, bajo: Rect2 = Rect2(), en_cursor: bool = false) -> void:
	if pts.size() < 2:
		return
	var oculto := bajo.has_area()
	if oculto:   # el alfiler quedó detrás del sobre: lo que pasa por debajo del sobre NO se ve
		var desde := 0
		while desde < pts.size() - 2 and bajo.has_point(pts[desde]):
			desde += 1
		if desde > 0:
			var p0: Vector2 = pts[desde - 1]
			var p1: Vector2 = pts[desde]
			var borde := p1
			for _i in 8:   # dónde cruza el borde del sobre
				var m := (p0 + p1) / 2.0
				if bajo.has_point(m):
					p0 = m
				else:
					p1 = m
			borde = p1
			pts = [borde] + pts.slice(desde)
			# (nada encima del sobre: el sobre simplemente tapa el hilo, que asoma por su borde)
	if not oculto:
		_vuelta_al_alfiler(pts[0], pts[1], false)   # la mitad de atrás de la vuelta, bajo el alfiler
	var liso := PackedVector2Array()   # Catmull-Rom: el hilo se ve curvo, no quebrado
	for i in pts.size() - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, pts.size() - 1)]
		for k in 3:
			var t := k / 3.0
			var t2 := t * t
			var t3 := t2 * t
			liso.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	liso.append(pts[pts.size() - 1])
	var sombra := PackedVector2Array()
	for q in liso:
		sombra.append(q + Vector2(1.6, 2.6))
	draw_polyline(sombra, Color(0, 0, 0, 0.16), ANCHO * 0.8, true)
	# El hilo es la TEXTURA pintada de hilo torcido (`pintar_hilo.py`), puesta como cinta continua
	# sobre la curva (los vértices se comparten: sin cortes en las curvas). Tenso, un pelo más fino.
	_cinta(liso, ANCHO - 0.3 * tension)
	# la punta de la carta: el alfiler de la tienda, CLAVADO (con su sombra en el papel), encima de la vuelta
	if not oculto:   # (si el sobre se dio vuelta, el alfiler quedó del otro lado: el hilo sale del borde)
		PantallaMadrugada.Chinche.dibujar(self, pts[0], 0.0, 0.0, 0.85)
		_vuelta_al_alfiler(pts[0], pts[1], true)    # la de adelante, por encima: el hilo RODEA la aguja
	if en_cursor:   # en el alfiler del cursor: una vueltita bajo la cabeza, siguiendo la inclinación
		var q: Vector2 = pts[pts.size() - 1]
		var eje := Vector2(0.62, -0.79)
		var lado := Vector2(-eje.y, eje.x)
		var lazo := PackedVector2Array()
		for i in 11:
			var a := PI * i / 10.0
			lazo.append(q + lado * cos(a) * 2.4 + eje * sin(a) * 1.0)
		_cinta(lazo, ANCHO * 0.85)
	if atado:   # la otra punta, en el ojal de la ficha: pasa por el ojal y queda el nudo con su colita
		_nudo(pts[pts.size() - 1], pts[pts.size() - 2])


## La vuelta del hilo alrededor de la aguja, justo bajo la cabeza del alfiler, y la colita que sobra: así
## se ve AMARRADO, no pegado en el aire.
func _vuelta_al_alfiler(p: Vector2, siguiente: Vector2, adelante: bool) -> void:
	var c := p + Vector2(0, 1.4)   # justo bajo la cabeza, donde la aguja entra al papel
	var arco := PackedVector2Array()
	for i in 13:
		var a := (0.0 if adelante else PI) + PI * i / 12.0
		arco.append(c + Vector2(cos(a) * 3.8, sin(a) * 1.6))
	if not adelante:
		var sombra := PackedVector2Array()
		for q in arco:
			sombra.append(q + Vector2(0.6, 1.0))
		draw_polyline(sombra, Color(0, 0, 0, 0.16), ANCHO * 0.7, true)
	# (Esteban: «los extremos atados parecen otro hilo»): la vuelta y la colita son la MISMA cinta de hilo
	# torcido que el resto (antes, líneas planas finas de otro rojo); la de atrás, en la sombra de la aguja
	_cinta(arco, ANCHO * 0.85, Color(0.72, 0.72, 0.72) if not adelante else Color.WHITE)
	if adelante:   # la colita que sobra
		var hacia := (siguiente - p).normalized()
		_cinta(PackedVector2Array([c + Vector2(-3.4, 0.8), c + Vector2(-4.6, 2.2) - hacia * 0.4, c + Vector2(-5.2, 3.6) - hacia * 0.6, c + Vector2(-5.6, 5.4)]), ANCHO * 0.8)


## El nudo en el ojal de la ficha y su colita colgando: el mismo hilo, dado una vuelta sobre sí mismo.
func _nudo(p: Vector2, antes: Vector2) -> void:
	var d := (p - antes).normalized()
	draw_circle(p + Vector2(0.4, 0.8), 1.8, Color(0, 0, 0, 0.2))
	var vuelta := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 13.0
		vuelta.append(p + Vector2(cos(a) * 1.3, sin(a) * 1.1))
	_cinta(vuelta, ANCHO * 0.9)
	_cinta(PackedVector2Array([p + d * 1.0, p + d * 2.4 + Vector2(0.5, 1.4), p + d * 3.2 + Vector2(0.9, 3.0), p + d * 3.6 + Vector2(1.2, 4.8)]), ANCHO * 0.8)


## El hilo: la textura de hilo torcido (`hilo_textura`) puesta como cinta continua sobre la curva. `tinte`
## oscurece la parte que queda en sombra. Todo lo que es hilo (el tendido, las vueltas, las colitas, el nudo)
## pasa por aquí: así se ve un solo hilo.
func _cinta(linea: PackedVector2Array, ancho: float, tinte: Color = Color.WHITE) -> void:
	if linea.size() < 2:
		return
	var tex: Texture2D = Estilo.objeto("hilo_textura")
	if tex == null:
		draw_polyline(linea, Color("9e1a14") * tinte, ancho, true)
		return
	var izq := PackedVector2Array()
	var der := PackedVector2Array()
	var u := PackedFloat32Array()
	var recorrido := 0.0
	for i in linea.size():
		var antes: Vector2 = linea[maxi(i - 1, 0)]
		var despues: Vector2 = linea[mini(i + 1, linea.size() - 1)]
		var n := (despues - antes).normalized()
		var normal := Vector2(-n.y, n.x) * ancho * 0.5
		if i > 0:
			recorrido += linea[i].distance_to(linea[i - 1])
		izq.append(linea[i] + normal)
		der.append(linea[i] - normal)
		u.append(recorrido / (ancho * 4.0))
	var cols := PackedColorArray([tinte, tinte, tinte])
	for i in linea.size() - 1:   # dos triángulos por tramo (un cuadrilátero torcido no siempre se triangula)
		if linea[i].distance_squared_to(linea[i + 1]) < 0.0001:
			continue
		draw_primitive(PackedVector2Array([izq[i], izq[i + 1], der[i + 1]]), cols,
			PackedVector2Array([Vector2(u[i], 0), Vector2(u[i + 1], 0), Vector2(u[i + 1], 1)]), tex)
		draw_primitive(PackedVector2Array([izq[i], der[i + 1], der[i]]), cols,
			PackedVector2Array([Vector2(u[i], 0), Vector2(u[i + 1], 1), Vector2(u[i], 1)]), tex)
