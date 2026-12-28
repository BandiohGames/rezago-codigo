extends Control
## LA CARTA CIFRADA (docs/propuestas/PROPUESTA_ZODIACO.md): una hoja de 340 símbolos en una cuadrícula de 17×20, a tinta,
## con la firma de siempre (un círculo atravesado por una cruz) y, abajo, una hilera de letras que no significa nada.
##
## NO TIENE SOLUCIÓN, y eso es verdad: no hay ningún mensaje escondido, ni siquiera uno que conozcamos. Los símbolos se
## sacan al azar (con una semilla fija: siempre es la misma hoja) con la distribución de un cifrado de verdad (unos pocos
## muy repetidos, muchos raros) y repitiendo de vez en cuando un par de símbolos ya usados, para que parezcan tener
## estructura. Quien la mire verá patrones; ninguno es cierto. No se debe «arreglar» nunca para que diga algo.
##
## Los glifos son propios, con el aire de los de los criptogramas de 1969: círculos con marcas, triángulos, cruces,
## medias lunas y letras sueltas dadas vuelta o de cabeza. TODOS son trazos (nada de texto de una fuente): así se ven
## nítidos a cualquier tamaño.

const Estilo := preload("res://scenes/componentes/estilo.gd")

const COLUMNAS := 17
const FILAS := 20
const SEMILLA := 340
const TINTA := Color(0.07, 0.07, 0.09)
const RESTO := "HRTEBAIKOSELMUPANG"   # lo que sobra al final: letras sin sentido
const MARGEN := Vector2(24.0, 18.0)   # lo que se deja libre alrededor de los símbolos
const PIE := 50.0                     # el espacio de abajo, para la firma y la hilera

## Letras hechas de trazos (en un cuadrado de -1 a 1), que se dibujan dadas vuelta, de cabeza o de lado.
const LETRAS := [
	[[-1, -1, 1, -1, -1, 1, 1, 1]],                                   # Z
	[[-1, 1, -1, -1, 1, 1, 1, -1]],                                   # N
	[[-1, 1, -1, -1, 0, 0.2, 1, -1, 1, 1]],                           # M
	[[-1, -1, -0.5, 1, 0, -0.2, 0.5, 1, 1, -1]],                      # W
	[[-1, -1, -1, 1], [1, -1, -1, 0, 1, 1]],                          # K
	[[1, -1, -1, -1, -1, 1, 1, 1], [-1, 0, 0.6, 0]],                  # E
	[[1, -1, -1, -1, -1, 1], [-1, 0, 0.5, 0]],                        # F
	[[-1, -1, -1, 1, 1, 1]],                                          # L
	[[-1, -1, 1, -1], [0, -1, 0, 1]],                                 # T
	[[-1, -1, 0, 0, 1, -1], [0, 0, 0, 1]],                            # Y
	[[-1, -1, 0, 1, 1, -1]],                                          # V
	[[-1, 1, 0, -1, 1, 1], [-0.5, 0.25, 0.5, 0.25]],                  # A
	[[-1, -1, -1, 1], [1, -1, 1, 1], [-1, 0, 1, 0]],                  # H
	[[-1, 1, -1, -1, 1, 0.5, -1, 0, 1, -0.5, -1, -1]],                # B angular
	[[1, -1, -1, -0.3, 1, 0.3, -1, 1]],                               # S angular
	[[-1, -1, -1, 1], [-1, -0.5, 0.8, 0, -1, 0.5]],                   # thorn
	[[-1, -1, -1, 0.3, 1, 0.3, 1, -1], [0, -1, 0, 1]],                # psi
	[[-1, -1, 1, 1], [1, -1, -1, 1], [0, -1, 0, 1]],                  # asterisco
]

var _glifos: Array = []    # 340 índices de símbolo, de izquierda a derecha y de arriba abajo
var _azar := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_azar.seed = SEMILLA
	_armar()


