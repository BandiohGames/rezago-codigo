extends Control
## La hoja que da vuelta: una foto de la página que se enrolla sobre un cilindro que avanza hacia el lomo (como
## se dobla el papel de verdad). La esquina de abajo se levanta primero; sobre la curva, la luz cambia; lo que
## pasa al otro lado muestra el reverso (papel, con la letra traslucida al revés); y delante de la curva, la
## sombra sobre la hoja que queda. `t`: 0 = plana, 1 = ya dio la vuelta.

const C_PAPEL := Color("f5ecd2")
const LOMO := 12.0          # el lomo: donde la hoja se hunde hacia la costura, a la izquierda


const NX := 26
const NY := 9
var foto: Texture2D
var t := 0.0:
	set(v):
		t = v
		queue_redraw()

func _draw() -> void:
	if foto == null:
		return
	var w := size.x
	var hh := size.y
	var e := clampf(t, 0.0, 1.0)
	var alfa := clampf((1.0 - e) / 0.2, 0.0, 1.0)
	# primero se levanta la esquina (inclinada), después la hoja se endereza mientras barre hacia el lomo
	var ang := lerpf(0.34, 0.03, smoothstep(0.0, 0.7, e))
	var n := Vector2(cos(ang), sin(ang))
	var tang := Vector2(-n.y, n.x)
	var cy := hh * 0.5
	var x_ini := w + cy * tan(ang) + 4.0
	var f := Vector2(lerpf(x_ini, -LOMO, e), cy)
	var r := (5.0 + 17.0 * sin(e * PI)) * (1.0 + 0.07 * sin(e * PI * 5.0) * (1.0 - e))   # el papel no es rígido: ondula
	var malla: Array = []
	for i in NX + 1:
		var col: Array = []
		for j in NY + 1:
			var p := Vector2(w * i / float(NX), hh * j / float(NY))
			var d := (p - f).dot(n)
			var q := p
			var th := 0.0
			var z := 0.0
			if d > 0.0:
				var b := p - n * d
				if d < PI * r:
					th = d / r
					q = b + n * (r * sin(th))
					z = r * (1.0 - cos(th))
				else:
					th = PI
					q = b - n * (d - PI * r)
					z = 2.0 * r
			q.y = cy + (q.y - cy) * (1.0 + z * 0.003)   # lo que se levanta, se acerca: se ve más grande
			q.x = maxf(q.x, -LOMO * 0.5)   # (no sale de la libreta: ni pasado el lomo, ni sobre las pestañas)
			q.y = clampf(q.y, -3.0, hh + 3.0)
			col.append([q, th])
		malla.append(col)
	# la sombra de la curva sobre la hoja de abajo (dentro de la hoja)
	if e > 0.01:
		var b1 := f + n * r
		var b2 := b1 + n * (10.0 + r * 0.8)
		var pts := PackedVector2Array([_en_y(b1, tang, 0.0), _en_y(b1, tang, hh), _en_y(b2, tang, hh), _en_y(b2, tang, 0.0)])
		for k in 4:
			pts[k].x = clampf(pts[k].x, -LOMO * 0.5, w)
		var s := Color(0.12, 0.07, 0.02, 0.3 * alfa * sin(e * PI) + 0.08 * alfa)
		draw_primitive(pts, PackedColorArray([s, s, Color(s, 0), Color(s, 0)]), PackedVector2Array())
	var caras: Array = []
	for i in NX:
		for j in NY:
			var th_c: float = (malla[i][j][1] + malla[i + 1][j][1] + malla[i + 1][j + 1][1] + malla[i][j + 1][1]) * 0.25
			caras.append([th_c, i, j])
	caras.sort_custom(func(a, b): return a[0] < b[0])
	# el frente (lo que sigue mirando hacia arriba)
	for c in caras:
		if c[0] >= PI * 0.5:
			continue
		var q := _quad(malla, c[1], c[2])
		var cols := PackedColorArray()
		for v in q[1]:
			var luz := clampf(1.0 - 0.4 * pow(sin(v), 2.0) + 0.13 * exp(-pow((v - 0.45) / 0.22, 2.0)), 0.45, 1.15)   # el brillo en la loma
			cols.append(Color(luz, luz, luz * 0.97, alfa))
		draw_primitive(q[0], cols, q[2], foto)
	# lo que pasó al otro lado: su sombra sobre la hoja, y el reverso
	for c in caras:
		if c[0] < PI * 0.5:
			continue
		var q := _quad(malla, c[1], c[2])
		var sp := PackedVector2Array()
		for v in q[0]:
			sp.append(v + Vector2(2.5, 3.0))
		var so := Color(0, 0, 0, 0.12 * alfa)
		draw_primitive(sp, PackedColorArray([so, so, so, so]), PackedVector2Array())
	for c in caras:
		if c[0] < PI * 0.5:
			continue
		var q := _quad(malla, c[1], c[2])
		var cols := PackedColorArray()
		var trasluz := PackedColorArray()
		for v in q[1]:
			var luz := 0.97 if v >= PI - 0.001 else clampf(0.72 + 0.24 * -cos(v) + 0.1 * exp(-pow((v - 2.4) / 0.3, 2.0)), 0.55, 1.06)
			cols.append(Color(C_PAPEL.r * luz, C_PAPEL.g * luz, C_PAPEL.b * luz, alfa))
			trasluz.append(Color(1, 1, 1, 0.09 * alfa))
		draw_primitive(q[0], cols, PackedVector2Array())
		draw_primitive(q[0], trasluz, q[2], foto)   # la letra del frente, al revés, traslucida
	# el filo del papel: el contorno de lo que se levantó (arriba, abajo y el borde libre)
	var filo := Color(0.3, 0.2, 0.08, 0.4 * alfa)
	for j in [0, NY]:
		var linea := PackedVector2Array()
		for i in NX + 1:
			if malla[i][j][1] > 0.0:
				linea.append(malla[i][j][0])
		if linea.size() > 1:
			draw_polyline(linea, filo, 0.8, true)
	var libre := PackedVector2Array()
	for j in NY + 1:
		libre.append(malla[NX][j][0])
	draw_polyline(libre, filo, 0.9, true)

## El punto de la recta (por `p`, dirección `tang`) que está a la altura `y`.
func _en_y(p: Vector2, tang: Vector2, y: float) -> Vector2:
	return p + tang * ((y - p.y) / tang.y)

func _quad(malla: Array, i: int, j: int) -> Array:
	var a: Array = malla[i][j]
	var b: Array = malla[i + 1][j]
	var c: Array = malla[i + 1][j + 1]
	var d: Array = malla[i][j + 1]
	var uv := PackedVector2Array([Vector2(i / float(NX), j / float(NY)), Vector2((i + 1) / float(NX), j / float(NY)),
		Vector2((i + 1) / float(NX), (j + 1) / float(NY)), Vector2(i / float(NX), (j + 1) / float(NY))])
	return [PackedVector2Array([a[0], b[0], c[0], d[0]]), [a[1], b[1], c[1], d[1]], uv]
