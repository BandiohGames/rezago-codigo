extends Control
## Panel MAPA (en el atril, al lado de la carta): el plano del barrio, dibujado como un plano de
## catastro de los 90 hecho a mano —tinta sepia y lavados de acuarela— a partir de `barrio.json`
## (claves "mapa" y "lugares"). Las casas particulares muestran solo su número; el nombre lo dice la
## libreta. Clic en una casa clava el alfiler del sobre que está en la mesa; otro clic lo quita.
## El plano se escala al hueco que le dan; la leyenda va en una fila abajo y el estado debajo de ella.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")

const MUNDO := Rect2(10, 10, 780, 680)   # lo que ocupa el plano en el espacio del mapa (barrio.json)
const ABAJO := 18.0                       # alto de la franja de abajo: el estado (la leyenda ya no hace falta)
const MARGEN := 10.0                      # el margen del papel alrededor del plano: el marco y su cuadrícula
const IGLESIA := Vector2(28, 30)   # la parroquia: más ancha y alta que una casa (campanario)
const CASA := Vector2(22, 20)   # La casa de frente (techo + muro), un poco más alta
const TINTA := Color("4a3518")
const CALLE := Color("f3ebd3")
const MANZANA := Color("e2d3a8")
const AGUA := Color("8db6d4")
const PASTO := Color("b3cd93")
const SIMBOLOS := {"circulo": "●", "triangulo": "▲", "cuadrado": "■", "rombo": "◆", "estrella": "★"}

var S := 0.34                     # escala del espacio del mapa al panel (se calcula con el tamaño)
var ORIGEN := Vector2.ZERO
signal ver_en_libreta(lugar_id: String)

var _botones: Dictionary = {}   # lugar_id -> Button
var _btn_libreta: Button        # "→ LIBRETA": la página de la última casa tocada
var _tocada := ""
var _alfil: Control
var _estado: Label
var _ultimo_lugar := ""
var _calles: Array = []         # la red de calles resuelta (para apoyar cada casa en su vereda)