func _armar() -> void:
	var simbolos := 24 + LETRAS.size()
	var orden: Array = range(simbolos)
	for i in range(simbolos - 1, 0, -1):   # un orden de «frecuencia» barajado, siempre el mismo
		var j := _azar.randi_range(0, i)
		var t = orden[i]
		orden[i] = orden[j]
		orden[j] = t
	var pesos: Array = []
	var suma := 0.0
	for k in simbolos:
		var w := 1.0 / pow(k + 1.0, 0.7)
		pesos.append(w)
		suma += w
	_glifos = []
	while _glifos.size() < COLUMNAS * FILAS:
		if _glifos.size() > 40 and _azar.randf() < 0.14:   # a veces se repite un par ya usado (parece tener estructura)
			var desde := _azar.randi_range(0, _glifos.size() - 3)
			_glifos.append(_glifos[desde])
			if _glifos.size() < COLUMNAS * FILAS:
				_glifos.append(_glifos[desde + 1])
			continue
		var r := _azar.randf() * suma
		var acc := 0.0
		var elegido := 0
		for k in simbolos:
			acc += pesos[k]
			if r <= acc:
				elegido = k
				break
		_glifos.append(orden[elegido])
	queue_redraw()


func _draw() -> void:
	if _glifos.is_empty():
		return
	var celda := Vector2((size.x - MARGEN.x * 2.0) / COLUMNAS, (size.y - MARGEN.y - PIE) / FILAS)
	var ra := RandomNumberGenerator.new()
	ra.seed = SEMILLA + 7   # el temblor de la mano: siempre el mismo
	for f in FILAS:
		var deriva := sin(f * 0.7) * 0.6 + ra.randf_range(-0.3, 0.3)   # cada renglón se ladea un poco
		for c in COLUMNAS:
			var g: int = _glifos[f * COLUMNAS + c]
			var centro := MARGEN + Vector2((c + 0.5) * celda.x + ra.randf_range(-0.5, 0.5), (f + 0.5) * celda.y + deriva + c * 0.04)
			_glifo(g, centro, minf(celda.x, celda.y) * ra.randf_range(0.33, 0.39), ra.randf_range(-0.12, 0.12), 0.8 + ra.randf() * 0.18)
	# abajo: la firma, en el centro, y una hilera chica de letras sin sentido a la izquierda
	_firma(Vector2(size.x * 0.5, size.y - PIE * 0.5 - 1.0), 10.0)
	var f_imp := Estilo.fuente(Estilo.F_IMPRENTA)
	if f_imp:
		draw_string(f_imp, Vector2(MARGEN.x, size.y - 12.0), RESTO, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.4, 6, Color(TINTA, 0.85))


## La firma: un círculo atravesado por una cruz cuyos brazos pasan de largo (el «mira» de un fusil).
func _firma(c: Vector2, r: float) -> void:
	draw_arc(c, r, 0.0, TAU, 96, TINTA, 0.8, true)   # (más puntos y más fino: antes se veía grueso y borroso)
	draw_line(c + Vector2(0, -r * 1.4), c + Vector2(0, r * 1.4), TINTA, 0.75, true)
	draw_line(c + Vector2(-r * 1.4, 0), c + Vector2(r * 1.4, 0), TINTA, 0.75, true)


