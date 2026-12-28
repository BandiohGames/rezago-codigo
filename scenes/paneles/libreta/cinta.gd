extends Control
## La cinta marcapáginas: sale de ENTRE las hojas (debajo de la hoja de arriba), cruza la tapa y cuelga por el
## borde. Lo que cuelga se mece (péndulo amortiguado) y se curva; la cinta se tuerce un poco al mecerse. Es de
## tela: rojo apagado, el tejido fino (hilos a lo largo y tramas de través), abombada (más clara al centro que en los
## cantos) y con una sombra corta sobre el canto de la libreta.

const ANCHO := 10.0
const CUELGA := 24.0
const C_TELA := Color("8a2f2c")
var quiebre := 20.0      # dónde deja la tapa y empieza a colgar
var ang := 0.0
var vel := 0.0

func empujar(fuerza: float) -> void:
	vel += fuerza

func _process(d: float) -> void:
	vel += (-30.0 * ang - 4.2 * vel) * d
	ang += vel * d
	if absf(vel) > 0.001 or absf(ang) > 0.001:
		queue_redraw()

func _draw() -> void:
	# el eje de la cinta: sobre la tapa, con una leve curva; después cuelga y se curva hacia donde se mece
	var eje: Array = [Vector2(0, -12.0), Vector2(0.5, quiebre * 0.45), Vector2(0, quiebre)]
	var dir := 0.0
	var p := Vector2(0, quiebre)
	for s in 8:
		dir += ang * 0.16
		p += Vector2(sin(dir), cos(dir)) * (CUELGA / 8.0)
		eje.append(p)
	var izq := PackedVector2Array()
	var der := PackedVector2Array()
	var luces: Array = []
	for i in eje.size():
		var a: Vector2 = eje[maxi(i - 1, 0)]
		var b: Vector2 = eje[mini(i + 1, eje.size() - 1)]
		var n := (b - a).normalized().orthogonal()
		var u := maxf(0.0, float(i - 2) / float(eje.size() - 3))
		var giro := sin(ang * 1.4) * u              # al mecerse, la cinta se tuerce un poco y se ve más angosta
		var w := ANCHO * (1.0 - 0.25 * absf(giro)) * 0.5
		izq.append(eje[i] + n * w)
		der.append(eje[i] - n * w)
		luces.append(clampf(0.9 + 0.3 * giro - 0.08 * (1.0 if i == 2 else 0.0), 0.55, 1.15))   # (en el quiebre, un poco en sombra)
	var ult := eje.size() - 1
	var fin: Vector2 = eje[ult]
	var antes: Vector2 = eje[ult - 1]
	var muesca := fin - (fin - antes).normalized() * 2.6   # la punta cortada en V
	# la sombra: corta y suave, sobre el canto de la libreta y, lo que cuelga, sobre el atril
	for capa in [[Vector2(2.2, 1.8), 0.1], [Vector2(1.1, 0.9), 0.18]]:
		var sombra := PackedVector2Array()
		for q in izq:
			sombra.append(q + capa[0])
		sombra.append(muesca + capa[0])   # la V de la punta
		for i in range(der.size() - 1, -1, -1):
			sombra.append(der[i] + capa[0])
		draw_colored_polygon(sombra, Color(0, 0, 0, capa[1]))
	# la tela, abombada: cada tramo en dos mitades (canto más oscuro, centro más claro)
	for i in ult:
		var l1: float = luces[i]
		var l2: float = luces[i + 1]
		var m0 := izq[i].lerp(der[i], 0.42)
		var m1 := izq[i + 1].lerp(der[i + 1], 0.42)
		var e1 := C_TELA * Color(l1 * 0.8, l1 * 0.8, l1 * 0.8)
		var e2 := C_TELA * Color(l2 * 0.8, l2 * 0.8, l2 * 0.8)
		var c1 := C_TELA * Color(l1 * 1.1, l1 * 1.1, l1 * 1.1)
		var c2 := C_TELA * Color(l2 * 1.1, l2 * 1.1, l2 * 1.1)
		var o1 := C_TELA * Color(l1 * 0.7, l1 * 0.7, l1 * 0.7)
		var o2 := C_TELA * Color(l2 * 0.7, l2 * 0.7, l2 * 0.7)
		e1.a = 1.0; e2.a = 1.0; c1.a = 1.0; c2.a = 1.0; o1.a = 1.0; o2.a = 1.0
		if i == ult - 1:
			m1 = muesca   # el último tramo: las dos mitades terminan en la V de la punta
		draw_primitive(PackedVector2Array([izq[i], m0, m1, izq[i + 1]]), PackedColorArray([e1, c1, c2, e2]), PackedVector2Array())
		draw_primitive(PackedVector2Array([m0, der[i], der[i + 1], m1]), PackedColorArray([c1, o1, o2, c2]), PackedVector2Array())
	# el tejido: hilos a lo largo, apenas más claros u oscuros, y la trama de través, muy tenue
	var hilos := 7
	for k in hilos:
		var f := (k + 0.5) / hilos
		var linea := PackedVector2Array()
		for i in ult:
			linea.append(izq[i].lerp(der[i], f))
		linea.append(izq[ult].lerp(muesca, f * 2.0) if f < 0.5 else muesca.lerp(der[ult], f * 2.0 - 1.0))
		draw_polyline(linea, Color(1, 0.9, 0.85, 0.07) if k % 2 == 0 else Color(0.15, 0.02, 0.02, 0.1), 0.45)
	for i in ult:
		var a: Vector2 = eje[i]
		var b: Vector2 = eje[i + 1]
		var largo := a.distance_to(b)
		var t := 0.0
		while t < largo:
			var q := t / maxf(largo, 0.001)
			draw_line(izq[i].lerp(izq[i + 1], q), der[i].lerp(der[i + 1], q), Color(0.1, 0.0, 0.0, 0.06), 0.3)
			t += 1.1
	# el brillo suave del lomo de la tela y el canto en sombra
	var brillo := PackedVector2Array()
	var canto := PackedVector2Array()
	for i in ult:
		brillo.append(izq[i].lerp(der[i], 0.38))
		canto.append(der[i].lerp(izq[i], 0.04))
	draw_polyline(brillo, Color(1, 0.86, 0.8, 0.1), 1.2)
	draw_polyline(canto, Color(0.1, 0.0, 0.0, 0.2), 0.5)
	# donde sale de entre las hojas: la sombra del canto de las hojas sobre la cinta
	var sale := 6.0
	draw_polygon(PackedVector2Array([Vector2(-ANCHO * 0.5, sale), Vector2(ANCHO * 0.5, sale),
		Vector2(ANCHO * 0.5, sale + 3.5), Vector2(-ANCHO * 0.5, sale + 3.5)]),
		PackedColorArray([Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0)]))