## El papel del mapa: pergamino con las orillas tostadas, dobleces, brújula y cartela.
class Pergamino extends Control:
	const BANDA := 2.6     # el ancho de la franja graduada del marco
	const COLS := 6        # la cuadrícula del margen: A–F
	const FILAS := 5       # y 1–5
	var marco := Rect2()   # el recuadro del plano (lo pone el panel)

	func _draw() -> void:
		Dibujo.degradado_v(self, Rect2(Vector2.ZERO, size), Color("f4ebd2"), Color("e7d9b4"))
		draw_texture_rect(Estilo.grano_papel(), Rect2(Vector2.ZERO, size), true, Color(1, 1, 1, 0.9))
		var e := Color(0.45, 0.3, 0.12, 0.2)
		Dibujo.degradado_h(self, Rect2(0, 0, 12, size.y), e, Color(e.r, e.g, e.b, 0.0))
		Dibujo.degradado_h(self, Rect2(size.x - 12, 0, 12, size.y), Color(e.r, e.g, e.b, 0.0), e)
		Dibujo.degradado_v(self, Rect2(0, 0, size.x, 10), e, Color(e.r, e.g, e.b, 0.0))
		Dibujo.degradado_v(self, Rect2(0, size.y - 10, size.x, 10), Color(e.r, e.g, e.b, 0.0), e)
		# el marco del plano, como en los planos impresos: filete fino por dentro, la franja graduada (tramos
		# alternados, como una escala) con sus cuadros en las esquinas, el filete grueso por fuera y, en el
		# margen, las letras y números de la cuadrícula (los de la guía: «la casa de Rosa está en B4»)
		var m := marco
		var tinta := Color(0.3, 0.2, 0.08)
		var ext := m.grow(BANDA)
		draw_rect(Rect2(ext.position + Vector2(1.2, 1.4), ext.size), Color(0.25, 0.15, 0.05, 0.1), false, 1.6)   # el papel algo hundido
		var tramos := Vector2i(COLS * 2, FILAS * 2)
		for lado in 4:
			var horiz := lado < 2
			var n := tramos.x if horiz else tramos.y
			for i in n:
				if i % 2 == 1:
					continue
				var r: Rect2
				if horiz:
					var x0 := m.position.x + i * m.size.x / n
					r = Rect2(x0, m.position.y - BANDA if lado == 0 else m.end.y, m.size.x / n, BANDA)
				else:
					var y0 := m.position.y + i * m.size.y / n
					r = Rect2(m.position.x - BANDA if lado == 2 else m.end.x, y0, BANDA, m.size.y / n)
				draw_rect(r, Color(tinta.r, tinta.g, tinta.b, 0.72))
		for esq in [ext.position, Vector2(m.end.x, ext.position.y), Vector2(ext.position.x, m.end.y), m.end]:
			draw_rect(Rect2(esq, Vector2(BANDA, BANDA)), Color(tinta.r, tinta.g, tinta.b, 0.8))
		draw_rect(m, Color(tinta.r, tinta.g, tinta.b, 0.75), false, 0.6)
		draw_rect(ext, Color(tinta.r, tinta.g, tinta.b, 0.85), false, 1.1)
		draw_rect(ext.grow(1.6), Color(tinta.r, tinta.g, tinta.b, 0.45), false, 0.5)
		var f := Estilo.fuente(Estilo.F_MAQUINA)
		if f:
			var col := Color(tinta.r, tinta.g, tinta.b, 0.8)
			for i in COLS:   # A B C… arriba y abajo
				var x := m.position.x + (i + 0.5) * m.size.x / COLS
				var l := String.chr(65 + i)
				draw_string(f, Vector2(x - 2.0, ext.position.y - 2.4), l, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, col)
				draw_string(f, Vector2(x - 2.0, ext.end.y + 6.6), l, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, col)
			for j in FILAS:   # 1 2 3… a los lados
				var y := m.position.y + (j + 0.5) * m.size.y / FILAS + 2.0
				draw_string(f, Vector2(ext.position.x - 5.6, y), str(j + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 6, col)
				draw_string(f, Vector2(ext.end.x + 1.8, y), str(j + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 6, col)
		# dobleces del papel, con su sombra y su luz
		draw_line(Vector2(size.x * 0.5, 0), Vector2(size.x * 0.5, size.y), Color(0.3, 0.2, 0.08, 0.12), 1.0)
		draw_line(Vector2(size.x * 0.5 + 1.0, 0), Vector2(size.x * 0.5 + 1.0, size.y), Color(1, 1, 1, 0.22), 1.0)
		draw_line(Vector2(0, size.y * 0.5), Vector2(size.x, size.y * 0.5), Color(0.3, 0.2, 0.08, 0.12), 1.0)
		draw_line(Vector2(0, size.y * 0.5 + 1.0), Vector2(size.x, size.y * 0.5 + 1.0), Color(1, 1, 1, 0.22), 1.0)
		draw_colored_polygon(Dibujo.mancha(Vector2(size.x - 50.0, size.y - 30.0), 18.0, 3.0, 0.12, 22), Color(0.5, 0.35, 0.15, 0.07))


## EL PLANO (bloque 5, vuelta con Esteban). Mapa PICTÓRICO: el suelo en planta (calles, veredas,
## manzanas, agua) y lo que está de pie, de frente (casas, iglesia, árboles, palmera), todo con el mismo punto de
## vista. Lo investigado y acordado:
##  · las calles siguen más allá del marco; solo Los Aromos (el pasaje sin salida de verdad) cierra en rotonda;
##    las que mueren en el canal tienen su baranda;
##  · cada calle con su vereda: las casas se apoyan detrás, nunca pisan la calzada;
##  · el barrio lleno: casas de fondo en tonos tierra apagados, sin número (lo que no se toca); las de la historia
##    resaltan a todo color, con número (lo que se toca). Villa El Canal está desde la noche 1, apagada, y se
##    enciende la noche 5;
##  · la plaza es una manzana entera, con entradas, senderos a la pileta, bancas y árboles; la palmera frente a la
##    casa de Rosa;
##  · La Plaza sigue hasta el canal y cruza por el puente roto (le falta el medio; se pasa por las piedras); la
##    avenida cruza por el puente bueno y sale del mapa;
##  · las anotaciones del cartero, en lápiz azul sobre un pedazo de cinta de enmascarar, donde no tapan nada.
class Plano extends Control:
	var panel: Control            # el panel del mapa (para pasar del espacio del barrio a la pantalla)
	var mapa: Dictionary = {}     # barrio.json → "mapa"
	var calles: Array = []        # las calles ya resueltas (nombre de la noche, sector)
	var bocetos: Array = []       # las que aún no están en el plano (Villa El Canal antes de la noche 5)
	var casas: Array = []         # centros (espacio del barrio) de TODAS las casas de la historia
	var dormidas: Array = []      # centros de las que aún no son de esta noche (se ven como fondo)
	var noche := 1
	var vetados: Array = []       # rectángulos (espacio del barrio) donde no va casa de fondo

	func _p(v: Vector2) -> Vector2:
		return panel._p(v)

	func _v(a) -> Vector2:
		return Vector2(a[0], a[1])

	func _rect(a) -> Rect2:
		return Rect2(a[0], a[1], a[2], a[3])

	func _ruido(x: float) -> float:
		return fmod(absf(sin(x * 12.9898) * 43758.5453), 1.0)

	## Un trazo a mano: la línea por los puntos, partida en tramos que se corren un pelito (siempre igual).
	func _trazo(pts: PackedVector2Array, sem: float, amp: float = 0.3) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var n := maxi(2, int(a.distance_to(b) / 6.0))
			var normal := (b - a).orthogonal().normalized()
			for k in n:
				var t := float(k) / n
				out.append(a.lerp(b, t) + normal * sin(sem + (i * 7 + k) * 1.37) * amp)
		out.append(pts[pts.size() - 1])
		return out

	## ¿Este punto del barrio está libre para una casa de fondo?
	func _libre(q: Vector2, medio: Vector2) -> bool:
		var canal: Array = mapa.get("canal", [610, 660])
		if q.x + medio.x > float(canal[0]) - 2.0 and q.x - medio.x < float(canal[1]) + 2.0:
			return false
		if q.x - medio.x < 12.0 or q.x + medio.x > 788.0 or q.y - medio.y < 12.0 or q.y + medio.y > 688.0:
			return false
		for c in casas:
			if absf(q.x - c.x) < medio.x + 38.0 and absf(q.y - c.y) < medio.y + 34.0:
				return false
		var caja := Rect2(q - medio, medio * 2.0)
		if caja.intersects(_rect(mapa.get("plaza", [0, 0, 0, 0])).grow(4)) or caja.intersects(_rect(mapa.get("cancha", [0, 0, 0, 0])).grow(6)):
			return false
		for r in vetados:
			if caja.intersects(r):
				return false
		var vereda := float(mapa.get("vereda", 7))
		for c in calles:
			if c.get("rotonda", false) and q.distance_to(c["a"]) < float(c["ancho"]) * 0.95 + vereda + medio.length() + 4.0:
				return false
			var cerca := Geometry2D.get_closest_point_to_segment(q, c["a"], c["b"])
			var lejos := float(c["ancho"]) / 2.0 + vereda
			var d := q - cerca
			if absf(d.x) < lejos + medio.x - 1.0 and absf(d.y) < lejos + medio.y - 1.0:
				return false
		return true

	## Una casa de fondo, de frente (el barrio que no es de la historia): muros en tonos tierra apagados, techo de
	## tejas con su cumbrera, ventana con marco, puerta, a veces chimenea. Sin número y con línea fina: se ve, no
	## llama. `base` = el medio de su frente, a ras de vereda. `social`: las casas sociales de Villa El Canal (todas
	## iguales, como se entregaron). `boceto`: solo el contorno a lápiz (lo que Eliseo vio desde la otra orilla).
	func _casa_fondo(base: Vector2, w: float, sem: float, social := false, boceto := false) -> void:
		const MUROS := [Color("dccaa2"), Color("d6bba8"), Color("c4caa9"), Color("bcc3c8"), Color("e3d6ba"), Color("d2b291"), Color("cdbfa6")]
		const TECHOS := [Color("8f5c46"), Color("7f746a"), Color("9a6a4e"), Color("74706a"), Color("85503e")]
		var h := w * 0.6
		var muro: Color = Color("d9d2bf") if social else MUROS[int(_ruido(sem) * MUROS.size()) % MUROS.size()]
		var techo: Color = Color("8a8680") if social else TECHOS[int(_ruido(sem + 3.1) * TECHOS.size()) % TECHOS.size()]
		var r := Rect2(base + Vector2(-w / 2.0, -h), Vector2(w, h))
		var alero := w * 0.06
		var tope := r.position.y - h * (0.5 if social else 0.48 + _ruido(sem + 5.0) * 0.18)
		var techo_pts := PackedVector2Array([Vector2(r.position.x - alero, r.position.y), Vector2(r.get_center().x, tope), Vector2(r.end.x + alero, r.position.y)])
		if boceto:   # a lápiz, sin color
			var lapiz := Color(0.35, 0.33, 0.32, 0.55)
			var cont := techo_pts.duplicate()
			cont.append_array(PackedVector2Array([Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]))
			draw_polyline(cont, lapiz, 0.6)
			draw_line(r.position + Vector2(1, h * 0.5), r.position + Vector2(w - 1, h * 0.5 + 0.4), Color(lapiz.r, lapiz.g, lapiz.b, 0.25), 0.5)
			return
		draw_rect(Rect2(r.position + Vector2(1.0, 0.8), r.size), Color(0.3, 0.2, 0.1, 0.14))   # su sombra
		draw_rect(r, muro)
		draw_rect(Rect2(r.position.x, r.end.y - h * 0.18, w, h * 0.18), muro.darkened(0.12))   # el zócalo
		draw_colored_polygon(techo_pts, techo)
		for k in 2:   # hileras de tejas
			var yk := lerpf(tope, r.position.y, 0.42 + k * 0.3)
			var mitad := (yk - tope) / (r.position.y - tope) * (w / 2.0 + alero)
			draw_line(Vector2(r.get_center().x - mitad, yk), Vector2(r.get_center().x + mitad, yk), techo.darkened(0.25), 0.4)
		if not social and _ruido(sem + 9.0) > 0.6:   # una chimenea en algunas
			draw_rect(Rect2(r.position.x + w * 0.66, tope + h * 0.12, maxf(w * 0.09, 1.0), h * 0.32), techo.darkened(0.2))
		var lado := -1.0 if _ruido(sem + 4.0) > 0.5 else 1.0   # la puerta a un lado, la ventana al otro
		var vent := Rect2(r.get_center() + Vector2(-lado * w * 0.22 - w * 0.12, -h * 0.18), Vector2(w * 0.24, h * 0.34))
		draw_rect(vent, Color(0.36, 0.42, 0.5, 0.75))
		draw_rect(vent, Color(0.97, 0.94, 0.86, 0.9), false, 0.5)
		draw_line(Vector2(vent.get_center().x, vent.position.y), Vector2(vent.get_center().x, vent.end.y), Color(0.97, 0.94, 0.86, 0.9), 0.4)
		draw_rect(Rect2(r.get_center().x + lado * w * 0.2 - w * 0.08, r.end.y - h * 0.5, w * 0.16, h * 0.5), Color(0.42, 0.29, 0.18, 0.85))
		var tinta := Color(TINTA.r, TINTA.g, TINTA.b, 0.5)
		var cont2 := techo_pts.duplicate()
		cont2.append_array(PackedVector2Array([Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]))
		draw_polyline(cont2, tinta, 0.55)

	## Un sitio eriazo: la reja de palos, el pasto crecido y algún tarro (el sitio que nadie compró).
	func _eriazo(base: Vector2, w: float, sem: float) -> void:
		var r := Rect2(base + Vector2(-w / 2.0, -w * 0.5), Vector2(w, w * 0.5))
		for k in 7:
			var q := r.position + Vector2(_ruido(sem + k) * r.size.x, _ruido(sem + k * 2.0) * r.size.y)
			draw_line(q, q + Vector2(0.5, -1.3), Color(0.4, 0.5, 0.25, 0.6), 0.6)
		var x := r.position.x
		while x <= r.end.x:
			draw_line(Vector2(x, r.end.y), Vector2(x, r.end.y - 2.2), Color("7a5a32"), 0.6)
			x += 2.6
		draw_line(Vector2(r.position.x, r.end.y - 1.6), Vector2(r.end.x, r.end.y - 1.6), Color("7a5a32"), 0.4)

	## Un árbol de frente: tronco y copa irregular, con su sombra en el suelo. `pie` = donde toca el suelo.
	func _arbol(pie: Vector2, alto: float, sem: float) -> void:
		draw_colored_polygon(Dibujo.mancha(pie + Vector2(1.2, 0.3), alto * 0.32, sem, 0.15, 10), Color(0.15, 0.2, 0.05, 0.18))
		draw_line(pie, pie + Vector2(0, -alto * 0.45), Color("6a4a2a"), maxf(alto * 0.09, 0.7))
		var copa := pie + Vector2(0, -alto * 0.68)
		draw_colored_polygon(Dibujo.mancha(copa, alto * 0.34, sem, 0.22, 11), PASTO.darkened(0.34 + _ruido(sem) * 0.08))
		draw_colored_polygon(Dibujo.mancha(copa + Vector2(-alto * 0.08, -alto * 0.08), alto * 0.17, sem * 1.3, 0.3, 8), PASTO.darkened(0.12))

	## La rosa de los vientos, dibujada en el papel como el resto del plano (tinta sepia y un lavado de acuarela):
	## el anillo con sus grados, la estrella de cuatro puntas con una cara en sombra y el norte en rojo.
	func _rosa(c: Vector2, fm: Font) -> void:
		var r := 13.0
		var tinta := Color(TINTA.r, TINTA.g, TINTA.b, 0.85)
		draw_colored_polygon(Dibujo.mancha(c, r + 2.5, 4.0, 0.08, 26), Color(0.86, 0.74, 0.48, 0.28))   # el lavado
		draw_arc(c, r, 0.0, TAU, 48, tinta, 0.7, true)
		draw_arc(c, r - 2.2, 0.0, TAU, 48, Color(tinta.r, tinta.g, tinta.b, 0.6), 0.5, true)
		for k in 32:   # los grados, entre los dos anillos
			var a := k * TAU / 32.0
			var d := Vector2(cos(a), sin(a))
			draw_line(c + d * (r - (2.2 if k % 4 == 0 else 1.2)), c + d * r, Color(tinta.r, tinta.g, tinta.b, 0.6), 0.4)
		for k in 8:   # las puntas: las cuatro grandes y las cuatro chicas entre ellas
			var a := k * PI / 4.0 - PI / 2.0
			var largo := r + 3.0 if k == 0 else (r - 0.5 if k % 2 == 0 else r * 0.55)
			var ancho := 2.4 if k % 2 == 0 else 1.5
			var punta := c + Vector2(cos(a), sin(a)) * largo
			var izq := c + Vector2(cos(a - PI / 2.0), sin(a - PI / 2.0)) * ancho
			var der := c + Vector2(cos(a + PI / 2.0), sin(a + PI / 2.0)) * ancho
			var norte := k == 0
			draw_colored_polygon(PackedVector2Array([punta, izq, c]), Color("8a2323") if norte else tinta)
			draw_colored_polygon(PackedVector2Array([punta, der, c]), Color("d9a08a") if norte else Color(0.96, 0.92, 0.82))
			draw_polyline(PackedVector2Array([izq, punta, der]), Color("6a1a1a") if norte else tinta, 0.4, true)
		draw_circle(c, 1.0, tinta)
		if fm:
			draw_string(fm, c + Vector2(-3.0, -r - 4.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("6a1a1a"))

	## La escala gráfica: tramos alternados de 50 m (el barrio entero son unos 400 m de lado).
	func _escala(c: Vector2, f: Font) -> void:
		if f == null:
			return
		var tramo: float = 50.0 * panel.S   # 1 unidad del plano ≈ 1 m
		var x0: float = c.x - tramo
		var tinta := Color(TINTA.r, TINTA.g, TINTA.b, 0.85)
		for k in 2:
			var r := Rect2(x0 + k * tramo, c.y, tramo, 2.0)
			draw_rect(r, tinta if k == 0 else Color(0.96, 0.92, 0.82))
			draw_rect(r, tinta, false, 0.5)
		for k in 3:
			var x: float = x0 + k * tramo
			var txt := str(k * 50)
			draw_string(f, Vector2(x - txt.length() * 1.5, c.y + 7.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, tinta)
		draw_string(f, Vector2(x0 + tramo * 2.0 + 2.5, c.y + 2.6), "m", HORIZONTAL_ALIGNMENT_LEFT, -1, 5, tinta)

	## Un pedazo de cinta de enmascarar con la anotación del cartero encima, en lápiz pasta azul.
	func _cinta(centro: Vector2, texto: String, rot: float, fm: Font, tam: int = 9) -> Rect2:
		var lineas := texto.split("\n")
		var ancho := 0.0
		for l in lineas:
			ancho = maxf(ancho, fm.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x)
		var reng := 9.0 if tam > 7 else 8.0
		var pad := 4.0 if tam > 7 else 2.5
		var alto := lineas.size() * reng + 3.0
		var r := Rect2(Vector2(-ancho / 2.0 - pad, -alto / 2.0), Vector2(ancho + pad * 2.0, alto))
		draw_set_transform(centro, rot + (_ruido(centro.x) - 0.5) * 0.06, Vector2.ONE)
		draw_rect(Rect2(r.position + Vector2(0.8, 1.0), r.size), Color(0, 0, 0, 0.18))
		var pts := PackedVector2Array()   # los cortes de la cinta, rasgados con los dedos
		for k in 5:
			pts.append(Vector2(r.position.x + (0.6 if k % 2 else 0.0), r.position.y + k * r.size.y / 4.0))
		for k in 5:
			pts.append(Vector2(r.end.x - (0.6 if k % 2 else 0.0), r.end.y - k * r.size.y / 4.0))
		draw_colored_polygon(pts, Color(0.97, 0.95, 0.88, 0.94))
		for i in lineas.size():
			var w := fm.get_string_size(lineas[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
			draw_string(fm, Vector2(-w / 2.0, r.position.y + reng + i * reng), lineas[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0.13, 0.22, 0.5))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return r

	func _draw() -> void:
		var S: float = panel.S
		var f := Estilo.fuente(Estilo.F_MAQUINA)
		var fm := Estilo.fuente(Estilo.F_ELISEO)
		if fm == null:
			fm = f
		var canal_x: Array = mapa.get("canal", [610, 660])
		var vereda := float(mapa.get("vereda", 7))
		# 1. el suelo: lavado suave de acuarela; al otro lado del canal, terrenos con pasto ralo
		draw_rect(Rect2(_p(Vector2(10, 10)), Vector2(float(canal_x[0]) - 10.0, 680) * S), Color(0.86, 0.79, 0.62, 0.22))
		var terreno := Rect2(_p(Vector2(float(canal_x[1]), 10)), Vector2(790.0 - float(canal_x[1]), 680) * S)
		draw_rect(terreno, Color(0.8, 0.8, 0.6, 0.18))
		for i in 70:
			var q := terreno.position + Vector2(fmod(i * 13.7, terreno.size.x), fmod(i * 37.1, terreno.size.y))
			draw_line(q, q + Vector2(0.6, -1.4), Color(0.45, 0.5, 0.28, 0.45), 0.6)
			draw_line(q + Vector2(1.0, 0), q + Vector2(1.4, -1.2), Color(0.45, 0.5, 0.28, 0.35), 0.6)
		# 2. el canal: orillas que tiemblan, corriente, matorrales
		var c0 := _p(Vector2(float(canal_x[0]), 10))
		var c1 := _p(Vector2(float(canal_x[1]), 690))
		var izq := PackedVector2Array()
		var der := PackedVector2Array()
		var y := c0.y
		while y <= c1.y + 0.1:
			izq.append(Vector2(c0.x + sin(y * 0.11) * 0.8, y))
			der.append(Vector2(c1.x + sin(y * 0.09 + 2.0) * 0.8, y))
			y += 3.0
		var agua := izq.duplicate()
		var vuelta := der.duplicate()
		vuelta.reverse()
		agua.append_array(vuelta)
		draw_colored_polygon(agua, AGUA)
		var ancho_c := c1.x - c0.x
		draw_rect(Rect2(c0.x + 1.0, c0.y, ancho_c * 0.18, c1.y - c0.y), Color(0.25, 0.42, 0.6, 0.25))   # lo hondo, en las orillas
		draw_rect(Rect2(c1.x - 1.0 - ancho_c * 0.18, c0.y, ancho_c * 0.18, c1.y - c0.y), Color(0.25, 0.42, 0.6, 0.25))
		for k in 6:   # hacia dónde corre el agua
			var fy := c0.y + 30.0 + k * (c1.y - c0.y - 60.0) / 5.0
			var fx := lerpf(c0.x, c1.x, 0.72)
			draw_line(Vector2(fx, fy - 3.0), Vector2(fx, fy + 3.0), Color(0.2, 0.35, 0.55, 0.6), 0.6)
			draw_line(Vector2(fx, fy + 3.0), Vector2(fx - 1.2, fy + 1.6), Color(0.2, 0.35, 0.55, 0.6), 0.6)
			draw_line(Vector2(fx, fy + 3.0), Vector2(fx + 1.2, fy + 1.6), Color(0.2, 0.35, 0.55, 0.6), 0.6)
		for k in 16:
			var cy := c0.y + 8.0 + k * (c1.y - c0.y - 16.0) / 15.0
			var cx := lerpf(c0.x, c1.x, 0.3 + 0.4 * (k % 2))
			var ola := PackedVector2Array()
			for j in 5:
				ola.append(Vector2(cx - 3.0 + j * 1.5, cy + sin(j * 1.5 + k) * 0.7))
			draw_polyline(ola, Color(1, 1, 1, 0.55), 0.7, true)
		for k in 26:
			var lado := izq if k % 2 == 0 else der
			var q := lado[(k * 7) % lado.size()] + Vector2(-1.6 if k % 2 == 0 else 1.6, 0)
			draw_colored_polygon(Dibujo.mancha(q, 1.3, k, 0.3, 7), Color(0.42, 0.56, 0.3, 0.6))
		draw_polyline(izq, TINTA, 0.9, true)
		draw_polyline(der, TINTA, 0.9, true)
		# 3. la plaza: una manzana de pasto con entradas al medio de cada lado y senderos a la pileta
		var pz := Rect2(_p(_v(mapa["plaza"])), Vector2(mapa["plaza"][2], mapa["plaza"][3]) * S)
		draw_rect(pz, PASTO)
		var centro := pz.get_center()
		for punta in [Vector2(centro.x, pz.position.y), Vector2(centro.x, pz.end.y), Vector2(pz.position.x, centro.y), Vector2(pz.end.x, centro.y),
				pz.position, pz.end, Vector2(pz.end.x, pz.position.y), Vector2(pz.position.x, pz.end.y)]:
			draw_line(punta, centro, CALLE.darkened(0.03), 2.0)   # senderos de maicillo desde cada entrada
		draw_circle(centro, 6.0, CALLE)
		draw_circle(centro, 4.0, AGUA)
		draw_arc(centro, 4.0, 0, TAU, 16, Color(TINTA.r, TINTA.g, TINTA.b, 0.7), 0.6, true)
		draw_rect(pz, Color(TINTA.r, TINTA.g, TINTA.b, 0.6), false, 0.7)
		for b in [Vector2(-9, -5), Vector2(9, -5), Vector2(-9, 5), Vector2(9, 5)]:   # las bancas, mirando a la pileta
			draw_rect(Rect2(centro + b - Vector2(1.6, 0.5), Vector2(3.2, 1.0)), Color("7a5a32"))
		# 4. la cancha de tierra
		var cz := Rect2(_p(_v(mapa["cancha"])), Vector2(mapa["cancha"][2], mapa["cancha"][3]) * S)
		draw_rect(cz, Color("d8c49a"))
		for i in 40:
			draw_circle(cz.position + Vector2(fmod(i * 17.3, cz.size.x), fmod(i * 11.9, cz.size.y)), 0.5, Color(0.55, 0.42, 0.25, 0.4))
		var linea := Color(1, 1, 1, 0.75)
		draw_rect(cz.grow(-2.0), linea, false, 0.6)
		var cc := cz.get_center()
		draw_arc(cc, minf(cz.size.x, cz.size.y) * 0.16, 0, TAU, 20, linea, 0.6)
		if cz.size.y > cz.size.x:   # parada: los arcos arriba y abajo
			draw_line(Vector2(cz.position.x + 2, cc.y), Vector2(cz.end.x - 2, cc.y), linea, 0.6)
			for lado: float in [cz.position.y + 2.0, cz.end.y - 2.0]:
				draw_line(Vector2(cc.x - 3.0, lado), Vector2(cc.x + 3.0, lado), Color("5a4020"), 1.4)
				draw_rect(Rect2(cc.x - cz.size.x * 0.22, lado - (0.0 if lado < cc.y else cz.size.y * 0.14), cz.size.x * 0.44, cz.size.y * 0.14), linea, false, 0.5)
		else:
			draw_line(Vector2(cc.x, cz.position.y + 2), Vector2(cc.x, cz.end.y - 2), linea, 0.6)
			for lado: float in [cz.position.x + 2.0, cz.end.x - 2.0]:
				draw_line(Vector2(lado, cc.y - 3.0), Vector2(lado, cc.y + 3.0), Color("5a4020"), 1.4)
		draw_rect(cz, Color(TINTA.r, TINTA.g, TINTA.b, 0.4), false, 0.6)
		# 5. las calles: vereda, solera y calzada (en tres pasadas: los cruces quedan unidos). Lo que sigue
		#    fuera del papel llega al marco sin punta; solo Los Aromos cierra en su rotonda.
		for pasada in 4:
			for c in calles:
				var pts := _trazo(PackedVector2Array([_p(c["a"]), _p(c["b"])]), float(c["a"].x + c["b"].y) * 0.01)
				var ancho := float(c["ancho"]) * S
				var tierra: bool = c.get("tierra", false)
				var w := 0.0
				var col := Color.WHITE
				match pasada:
					0:   # el borde exterior de la vereda (la línea de los sitios)
						if tierra:
							continue
						w = ancho + 2.0 * vereda * S + 0.8
						col = Color(TINTA.r, TINTA.g, TINTA.b, 0.35)
					1:   # la vereda
						if tierra:
							continue
						w = ancho + 2.0 * vereda * S
						col = Color("e6dcc4")
					2:   # la solera
						w = ancho + 1.4
						col = TINTA if not tierra else Color(0.5, 0.36, 0.18, 0.5)
					3:   # la calzada
						w = ancho
						col = CALLE if not tierra else Color("dcc79c")
				draw_polyline(pts, col, w, false)
				if c.get("rotonda", false):
					draw_circle(pts[0], w / 2.0 + ancho * 0.45, col)
		for c in calles:   # la rotonda del pasaje: el retorno al fondo, porque detrás están los patios de las casas de
			if not c.get("rotonda", false):   # Los Zorzales (su pandereta cierra el pasaje); los niños juegan al luche ahí
				continue
			var o := _p(c["a"])
			var an := float(c["ancho"]) * S
			var rv := an / 2.0 + an * 0.45 + vereda * S   # el borde de afuera de la vereda del retorno
			# la pandereta (placas de concreto entre postes): el fondo de los patios de Los Zorzales, recta, justo
			# donde termina la vereda del retorno. Por eso el pasaje no sigue.
			var tinta := Color(TINTA.r, TINTA.g, TINTA.b, 0.85)
			var xp := o.x - rv - 0.9
			var alto := rv * 1.5
			draw_line(Vector2(xp + 0.6, o.y - alto), Vector2(xp + 0.6, o.y + alto), Color(0, 0, 0, 0.12), 1.2)   # su sombra
			draw_line(Vector2(xp, o.y - alto), Vector2(xp, o.y + alto), tinta, 0.8)
			var yp := o.y - alto
			while yp <= o.y + alto + 0.1:   # los postes
				draw_rect(Rect2(xp - 0.75, yp - 0.75, 1.5, 1.5), tinta)
				yp += alto / 3.0
			# el luche, con tiza de colores, en el asfalto del retorno (los niños juegan ahí porque no pasan autos)
			var tiza := Color(0.86, 0.36, 0.42, 0.85)
			var q := an * 0.2
			var l0 := o + Vector2(-q * 2.2, 0.0)
			for cu: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(2, -0.5), Vector2(2, 0.5), Vector2(3, 0)]:
				draw_rect(Rect2(l0 + Vector2(cu.x * q, cu.y * q - q * 0.5), Vector2(q, q)), tiza, false, 0.6)
			draw_arc(l0 + Vector2(q * 4.0, 0), q * 0.6, -PI * 0.5, PI * 0.5, 8, tiza, 0.6)   # el cielo
			# el letrero de «calle sin salida» a la entrada (cuadro azul, la T blanca con la barra roja)
			var ent := _p(c["b"] + Vector2(-23.0, float(c["ancho"]) / 2.0 + vereda + 18.0))   # en la esquina sur, mirando al pasaje
			draw_line(ent, ent + Vector2(0, -5.0), Color("5a5a5a"), 0.7)
			var cartel := Rect2(ent + Vector2(-2.4, -9.8), Vector2(4.8, 4.8))
			draw_rect(cartel, Color("2f5a9a"))
			draw_line(cartel.position + Vector2(2.4, 1.2), cartel.position + Vector2(2.4, 4.0), Color.WHITE, 0.8)
			draw_line(cartel.position + Vector2(0.9, 1.2), cartel.position + Vector2(3.9, 1.2), Color("e04a3a"), 1.0)
			draw_rect(cartel, Color(TINTA.r, TINTA.g, TINTA.b, 0.7), false, 0.3)
		for c in calles:   # el eje de las calles, discontinuo y tenue
			if c.get("tierra", false):
				continue
			var a: Vector2 = _p(c["a"])
			var b: Vector2 = _p(c["b"])
			var largo := a.distance_to(b)
			var t := 0.02 if not c.get("rotonda", false) else float(c["ancho"]) * S * 1.1 / largo
			while t < 0.98:
				draw_line(a.lerp(b, t), a.lerp(b, minf(t + 3.0 / largo, 1.0)), Color(TINTA.r, TINTA.g, TINTA.b, 0.15), 0.6)
				t += 9.0 / largo
			if str(c.get("fin", "")) == "canal":   # muere en la orilla: su baranda
				var dir := (b - a).normalized()
				var n := dir.orthogonal() * float(c["ancho"]) * S * 0.5
				draw_line(b - dir * 1.5 + n, b - dir * 1.5 - n, Color("7a5a32"), 1.4)
		# 6. el puente peatonal, roto (el único cruce cercano: el de los autos está lejos, por la carretera):
		#    tablones en cada orilla, el medio caído, un tablón flotando y las piedras por donde se cruza
		var yr := float(mapa.get("puente_roto", {}).get("y", 470))
		var p0 := _p(Vector2(float(canal_x[0]) - 2.0, yr))
		var p1 := _p(Vector2(float(canal_x[1]) + 2.0, yr))
		var alto_p := 12.0 * S
		var hueco: Array[float] = [0.36, 0.64]
		for viga: float in [-alto_p / 2.0, alto_p / 2.0]:
			draw_line(p0 + Vector2(0, viga), p0.lerp(p1, hueco[0]) + Vector2(0, viga + 0.9), Color("6a4526"), 1.2)
			draw_line(p0.lerp(p1, hueco[1]) + Vector2(0, viga - 0.7), p1 + Vector2(0, viga), Color("6a4526"), 1.2)
		var xp := 0.02
		while xp < 1.0:
			if xp < hueco[0] - 0.03 or xp > hueco[1] + 0.03:
				var q := p0.lerp(p1, xp)
				draw_rect(Rect2(q.x - 0.9, q.y - alto_p / 2.0, 1.8, alto_p), Color("a8784a"))
				draw_rect(Rect2(q.x - 0.9, q.y - alto_p / 2.0, 1.8, alto_p), Color(0.3, 0.18, 0.08, 0.6), false, 0.4)
			xp += 0.08
		var caido := p0.lerp(p1, 0.5)
		draw_line(caido + Vector2(-2.4, 3.0), caido + Vector2(1.8, 5.0), Color("a8784a"), 1.4)   # un tablón caído
		# las piedras por donde se cruza ahora (playtest 14-oct: eran una mancha gris en el hueco del puente): un paso de
		# piedras de orilla a orilla, un poco aguas abajo del puente; cada una con su contorno, la luz arriba y el
		# anillo del agua que la rodea
		var y_paso := p0.y + alto_p / 2.0 + 9.0
		for k in 3:
			var pp := Vector2(lerpf(p0.x, p1.x, 0.24 + k * 0.26), y_paso + (1.4 if k == 1 else -0.4))
			draw_arc(pp + Vector2(0, 0.3), 2.0, 0.0, TAU, 14, Color(1, 1, 1, 0.35), 0.4, true)            # el agua que la rodea
			var forma := Dibujo.mancha(pp, 1.6, 11 + k, 0.22, 9)
			draw_colored_polygon(Dibujo.mancha(pp + Vector2(0.4, 0.6), 1.6, 11 + k, 0.22, 9), Color(0.1, 0.16, 0.22, 0.35))   # su sombra en el agua
			draw_colored_polygon(forma, Color("8c877c"))
			draw_colored_polygon(Dibujo.mancha(pp + Vector2(-0.35, -0.45), 0.85, 31 + k, 0.2, 8), Color("bdb8ab"))       # la luz arriba
			draw_polyline(forma + PackedVector2Array([forma[0]]), Color(0.25, 0.2, 0.15, 0.75), 0.4, true)
		# (dónde van los nombres y las cintas: ahí no se dibujan casas de fondo)
		vetados = []
		for c in calles:
			if str(c.get("nombre", "")) == "" or f == null:
				continue
			var ancho_t := (f.get_string_size(str(c["nombre"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(c.get("tam", 6))).x + 16.0) / S
			var cw: Vector2 = (c["a"] as Vector2).lerp(c["b"], float(c.get("donde", 0.5)))
			var vert := absf((c["b"] as Vector2).y - (c["a"] as Vector2).y) > absf((c["b"] as Vector2).x - (c["a"] as Vector2).x)
			vetados.append(Rect2(cw - (Vector2(10, ancho_t / 2.0) if vert else Vector2(ancho_t / 2.0, 10)), Vector2(20, ancho_t) if vert else Vector2(ancho_t, 20)))
		for n in mapa.get("notas", []):
			if int(n.get("desde_noche", 1)) > noche or int(n.get("hasta_noche", 99)) < noche:
				continue
			var lineas := str(n["texto"]).split("\n")
			var largo := 0
			for l in lineas:
				largo = maxi(largo, l.length())
			var tam := Vector2(largo * 4.6 / S * 0.55, lineas.size() * 9.0 / S + 6.0)
			if int(n.get("rot", 0)) != 0:
				tam = Vector2(tam.y, tam.x)
			vetados.append(Rect2(_v(n["pos"]) - tam / 2.0, tam))
		# 7. el barrio: los sitios a ambos lados de cada calle, uno al lado del otro (como se lotearon), cada uno con
		#    su casa al frente; de vez en cuando un sitio eriazo, y un árbol en el patio de atrás de algunas
		for ci in calles.size():
			var c: Dictionary = calles[ci]
			if c.get("tierra", false):
				continue
			var a: Vector2 = c["a"]
			var b: Vector2 = c["b"]
			var dir := (b - a).normalized()
			var normal := dir.orthogonal()
			var largo := a.distance_to(b)
			var horiz := absf(dir.x) > absf(dir.y)
			var borde := float(c["ancho"]) / 2.0 + vereda
			for lado: float in [-1.0, 1.0]:
				var t := 4.0
				var n_sitio := 0
				while t < largo - 4.0:
					var sitio := 46.0 + _ruido(ci * 5.0 + t * 0.07 + lado) * 6.0   # frente del sitio (espacio del barrio)
					var w_m := sitio - 7.0
					var sem := t * 0.37 + ci * 11.0 + lado
					var w_px := w_m * S
					var h_m := w_px * 0.6 * 1.55 / S
					var q: Vector2   # el centro de la casa
					if horiz:
						q = a + dir * (t + sitio / 2.0) + normal * lado * (borde + h_m / 2.0 + 1.0)
					else:
						q = a + dir * (t + sitio / 2.0) + normal * lado * (borde + w_m / 2.0 + 2.0)
					var medio := Vector2(w_m / 2.0, h_m / 2.0) if horiz else Vector2(w_m / 2.0, h_m / 2.0)
					# el deslinde del sitio: una línea fina desde la vereda hacia el fondo de la manzana
					var lin0 := a + dir * t + normal * lado * (borde + 1.0)
					var lin1 := lin0 + normal * lado * 46.0
					if _libre((lin0 + lin1) / 2.0, Vector2(2, 2)):
						draw_line(_p(lin0), _p(lin1), Color(TINTA.r, TINTA.g, TINTA.b, 0.13), 0.5)
					if _libre(q, medio):
						var base_px := _p(q + Vector2(0, h_m / 2.0))
						if _ruido(sem + 7.0) < 0.07:
							_eriazo(base_px, w_px, sem)
						else:
							if horiz and lado > 0.0 and _ruido(sem + 11.0) > 0.7:   # un árbol en el patio, detrás (al norte)
								_arbol(base_px + Vector2(w_px * 0.3, -h_m * S * 0.9), 7.5, sem)
							_casa_fondo(base_px, w_px, sem)
					t += sitio
					n_sitio += 1
		# Villa El Canal: las casas sociales del Pasaje 1, todas iguales, a ambos lados (o, antes de la noche 5,
		# el boceto a lápiz de Eliseo: contornos sin color ni números, porque no tenía el plano)
		var villa_dibujada := false
		for c in calles + bocetos:
			if str(c.get("calle", "")) != "canal_p1":
				continue
			var es_boceto := bocetos.has(c)
			var a: Vector2 = c["a"]
			var b: Vector2 = c["b"]
			if es_boceto:
				var pl := _trazo(PackedVector2Array([_p(a), _p(b)]), 2.0, 0.5)
				for i in pl.size() - 1:
					if i % 2 == 0:
						draw_line(pl[i] + Vector2(-float(c["ancho"]) * S / 2.0, 0), pl[i + 1] + Vector2(-float(c["ancho"]) * S / 2.0, 0), Color(0.35, 0.33, 0.32, 0.5), 0.6)
						draw_line(pl[i] + Vector2(float(c["ancho"]) * S / 2.0, 0), pl[i + 1] + Vector2(float(c["ancho"]) * S / 2.0, 0), Color(0.35, 0.33, 0.32, 0.5), 0.6)
			var t := 28.0
			while t < a.distance_to(b) - 10.0:
				for lado: float in [-1.0, 1.0]:
					# del lado del canal hay poco sitio: casas más angostas, pegadas a la vereda
					var ancho_casa := 11.0 if lado < 0.0 else 15.0
					var q := Vector2(a.x + lado * (float(c["ancho"]) / 2.0 + vereda + ancho_casa / S / 2.0 + 1.0), a.y + t)
					var ocupada := false
					for cs in casas:
						if absf(q.x - cs.x) < 40.0 and absf(q.y - cs.y) < 66.0:
							ocupada = true
					if es_boceto:   # también donde después irán las casas con número
						_casa_fondo(_p(q + Vector2(0, 14.0)), ancho_casa, t, true, true)
					elif not ocupada:
						_casa_fondo(_p(q + Vector2(0, 14.0)), ancho_casa, t, true)
				t += 64.0
			villa_dibujada = true
		# 8. los árboles: alrededor de la plaza, en algunos patios y en la orilla; la palmera, frente a lo de Rosa
		for i in 22:
			var t := float(i) / 22.0
			var q: Vector2
			if t < 0.25:
				q = pz.position + Vector2(t / 0.25 * pz.size.x, 3.0)
			elif t < 0.5:
				q = pz.position + Vector2(pz.size.x - 2.5, (t - 0.25) / 0.25 * pz.size.y)
			elif t < 0.75:
				q = pz.position + Vector2((1.0 - (t - 0.5) / 0.25) * pz.size.x, pz.size.y - 1.5)
			else:
				q = pz.position + Vector2(2.5, (1.0 - (t - 0.75) / 0.25) * pz.size.y)
			if absf(q.x - centro.x) < 4.0 or absf(q.y - centro.y) < 4.0:
				continue   # las entradas quedan libres
			_arbol(q, 9.0 + _ruido(i * 1.7) * 2.5, i * 1.3)
		var palmera := pz.position + Vector2(pz.size.x * 0.18, pz.size.y * 0.24)
		draw_line(palmera, palmera + Vector2(0.8, -9.0), Color("7a5a32"), 1.0)
		var copa := palmera + Vector2(0.8, -9.0)
		for k in 7:   # las hojas, que nacen arriba y se arquean hacia abajo
			var a := -PI + k * PI / 6.0
			var hoja := PackedVector2Array([copa, copa + Vector2(cos(a) * 2.6, sin(a) * 1.6 - 1.2), copa + Vector2(cos(a) * 4.4, 1.2 + absf(cos(a)) * 1.2)])
			draw_polyline(hoja, Color("4f7a3a"), 0.9, true)
		# 9. los nombres de las calles, en la calzada, con su chapita de color
		if f == null:
			return
		for c in calles:
			if str(c.get("nombre", "")) == "":
				continue
			var a: Vector2 = _p(c["a"])
			var b: Vector2 = _p(c["b"])
			var vertical := absf(b.y - a.y) > absf(b.x - a.x)
			var txt := str(c["nombre"])
			var tam := int(c.get("tam", 6))
			var ancho_t := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
			var centro_t: Vector2 = a.lerp(b, float(c.get("donde", 0.5)))
			var sec: Dictionary = c.get("sector_dic", {})
			draw_set_transform(centro_t, -PI / 2.0 if vertical else 0.0, Vector2.ONE)
			var x0 := -ancho_t / 2.0
			if not sec.is_empty():
				x0 += 5.0
				var chapa := Rect2(x0 - 11.0, -3.6, 9.0, 7.2)
				draw_rect(chapa, Color(str(sec.get("color", "#888888"))))
				draw_string(f, Vector2(chapa.position.x, 2.4), str(sec.get("id", "")), HORIZONTAL_ALIGNMENT_CENTER, chapa.size.x, 6, Color(1, 1, 1, 0.95))
			draw_string(f, Vector2(x0, 2.2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, TINTA if not sec.is_empty() else Color(TINTA.r, TINTA.g, TINTA.b, 0.62))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# el nombre del canal, como se rotula el agua: azul, a lo largo de la corriente, con un halo claro
		var nom_c := tr("canal San Carlos")
		draw_set_transform(Vector2(lerpf(c0.x, c1.x, 0.42), _p(Vector2(0, 250)).y), -PI / 2.0, Vector2.ONE)
		var wc := fm.get_string_size(nom_c, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string_outline(fm, Vector2(-wc / 2.0, 3.5), nom_c, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color(0.86, 0.92, 0.97, 0.9))
		draw_string(fm, Vector2(-wc / 2.0, 3.5), nom_c, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("1f4a7a"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var pzt := tr("PLAZA")
		draw_string(f, Vector2(centro.x - f.get_string_size(pzt, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x / 2.0, centro.y + 13.0), pzt, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(TINTA.r, TINTA.g, TINTA.b, 0.7))
		if noche >= 5:   # el plano municipal ya llegó: la villa con su nombre impreso
			var nv := tr("VILLA EL CANAL")
			var wv := f.get_string_size(nv, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x
			draw_string(f, _p(Vector2(708, 352)) + Vector2(-wv / 2.0, 0), nv, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, TINTA)
		# 9½. (playtest 15-oct D-4) un número raro que alguien anotó a lápiz en el papel del plano, chico y tenue
		var fe := Estilo.fuente(Estilo.F_ELISEO)
		for n in Datos.secretos.get("numeros", []):
			if str(n.get("en", "")) == "mapa" and fe != null:
				draw_set_transform(_p(_v(n["pos"])), deg_to_rad(float(n.get("rot", 0))), Vector2.ONE)
				draw_string(fe, Vector2.ZERO, str(n["rayado"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.3, 0.28, 0.26, 0.5))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# 10. las anotaciones del cartero, en su cinta
		for n in mapa.get("notas", []):
			if int(n.get("desde_noche", 1)) > noche or int(n.get("hasta_noche", 99)) < noche:
				continue
			var cen := _p(_v(n["pos"]))
			var rc := _cinta(cen, str(n["texto"]), deg_to_rad(float(n.get("rot", 0))), fm, int(n.get("tam", 9)))
			if n.has("flecha"):   # una flecha a lápiz, de la cinta a lo que señala (para no tapar lo señalado)
				var dest := _p(_v(n["flecha"]))
				var ini: Vector2
				if absf(dest.x - cen.x) - rc.size.x * 0.5 > absf(dest.y - cen.y) - rc.size.y * 0.5:   # de costado
					ini = cen + Vector2(rc.end.x if dest.x > cen.x else rc.position.x, clampf(dest.y - cen.y, rc.position.y + 2.0, rc.end.y - 2.0))
				else:
					ini = cen + Vector2(clampf(dest.x - cen.x, rc.position.x + 4.0, rc.end.x - 4.0), rc.end.y if dest.y > cen.y else rc.position.y)
				var ctrl := ini.lerp(dest, 0.5) + (dest - ini).orthogonal() * 0.12
				var lapiz := Color(0.13, 0.22, 0.5, 0.75)
				var prev := ini
				for k in range(1, 13):
					var tt := k / 12.0
					var pt := ini.lerp(ctrl, tt).lerp(ctrl.lerp(dest, tt), tt)
					draw_line(prev, pt, lapiz, 0.5, true)
					prev = pt
				var dir := (dest - ctrl).normalized()
				draw_line(dest, dest - dir.rotated(0.45) * 3.0, lapiz, 0.5, true)
				draw_line(dest, dest - dir.rotated(-0.45) * 3.0, lapiz, 0.5, true)
		# La brújula y la escala, centradas entre el canal y el borde del plano; la brújula un poco más abajo
		# (no pisa la cinta «a la carretera»)
		var canal_r: float = float(mapa.get("canal", [610, 660])[1])
		var mx := (canal_r + 790.0) / 2.0
		_rosa(_p(Vector2(mx, 168)), fm)
		_escala(_p(Vector2(mx, 236)), f)
		# la cartela del plano, a mano, en el aire de abajo
		var abajo := _p(Vector2(400, 690))
		var titulo := tr("Villa Las Golondrinas — plano de reparto, Ruta 14")
		var wt := fm.get_string_size(titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(fm, Vector2(abajo.x - wt / 2.0, abajo.y + 24.0), titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(TINTA.r, TINTA.g, TINTA.b, 0.8))
		draw_line(Vector2(abajo.x - wt / 2.0, abajo.y + 27.0), Vector2(abajo.x + wt / 2.0, abajo.y + 26.5), Color(TINTA.r, TINTA.g, TINTA.b, 0.4), 0.7)


## «Es esta» (cuando se llega desde la libreta o la guía). (Esteban: el círculo rojo que late no gustaba; y
## nada de luz en círculos): un círculo a LÁPIZ ROJO que se traza a mano alrededor de la casa, un poco torcido y
## pasándose al cerrar, como quien marca un plano; queda un rato y se borra solo.
class Aro extends Control:
	const TRAZA := 0.75     # lo que tarda en dibujarse la vuelta
	const QUEDA := 2.6
	const VA := 0.9
	var t := 0.0
	var semilla := 0.0

	func _ready() -> void:
		semilla = randf() * 10.0
		Audio.play("lapiz", -9.0, 0.05)   # (A-10) el lápiz que rodea la casa

	func _process(d: float) -> void:
		t += d
		queue_redraw()
		if t > TRAZA + QUEDA + VA:
			queue_free()

	func _draw() -> void:
		# (A-10) UN solo trazo, como el de alguien que encierra la casa con un lápiz rojo: una vuelta continua (se pasa
		# un poquito al cerrar), apretando más al medio y soltando al final. Se queda un rato y se desvanece.
		var c := size / 2.0
		var alfa := 1.0 - clampf((t - TRAZA - QUEDA) / VA, 0.0, 1.0)
		var hecho := clampf(t / TRAZA, 0.0, 1.0)
		hecho = 1.0 - pow(1.0 - hecho, 2.0)
		if hecho <= 0.0:
			return
		var vuelta := TAU * 1.1 * hecho
		var n := maxi(int(64 * hecho), 2)
		# una sola polilínea continua (sin segmentos sueltos que se solapen y se vean como cuentas): la presión del lápiz
		# va en el color de cada punto, y el grano es un segundo hilo finísimo, apenas corrido, de intensidad irregular
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var grano_pts := PackedVector2Array()
		var grano_cols := PackedColorArray()
		var rojo := Color(0.72, 0.13, 0.11)
		for k in n + 1:
			var f := float(k) / n
			var a := -2.2 + vuelta * f
			var r := 1.0 + 0.06 * sin(a * 2.0 + semilla) + 0.03 * sin(a * 5.0 + semilla * 2.0) + 0.07 * f
			var p := c + Vector2(cos(a) * size.x * 0.44, sin(a) * size.y * 0.40) * r
			var presion := 0.55 + 0.45 * sin(PI * f)
			pts.append(p)
			cols.append(Color(rojo, 0.82 * presion * alfa))
			grano_pts.append(p + Vector2(sin(f * 61.0 + semilla), cos(f * 47.0 + semilla)) * 0.35)
			var ruido := 0.5 + 0.5 * sin(f * 173.0 + semilla * 3.0) * sin(f * 89.0 + semilla)
			grano_cols.append(Color(rojo.darkened(0.15), 0.5 * presion * ruido * alfa))
		draw_polyline_colors(pts, cols, 1.1, true)
		draw_polyline_colors(grano_pts, grano_cols, 0.7, true)


## La chincheta roja: cabeza brillante y aguja con su sombra.
## La chinche de oficina pintada (art/objetos/chinche.png; antes una bolita roja pixelada). La punta
## queda abajo al centro del cuerpo, en (5, 14) de este control.
const MadrugadaAlmacen := preload("res://scenes/paneles/madrugada_almacen.gd")


class Chincheta extends Control:
	func _draw() -> void:
		MadrugadaAlmacen.Papelito.dibujar_chinche(self, Vector2(5.0, 14.0), 0.0, 0.0, 0.9)


var _fondo: Pergamino


func _init() -> void:
	_fondo = Pergamino.new()
	_fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fondo)


func _ready() -> void:
	var tam := size if size.x > 10.0 else Vector2(272, 275)
	S = minf((tam.x - MARGEN * 2.0) / MUNDO.size.x, (tam.y - ABAJO - MARGEN * 2.0) / MUNDO.size.y)
	ORIGEN = Vector2((tam.x - MUNDO.size.x * S) / 2.0, MARGEN) - MUNDO.position * S
	_fondo.marco = Rect2(_p(MUNDO.position), MUNDO.size * S)
	var plano := Plano.new()
	plano.panel = self
	plano.noche = Juego.noche
	plano.mapa = Datos.barrio.get("mapa", {})
	for c in _red_de_calles():
		if int(c.get("noche_desde", 1)) > Juego.noche:
			plano.bocetos.append(c)
		else:
			plano.calles.append(c)
	_calles = _red_de_calles()
	for l in Datos.lugares().values():   # todas, también las que aún no son de esta noche (se ven como fondo)
		plano.casas.append(_anclado(l))
		if int(l.get("noche_desde", 1)) > Juego.noche:
			plano.dormidas.append(_anclado(l))
	plano.size = tam
	plano.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plano)
	for l in Datos.lugares_visibles(Juego.noche):
		_casa(l)

	_alfil = Chincheta.new()
	_alfil.size = Vector2(10, 15)
	_alfil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_alfil)

	_estado = Label.new()
	_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Estilo.poner_fuente(_estado, Estilo.F_ELISEO, 11)
	_estado.add_theme_color_override("font_color", Color("4a3818"))
	_estado.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_estado)
	_estado.position = Vector2(6, tam.y - 17.0)
	_estado.size = Vector2(tam.x - 70.0, 15)
	_btn_libreta = Button.new()
	_btn_libreta.text = tr("→ LIBRETA")
	_btn_libreta.tooltip_text = tr("Abrir la página de esta casa en la libreta de Eliseo")
	_btn_libreta.focus_mode = Control.FOCUS_NONE
	_btn_libreta.clip_text = true
	for e in ["normal", "hover", "pressed"]:   # una etiqueta de cartón chica (sin los márgenes del tema)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("e2d3a8") if e != "hover" else Color("efe3c6")
		sb.border_color = TINTA
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(2)
		sb.set_content_margin_all(1)
		_btn_libreta.add_theme_stylebox_override(e, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		_btn_libreta.add_theme_color_override(c, TINTA)
	Estilo.poner_fuente(_btn_libreta, Estilo.F_MAQUINA, 7)
	_btn_libreta.visible = false
	_btn_libreta.pressed.connect(func(): ver_en_libreta.emit(_tocada))
	add_child(_btn_libreta)
	_btn_libreta.position = Vector2(tam.x - 64.0, tam.y - 16.0)
	_btn_libreta.size = Vector2(58, 13)
	_estado.autowrap_mode = TextServer.AUTOWRAP_OFF
	_estado.clip_text = true
	_actualizar()


## Clic en una casa: clava el alfiler del sobre que está en la mesa (otro clic lo quita).
func _clic_casa(lugar_id: String) -> void:
	_tocar(lugar_id)
	var gallo := "gallo_%d" % Juego.noche
	if lugar_id == "aro_6" and not Juego.secretos_llamados.has(gallo):   # (E4) la regla 2 de Eliseo: el gallo del 6
		Juego.secretos_llamados[gallo] = true
		Audio.play("gallo", -9.0, 0.04)
	var carta := Juego.carta_activa()
	if carta == "":
		_actualizar(tr("Toma un sobre de la bandeja de rezago para poder clavar el alfiler."))
		return
	if not Datos.lugar(lugar_id).get("destino", true) and not Juego.acepta_lugar(carta, lugar_id):
		_actualizar(tr("Ahí no se entrega: es la oficina."))
		return
	var queda := Juego.clavar_alfiler(carta, lugar_id)
	SessionLog.log_event("ALFILER", "%s · %s" % [carta, queda if queda != "" else "quitado de " + lugar_id])
	_actualizar()


## Coloca el alfiler en la casa del sobre en la mesa (cae con un rebote si es nuevo) y escribe el
## estado en la columna izquierda.
func _actualizar(mensaje: String = "") -> void:
	var carta := Juego.carta_activa()
	var lugar := Juego.alfiler_de(carta) if carta != "" else ""
	_alfil.visible = lugar != "" and _botones.has(lugar)
	if _alfil.visible:
		var b: Button = _botones[lugar]
		var destino := b.position + Vector2(b.size.x / 2.0 - 5.0, -10.0)
		if lugar != _ultimo_lugar and is_inside_tree():
			_alfil.position = destino + Vector2(0, -22)
			_alfil.modulate.a = 0.0
			var tw := create_tween()
			tw.tween_property(_alfil, "modulate:a", 1.0, 0.08)
			tw.parallel().tween_property(_alfil, "position", destino, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		else:
			_alfil.position = destino
	_ultimo_lugar = lugar
	if mensaje != "":
		_estado.text = mensaje
	elif carta == "":
		_estado.text = tr("(no hay sobre en la mesa)")
	elif lugar == "":
		_estado.text = tr("Haz clic en una casa para clavar el alfiler.")
	else:
		_estado.text = tr("Alfiler en %s · otro clic lo quita") % Datos.direccion(lugar)


## La última casa tocada: si Eliseo la tiene anotada, aparece "→ LIBRETA".
func _tocar(lugar_id: String) -> void:
	_tocada = lugar_id
	if _btn_libreta:
		_btn_libreta.visible = Datos.libreta.has(lugar_id) and int(Datos.libreta[lugar_id].get("noche_desde", 1)) <= Juego.noche


## La casa queda elegida (para «→ LIBRETA» y el clavado) sin dibujar nada todavía.
func preseleccionar(lugar_id: String) -> void:
	if _botones.has(lugar_id):
		_tocar(lugar_id)


## Señala una casa con un aro que late (se llega desde la libreta o la guía). No clava nada.
func resaltar(lugar_id: String) -> void:
	if not _botones.has(lugar_id):
		_actualizar(tr("Esa dirección ya no está en el plano."))
		return
	_tocar(lugar_id)
	var b: Button = _botones[lugar_id]
	for otro in get_children():   # un solo círculo a la vez
		if otro is Aro:
			otro.queue_free()
	var aro := Aro.new()
	aro.size = Vector2(maxf(b.size.x, 20.0) * 2.0, maxf(b.size.y, 18.0) * 2.0)
	aro.position = b.position + b.size / 2.0 - aro.size / 2.0
	aro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(aro)
	_actualizar(tr("%s · clic: clavar") % Datos.direccion(lugar_id))


func _p(v: Vector2) -> Vector2:
	return ORIGEN + v * S


func _casa(l: Dictionary) -> void:
	var sector: Dictionary = _sector_de(l)
	var col := Color(sector.get("color", "#888888"))
	var b := BotonObjeto.new()
	b.tipo = "casa"
	b.tinte = Color(str(l["tinte"])) if l.has("tinte") else col   # (18-oct) «la casa verde» de Tito se ve verde en el plano
	b.simbolo = str(sector.get("simbolo", ""))
	var nombre := str(l.get("nombre", ""))
	b.icono = str(l.get("icono", "toldo" if l.get("tipo", "casa") == "local" else ""))   # panadería, iglesia, SE VENDE…
	b.text = str(l["numero"])
	b.position = _p(_anclado(l)) - _tam_de(l) / 2.0
	# Las casas particulares no muestran nombre: eso lo dice la libreta.
	var tip: String = Datos.direccion(l["id"])
	if l.get("tipo", "casa") != "casa":
		tip += "\n" + nombre
	b.tooltip_text = tip
	b.pressed.connect(_clic_casa.bind(l["id"]))
	add_child(b)
	b.size = _tam_de(l)   # fuera del árbol el tema aún no aplica los overrides y el mínimo queda en 36x31
	_botones[l["id"]] = b


## Con el hilo rojo: la casa bajo este punto (global), o "".
func casa_en(g: Vector2) -> String:
	for id in _botones:
		var b: Control = _botones[id]
		if is_instance_valid(b) and b.is_visible_in_tree() and b.get_global_rect().has_point(g):
			return str(id)
	return ""


## Con el hilo rojo: el centro (global) de una casa, donde se ata el hilo.
func centro_casa(id: String) -> Vector2:
	var b: Control = _botones.get(id)
	return b.get_global_rect().get_center() if b and is_instance_valid(b) else Vector2.ZERO


func _sector_de(l: Dictionary) -> Dictionary:
	var calle: Dictionary = Datos.barrio.get("_calles", {}).get(l["calle"], {})
	for s in Datos.barrio.get("sectores", []):
		if s["id"] == calle.get("sector", ""):
			return s
	return {}


## Las calles del plano, desde barrio.json → "mapa" → "calles": eje (a, b) en el espacio del barrio, con el nombre de
## esta noche (Los Castaños se llama Eliseo Fuentes desde la noche 3, Circular N° 63/96) y el sector resuelto.
func _red_de_calles() -> Array:
	var sec := {}
	for s in Datos.barrio.get("sectores", []):
		sec[s["id"]] = s
	var out: Array = []
	for c in Datos.barrio.get("mapa", {}).get("calles", []):
		var r: Dictionary = c.duplicate()
		r["a"] = Vector2(c["a"][0], c["a"][1])
		r["b"] = Vector2(c["b"][0], c["b"][1])
		if Juego.noche >= 3 and c.has("nombre_desde_3"):
			r["nombre"] = c["nombre_desde_3"]
		r["sector_dic"] = sec.get(str(c.get("sector", "")), {})
		out.append(r)
	return out


## Lo que mide en pantalla el dibujo de un lugar (la iglesia es más grande).
func _tam_de(l: Dictionary) -> Vector2:
	return IGLESIA if str(l.get("icono", "")) == "iglesia" else CASA


## El centro (espacio del barrio) de una casa de la historia: a lo largo de su calle, donde dice su `pos`; de
## costado, apoyada en la vereda del lado que dice su `pos` (así nunca pisa la calzada).
func _anclado(l: Dictionary) -> Vector2:
	var q := Vector2(l["pos"][0], l["pos"][1])
	var calles: Array = _calles if not _calles.is_empty() else _red_de_calles()
	var vereda := float(Datos.barrio.get("mapa", {}).get("vereda", 7))
	for c in calles:
		if str(c.get("calle", "")) != str(l.get("calle", "")):
			continue
		var a: Vector2 = c["a"]
		var b: Vector2 = c["b"]
		var borde := float(c["ancho"]) / 2.0 + vereda + 1.0
		if absf(b.x - a.x) >= absf(b.y - a.y):   # calle horizontal: la casa al norte o al sur de su vereda
			var lado := -1.0 if q.y < a.y else 1.0
			return Vector2(q.x, a.y + lado * (borde + _tam_de(l).y / 2.0 / S))
		var lado_x := -1.0 if q.x < a.x else 1.0
		return Vector2(a.x + lado_x * (borde + _tam_de(l).x / 2.0 / S), q.y)
	return q