## Dibuja el símbolo `g` centrado en `c`, de radio `r`, girado `rot`. Del 0 al 23, formas; del 24 en adelante, letras
## hechas de trazos, siempre dadas vuelta, de cabeza o de lado (nunca derechas: así no parece un texto).
func _glifo(g: int, c: Vector2, r: float, rot: float, tono: float) -> void:
	var col := Color(TINTA, tono)
	draw_set_transform(c, rot, Vector2.ONE)
	var w := 0.5
	match g:
		0: draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, col, w, true)
		1:
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, col, w, true)
			draw_circle(Vector2.ZERO, r * 0.24, col)
		2:
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, col, w, true)
			draw_line(Vector2(-r, 0), Vector2(r, 0), col, w, true)
			draw_line(Vector2(0, -r), Vector2(0, r), col, w, true)
		3:
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, col, w, true)
			draw_line(Vector2(0, -r * 1.4), Vector2(0, r * 1.4), col, w, true)
		4: draw_polyline(PackedVector2Array([Vector2(0, -r), Vector2(r, r * 0.8), Vector2(-r, r * 0.8), Vector2(0, -r)]), col, w, true)
		5: draw_polyline(PackedVector2Array([Vector2(0, r), Vector2(r, -r * 0.8), Vector2(-r, -r * 0.8), Vector2(0, r)]), col, w, true)
		6: draw_rect(Rect2(-r * 0.85, -r * 0.85, r * 1.7, r * 1.7), col, false, w, true)
		7: draw_polyline(PackedVector2Array([Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0), Vector2(0, -r)]), col, w, true)
		8:
			draw_line(Vector2(-r, 0), Vector2(r, 0), col, w, true)
			draw_line(Vector2(0, -r), Vector2(0, r), col, w, true)
		9:
			draw_line(Vector2(-r, -r), Vector2(r, r), col, w, true)
			draw_line(Vector2(-r, r), Vector2(r, -r), col, w, true)
		10: draw_arc(Vector2(0, r * 0.3), r, PI, TAU, 24, col, w, true)
		11: draw_arc(Vector2(-r * 0.3, 0), r, -PI / 2.0, PI / 2.0, 24, col, w, true)
		12: draw_polyline(PackedVector2Array([Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r)]), col, w, true)
		13: draw_polyline(PackedVector2Array([Vector2(-r, r), Vector2(-r, -r), Vector2(r, r), Vector2(r, -r)]), col, w, true)
		14:
			draw_line(Vector2(r, -r), Vector2(r, r), col, w, true)
			for k in 3:
				draw_line(Vector2(r, -r + k * r), Vector2(-r, -r + k * r), col, w, true)
		15:
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, col, w, true)
			draw_line(Vector2(-r, -r), Vector2(r, r), col, w, true)
		16:
			draw_line(Vector2(-r, r), Vector2(0, -r), col, w, true)
			draw_line(Vector2(0, -r), Vector2(r, r), col, w, true)
			draw_line(Vector2(-r * 0.5, 0.1), Vector2(r * 0.5, 0.1), col, w, true)
		17:
			draw_polyline(PackedVector2Array([Vector2(-r, -r), Vector2(0, 0), Vector2(r, -r)]), col, w, true)
			draw_line(Vector2(0, 0), Vector2(0, r), col, w, true)
		18:
			draw_arc(Vector2(0, -r * 0.45), r * 0.55, 0.0, TAU, 24, col, w, true)
			draw_arc(Vector2(0, r * 0.45), r * 0.55, 0.0, TAU, 24, col, w, true)
		19:
			draw_circle(Vector2(-r * 0.5, 0), r * 0.2, col)
			draw_circle(Vector2(r * 0.5, 0), r * 0.2, col)
			draw_arc(Vector2(0, -r * 0.1), r, 0.2, PI - 0.2, 24, col, w, true)
		20: draw_polyline(PackedVector2Array([Vector2(-r, -r * 0.2), Vector2(-r * 0.4, r * 0.5), Vector2(0, -r * 0.5), Vector2(r * 0.4, r * 0.5), Vector2(r, -r * 0.2)]), col, w, true)
		21:
			draw_line(Vector2(-r, 0), Vector2(r, 0), col, w, true)
			draw_arc(Vector2(0, 0), r * 0.7, PI, TAU, 20, col, w, true)
		22:
			draw_circle(Vector2.ZERO, r * 0.26, col)
			draw_arc(Vector2.ZERO, r, 0.0, PI, 24, col, w, true)
		23:
			draw_line(Vector2(-r * 0.7, -r), Vector2(-r * 0.7, r), col, w, true)
			draw_line(Vector2(r * 0.7, -r), Vector2(r * 0.7, r), col, w, true)
			draw_line(Vector2(-r, 0), Vector2(r, 0), col, w, true)
		_:
			var k := (g - 24) % LETRAS.size()
			var modo := 1 + k % 3   # 1 = al revés (espejo), 2 = de cabeza, 3 = de lado
			var sx := -1.0 if modo == 1 else 1.0
			var sy := -1.0 if modo == 2 else 1.0
			draw_set_transform(c, rot + (PI / 2.0 if modo == 3 else 0.0), Vector2(sx, sy))
			for trazo in LETRAS[k]:
				var pts := PackedVector2Array()
				for i in range(0, trazo.size(), 2):
					pts.append(Vector2(float(trazo[i]), float(trazo[i + 1])) * r * 0.9)
				draw_polyline(pts, col, w, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
