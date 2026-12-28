extends Control
## EL CAJÓN POR CALLE del saco (Esteban: «que se vea como el de PARA ENVIAR, con su ángulo y la misma
## mecánica al pasar el cursor»). Es el mismo cajón archivador visto desde arriba, con los sobres DE PIE que
## giran sobre su borde de abajo (`CajonSalida.SobreCajon`: el mismo dibujo en perspectiva y los mismos resortes),
## partido por calles: cada calle tiene sus sobres viejos de relleno, los de esta noche delante y, al frente, su
## separador de cartón con la pestaña (color, símbolo, tecla, letra y el nombre de la calle).
## El que se reparte llega volando en la pose de entrada y baja a su ranura.
## (Esteban: «demasiado largo, y levantar un sobre aquí no sirve de nada»): el cajón mide lo que
## necesitan sus calles (`alto_para`), y los sobres ya no se enderezan al pasar el cursor: en PARA ENVIAR eso
## sirve para recuperar un sobre; aquí lo repartido ya está repartido.

const CajonSalida := preload("res://scenes/componentes/cajon_salida.gd")
const SobreVisual := preload("res://scenes/componentes/sobre_visual.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const Estilo := preload("res://scenes/componentes/estilo.gd")

const POR_CALLE := 34.0               # lo mínimo que ocupa cada calle, de atrás hacia adelante
const POR_CALLE_MAX := 44.0           # y lo máximo, si cabe (tester: «los espacios eran muy juntos»)
const PEGA := 6.0                     # la calle abierta no suelta el sobre hasta que el puntero se aleja esto
const HOLGURA_X := 14.0               # se puede soltar un poco a los lados del cajón
const ALTO_FRENTE := 26.0             # el frente del cajón (madera, portaetiquetas y manilla)
const ARRIBA := 22.0                  # dónde empieza la primera calle
const W := 89.0                       # el ancho de un sobre de pie
const PROP := 0.69                    # alto / ancho de un sobre
const ACHATADO := 0.54
# (21-oct) Las cuatro carpetas se reparten por todo el cajón. Los sobres de cada calle suben unos 6 px sobre la carpeta de
# atrás (solapamiento sutil) y cada carpeta lleva una inclinación mínima propia.
const ALTO_SOBRE := 0.58
const LEER := 1.1
const ADELANTE := 0.34
const ATRAS := 0.42
const ENTRA_ALZA := -28.0
const RELLENO := 4                    # sobres viejos por calle
const F_MANO_PASTA := "res://art/fonts/kalam.ttf"   # la letra a mano de la oficina (la misma de los recados de Tito)
const CORTOS := {"A": "Golondrinas", "B": "Castaños", "C": "Aromos", "D": "Plaza", "E": "El Canal"}   # i18n
const PAPELES := ["ebe2c8", "e8e8e2", "d9c79c", "efe6cf", "dfe3e8", "e6dcc0", "f1eee6", "d0b483"]

var sectores: Array = []
var piezas: Control                   # todo lo que está de pie, de atrás hacia adelante
var _frente: Control
var _lados: Control           # los cantos y las paredes: van ENCIMA de las piezas, que quedan metidas en ellas
var _seps: Array = []


## Un sobre de esta noche, de pie en su calle (el de PARA ENVIAR, con su ancho y su centro propios).
class Sobre extends CajonSalida.SobreCajon:
	var cx := 0.0
	var w := 94.0
	var calle := ""
	var extra := 0.0                  # cuánto se inclina de más cuando su calle se abre

	func _draw() -> void:
		var tex: Texture2D = vp.get_texture() if vp else null
		if tex == null:
			return
		var base := Vector2(cx + dx, fondo + _alza)
		var al := _alto + extra
		var filas := CajonSalida.SobreCajon.filas_plano(base, w * _ancho, w * PROP * maxf(al, 0.05) * _ancho, al, giro, _luz, modulate.a)
		CajonSalida.SobreCajon.sombra_sobre_el_de_atras(self, filas, al)
		for i in CajonSalida.FILAS:
			var f0: Array = filas[i]
			var f1: Array = filas[i + 1]
			var v0 := 1.0 - float(f0[2])
			var v1 := 1.0 - float(f1[2])
			draw_polygon(PackedVector2Array([f0[0], f0[1], f1[1], f1[0]]),
				PackedColorArray([f0[3], f0[3], f1[3], f1[3]]),
				PackedVector2Array([Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1)]), tex)
		CajonSalida.SobreCajon.filo_de_arriba(self, filas, modulate.a)


## Lo que está de pie y no se mueve: un sobre viejo de relleno, o el separador de cartón de una calle.
class Pieza extends Control:
	var tipo := "relleno"
	var cx := 0.0
	var w := 94.0
	var fondo := 0.0
	var alto := 0.54
	var giro := 0.0
	var papel := Color.WHITE
	var detalle := 0                  # relleno: 0 renglones, 1 ventanita, 2 correo aéreo, 3 estampilla
	var sector: Dictionary = {}
	var numero := 1
	var pestana := 0.0                # dónde va la pestaña (0..1 del ancho)
	var extra := 0.0                  # cuánto se inclina de más (negativo: hacia quien mira) cuando su calle se abre

	func _draw() -> void:
		var al := alto + extra
		var hh := w * PROP * al * (0.62 if tipo == "separador" else 1.0)
		var filas := CajonSalida.SobreCajon.filas_plano(Vector2(cx, fondo), w, hh, al, giro, 0.92 if tipo == "relleno" else 1.0, 1.0)
		var col := papel
		CajonSalida.SobreCajon.sombra_sobre_el_de_atras(self, filas, al, 0.3)
		for k in CajonSalida.FILAS:
			var f0: Array = filas[k]
			var f1: Array = filas[k + 1]
			var c0: Color = col * f0[3]
			var c1: Color = col * f1[3]
			c0.a = 1.0
			c1.a = 1.0
			draw_polygon(PackedVector2Array([f0[0], f0[1], f1[1], f1[0]]), PackedColorArray([c0, c0, c1, c1]))
		var t0: Array = filas[0]
		var t2: Array = filas[2]
		var izq: Vector2 = t0[0]
		var der: Vector2 = t0[1]
		if tipo == "relleno":
			match detalle:
				1:   # la ventanita de una cuenta
					var a: Vector2 = izq.lerp(t2[0], 0.9) + (der - izq) * 0.1
					draw_rect(Rect2(a, Vector2((der - izq).length() * 0.32, 2.2)), Color(0.88, 0.9, 0.93, 0.55))
				2:   # el ribete de correo aéreo
					var largo := (der - izq).length()
					for m in int(largo / 5.0):
						var p0 := izq.lerp(der, m * 5.0 / largo)
						draw_line(p0 + Vector2(0, 1), p0 + Vector2(2.5, 1), Color("b33a3a") if m % 2 == 0 else Color("2f4f93"), 1.4)
				3:   # la estampilla que asoma en la esquina
					draw_rect(Rect2(der + Vector2(-9, 1.5), Vector2(6, 5)), Color("b8575a").lerp(papel, 0.2))
				_:
					var y0: Vector2 = izq.lerp(t2[0], 0.6) + Vector2(8, 0)
					draw_line(y0, y0 + (der - izq) * 0.4, Color(0.2, 0.22, 0.3, 0.4), 0.8)
			CajonSalida.SobreCajon.filo_de_arriba(self, filas, 1.0)
			return
		# el separador (Esteban: «que sea más fácil archivar un sobre en su calle»): lo que se busca al archivar
		# es el NOMBRE de la calle, así que va EN LA PESTAÑA, grande, en la parte que asoma (antes la pestaña decía
		# «1·A» y el nombre quedaba abajo, tapado por los sobres). La pestaña es una franja de cartón de su color, con su
		# símbolo (para quien no distingue colores), el nombre y, chico al final, la tecla. Pestañas alternadas a un lado
		# y al otro, como en un fichero.
		var c := Color(str(sector.get("color", "#888888")))
		var largo_t := (der - izq).length()
		var dir := (der - izq).normalized()
		var arriba := dir.orthogonal() * -1.0
		if arriba.y > 0.0:
			arriba = -arriba
		var f: Font = Estilo.fuente(Estilo.F_UI_NEGRITA)
		var nombre := tr(str(CORTOS.get(str(sector.get("id", "")), sector.get("nombre", ""))))
		var tam_t := 8
		# (playtest 15-oct M-4: «el cambio de nombre está en la libreta pero no en los archivadores»): desde la noche en
		# que la calle cambia de nombre, alguien de la oficina tachó el viejo en la pestaña y escribió el nuevo a mano
		var nuevo := _nombre_nuevo(str(sector.get("id", "")))
		var fn: Font = Estilo.fuente(F_MANO_PASTA)
		var w_nombre := f.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_t).x if f else 50.0
		var w_nuevo := (fn.get_string_size(nuevo, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 6.0) if (fn and nuevo != "") else 0.0
		var tw := minf(largo_t * 0.86, w_nombre + w_nuevo + 30.0)
		var margen := METE + 2.0   # (los extremos entran en las paredes: la pestaña queda en lo que se ve)
		var p := izq + dir * (margen + (0.0 if numero % 2 == 1 else 1.0) * maxf(largo_t - 2.0 * margen - tw, 0.0))
		var alto_t := 11.5
		var esq := 2.0
		var tab := PackedVector2Array([p, p + arriba * (alto_t - esq) + dir * 0.6, p + arriba * alto_t + dir * esq,
			p + arriba * alto_t + dir * (tw - esq), p + arriba * (alto_t - esq) + dir * (tw - 0.6), p + dir * tw])
		var sh := PackedVector2Array()
		for q in tab:
			sh.append(q + Vector2(0.8, 0.6))
		draw_colored_polygon(sh, Color(0, 0, 0, 0.25))
		draw_colored_polygon(tab, c.lerp(Color("e9dcb8"), 0.55))   # la cartulina, teñida de su color
		draw_colored_polygon(PackedVector2Array([p, p + arriba * (alto_t - esq) + dir * 0.6, p + arriba * alto_t + dir * esq,
			p + arriba * alto_t + dir * 13.0, p + dir * 13.0]), c)   # la punta de color con el símbolo
		draw_line(p + arriba * (alto_t - 0.6) + dir * esq, p + arriba * (alto_t - 0.6) + dir * (tw - esq), Color(1, 0.97, 0.88, 0.5), 0.7)
		_simbolo(str(sector.get("simbolo", "")), p + arriba * (alto_t * 0.5) + dir * 6.5, 3.0, Color(1, 1, 1, 0.95))
		if f:
			draw_set_transform(p + dir * 15.0, dir.angle(), Vector2.ONE)
			if nuevo == "":
				Dibujo.texto_centrado(self, f, nombre, Rect2(0, -alto_t, tw - 26.0, alto_t), tam_t, Color(0.16, 0.1, 0.04))
			else:
				Dibujo.texto_centrado(self, f, nombre, Rect2(0, -alto_t, w_nombre + 2.0, alto_t), tam_t, Color(0.16, 0.1, 0.04, 0.6))
				draw_line(Vector2(-0.5, -alto_t * 0.5 + 0.4), Vector2(w_nombre + 2.5, -alto_t * 0.5 - 0.3), Color(0.72, 0.14, 0.12, 0.85), 0.9, true)   # tachado
				# a mano; si no cabe en la pestaña, más chico (como quien escribe en un espacio chico)
				var cabe := tw - 26.0 - (w_nombre + 6.0)
				var tam_n := 9
				while tam_n > 5 and fn.get_string_size(nuevo, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_n).x > cabe:
					tam_n -= 1
				draw_string(fn, Vector2(w_nombre + 6.0, -2.6), nuevo, HORIZONTAL_ALIGNMENT_LEFT, cabe, tam_n, Color("1e3a8c"))
			var fu := Estilo.fuente(Estilo.F_UI)
			Dibujo.texto_centrado(self, fu, str(numero), Rect2(tw - 26.0, -alto_t, 10.0, alto_t), 6, Color(0.16, 0.1, 0.04, 0.55))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		CajonSalida.SobreCajon.filo_de_arriba(self, filas, 1.0)

	## El nombre nuevo de la calle de ese sector, abreviado («E. Fuentes»), si ya cambió esta noche o antes; si no, "".
	func _nombre_nuevo(sector_id: String) -> String:
		for ca in Datos.barrio.get("calles", []):
			if str(ca.get("sector", "")) == sector_id and ca.has("renombrada_noche") and Juego.noche >= int(ca["renombrada_noche"]):
				var partes := str(ca.get("alias", [""])[0]).trim_prefix("Calle ").split(" ", false)
				if partes.size() > 1:
					return "%s. %s" % [partes[0].substr(0, 1), " ".join(partes.slice(1))]
				return " ".join(partes)
		return ""

	func _simbolo(cual: String, c: Vector2, r: float, col: Color) -> void:
		match cual:
			"circulo":
				draw_circle(c, r, col)
			"triangulo":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, r * 0.8), c + Vector2(-r, r * 0.8)]), col)
			"cuadrado":
				draw_rect(Rect2(c - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), col)
			"rombo":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)
			"estrella":
				var pts := PackedVector2Array()
				for k in 10:
					var a := -PI / 2.0 + k * PI / 5.0
					pts.append(c + Vector2.from_angle(a) * (r if k % 2 == 0 else r * 0.45))
				draw_colored_polygon(pts, col)


## El alto del cajón para n calles: cada calle lo más alta que quepa en `disponible` (entre POR_CALLE y POR_CALLE_MAX).
static func alto_para(n: int, disponible := 0.0) -> float:
	var por := clampf((disponible - ARRIBA - ALTO_FRENTE) / maxf(n, 1), POR_CALLE, POR_CALLE_MAX)
	return ARRIBA + n * por + ALTO_FRENTE


## Desde aquí para abajo, el frente del cajón (local).
func _fy() -> float:
	return size.y - ALTO_FRENTE


func _init(secs: Array) -> void:
	sectores = secs
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	piezas = Control.new()
	piezas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(piezas)
	_lados = Control.new()
	_lados.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lados.draw.connect(_dibujar_lados)
	add_child(_lados)
	_frente = Control.new()
	_frente.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frente.draw.connect(_dibujar_frente)
	add_child(_frente)


func _ready() -> void:
	piezas.size = size
	_lados.size = size
	_frente.size = size
	get_window().size_changed.connect(_al_cambiar_ventana)
	Juego.noche_iniciada.connect(_al_empezar_noche)   # (las pestañas cambian: la calle que se renombra)
	# el relleno y los separadores de cada calle
	for idx in sectores.size():
		var s: Dictionary = sectores[idx]
		var y1 := _fondo_calle(idx)
		var azar := RandomNumberGenerator.new()
		azar.seed = 5100 + idx * 13
		for j in RELLENO:
			var r := Pieza.new()
			r.tipo = "relleno"
			r.cx = size.x / 2.0 + azar.randf_range(-3.0, 3.0)
			r.w = W * azar.randf_range(0.94, 1.03) * _esc(y1 - 13.0)
			r.fondo = y1 - 13.0 + j * 1.8
			r.alto = ALTO_SOBRE + azar.randf_range(-0.03, 0.03)
			r.giro = azar.randf_range(-0.02, 0.02)
			r.papel = Color(str(PAPELES[azar.randi() % PAPELES.size()]))
			r.detalle = azar.randi() % 4
			_poner(r)
		var sep := Pieza.new()
		sep.tipo = "separador"
		sep.cx = size.x / 2.0
		# (el borde de arriba de un separador, en perspectiva, es ANCHO_ARRIBA veces más ancho que su `w`: el que se
		# mide contra la pared es ese, a la altura a la que está)
		sep.w = (size.x - 2.0 * _pared_x(y1 - 20.0) + 2.0 * METE) / ANCHO_ARRIBA
		sep.fondo = y1
		sep.papel = Color("b8996a").lerp(Color(str(s.get("color", "#888888"))), 0.16)
		sep.sector = s
		sep.numero = idx + 1
		sep.pestana = float(idx % 3) / 2.0
		sep.giro = azar.randf_range(-0.01, 0.01)
		sep.alto = 0.5 + azar.randf_range(-0.02, 0.02)
		_poner(sep)
		_seps.append(sep)


## Dónde apoya la carpeta de la calle idx (su borde de abajo): de atrás (A) hacia adelante, repartidas por todo el cajón.
func _fondo_calle(idx: int) -> float:
	var alto := (_fy() - ARRIBA) / maxf(sectores.size(), 1)
	return ARRIBA + (idx + 1) * alto - 2.0


func _indice(id: String) -> int:
	for i in sectores.size():
		if str(sectores[i]["id"]) == id:
			return i
	return 0


## La franja de una calle (local): donde se suelta el sobre y donde se mira. Las franjas reparten todo el cajón de atrás
## hacia adelante y terminan en el borde de abajo de su carpeta, tal como está AHORA (con la calle abierta, la suya
## crece con el hueco): se mueve con las carpetas.
func rect_seccion(id: String) -> Rect2:
	return _banda(_indice(id))


func _banda(idx: int) -> Rect2:
	var n := sectores.size()
	var abajo := _fondo_calle(idx) + 3.0
	var arriba := ARRIBA - 6.0
	if _seps.size() == n:
		abajo = float(_seps[idx].fondo) + 3.0
		if idx > 0:
			arriba = float(_seps[idx - 1].fondo) + 1.0
	elif idx > 0:
		arriba = _fondo_calle(idx - 1) + 1.0
	return Rect2(6.0, arriba, size.x - 12.0, maxf(abajo - arriba, 8.0))


func seccion_en(p: Vector2) -> String:
	if _abierta != "" and _banda(_indice(_abierta)).grow_individual(HOLGURA_X, PEGA, HOLGURA_X, PEGA).has_point(p):
		return _abierta   # la que ya está abierta se mantiene: no salta a la vecina por un pelo
	for s in sectores:
		if _banda(_indice(str(s["id"]))).grow_individual(HOLGURA_X, 0, HOLGURA_X, 0).has_point(p):
			return str(s["id"])
	return ""


## Los de esta noche en una calle, de atrás hacia adelante.
func _de_la_calle(id: String) -> Array:
	return piezas.get_children().filter(func(n): return n is Sobre and n.calle == id)


## Dónde apoya el próximo sobre que llegue a esta calle.
func _fondo_nuevo(id: String) -> float:
	var y1 := _fondo_calle(_indice(id))
	var n := _de_la_calle(id).size()
	return y1 - 6.0 + minf(n * 1.1, 4.5)


func ancho_llegada() -> float:
	return W * LEER


## Dónde aterriza (en global) el centro del sobre que llega a esta calle, en su pose de entrada.
func llegada(id: String) -> Vector2:
	var fondo := _fondo_nuevo(id)
	return get_global_transform() * Vector2(size.x / 2.0, fondo + ENTRA_ALZA - W * PROP * LEER / 2.0)


## Llega un sobre a su calle: se para desde la pose de entrada y baja a su ranura. `vestir` lo viste.
func _al_cambiar_ventana() -> void:
	var k := CajonSalida.resolucion_sobre()
	for s in piezas.get_children():
		if s is Sobre and not is_equal_approx(s.k, k):
			s.k = k
			s.vp.size = Vector2i(CajonSalida.ESCENARIO * k)
			s.vp.oversampling_override = k
			s.vis.scale = Vector2(k, k)
			s.vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func agregar(id: String, vestir: Callable) -> void:
	var s := Sobre.new()
	s.calle = id
	s.cx = size.x / 2.0
	s.w = W * _esc(_fondo_nuevo(id))
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.size = size
	var azar := RandomNumberGenerator.new()
	azar.seed = hash(id) + _de_la_calle(id).size() * 7
	s.dx = azar.randf_range(-2.5, 2.5)
	s.giro = azar.randf_range(-0.02, 0.02)
	s.inclina = azar.randf_range(-0.03, 0.03)
	s.fondo = _fondo_nuevo(id)
	s.objetivo["alto"] = ALTO_SOBRE
	s.vp = SubViewport.new()
	var k := CajonSalida.resolucion_sobre()   # (A-11) a la resolución de la ventana, no al doble fijo
	s.k = k
	s.vp.size = Vector2i(CajonSalida.ESCENARIO * k)
	s.vp.oversampling_override = k
	s.vp.transparent_bg = true
	s.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	s.add_child(s.vp)
	var v := SobreVisual.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size = CajonSalida.ESCENARIO
	vestir.call(v)
	v.rotation = 0.0
	v.pivot_offset = Vector2.ZERO
	v.scale = Vector2(k, k)
	v.sombra = false
	s.vis = v
	s.vp.add_child(v)
	_poner(s)
	s.pose(1.0, LEER, ENTRA_ALZA)


## Mete una pieza en su lugar de atrás hacia adelante (lo de más adelante se dibuja encima).
func _poner(n: Control) -> void:
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.size = size
	var fondo: float = n.fondo
	var i := piezas.get_child_count()
	for k in piezas.get_child_count():
		if float(piezas.get_child(k).fondo) > fondo:
			i = k
			break
	piezas.add_child(n)
	piezas.move_child(n, i)


## (Esteban: «al pasar el ratón, que se acomode el organizador para encajar el sobre que tengo en la mano»):
## con un sobre en la mano sobre una calle, esa calle se ABRE: su separador y todo lo de adelante se corren hacia
## adelante, lo de atrás se aprieta un poco hacia atrás, y sus propios sobres se echan atrás: queda el hueco donde
## entra. Al irse, todo vuelve a su lugar. Suave (resorte exponencial).
const ABRE_ADELANTE := 8.0     # (la apertura es LOCAL: solo la carpeta elegida y sus vecinas inmediatas se mueven)
const ABRE_VECINA := 5.0       # la calle de adelante acompaña
const ABRE_VECINA2 := 2.0      # y la siguiente, apenas
const INCLINA_SEP := -0.13     # la carpeta de la calle abierta se echa hacia quien mira (su borde de arriba baja)
const INCLINA_ATRAS := 0.06    # y la de atrás del hueco se endereza hacia el otro lado: se abren como una V
const INCLINA_CALLE := 0.0
const ANCHO_ARRIBA := 1.093  # lo que ensancha `filas_plano` el borde de arriba de un separador (alto 0.5)
const METE := 2.5            # cuánto se meten en la pared los extremos de un separador
const ABRE_ATRAS := 3.0
var _abierta := ""


## El archivador dura toda la partida y cada pestaña se dibuja una vez: al empezar la noche se repintan (desde la
## noche en que Los Castaños pasa a llamarse Eliseo Fuentes, la pestaña lleva la corrección a mano).
func _al_empezar_noche(_n: int) -> void:
	for p in piezas.get_children():
		p.queue_redraw()


func abrir_calle(id: String) -> void:
	if id != _abierta and id != "":
		Audio.play("papel_tap", -22.0, 0.15)
	_abierta = id


## A qué calle pertenece una pieza (por dónde apoya) y si es su separador.
func _calle_de(n: Control) -> int:
	if n is Pieza and n.tipo == "separador":
		return n.numero - 1
	var f0: float = n.get_meta("f0", n.fondo)
	for i in sectores.size():
		if f0 <= _fondo_calle(i) + 0.5:
			return i
	return sectores.size() - 1


func _process(d: float) -> void:
	var ai := _indice(_abierta) if _abierta != "" else -1
	var k := 1.0 - exp(-d * 14.0)
	for n in piezas.get_children():
		if n is Sobre:   # los recién llegados se asientan con su resorte
			n.avanzar(d)
		if not n.has_meta("f0"):
			n.set_meta("f0", n.fondo)
		var meta := 0.0
		var incl := 0.0
		if ai >= 0:
			var ci := _calle_de(n)
			var sep: bool = n is Pieza and n.tipo == "separador"
			if ci == ai:
				meta = ABRE_ADELANTE if sep else -ABRE_ATRAS
			elif ci == ai + 1:
				meta = ABRE_VECINA
			elif ci == ai + 2:
				meta = ABRE_VECINA2
			elif ci == ai - 1:
				meta = -ABRE_ATRAS * 0.5
			if ci == ai:
				incl = INCLINA_SEP if sep else INCLINA_CALLE
			elif sep and ci == ai - 1:
				incl = INCLINA_ATRAS
		var ex: float = n.extra
		if absf(ex - incl) > 0.002:
			n.extra = lerpf(ex, incl, k)
			n.queue_redraw()
		var off: float = n.get_meta("off", 0.0)
		if absf(off - meta) > 0.02:
			off = lerpf(off, meta, k)
			n.set_meta("off", off)
			n.fondo = float(n.get_meta("f0")) + off
			n.queue_redraw()
			_lados.queue_redraw()


## El cajón por dentro: las paredes en perspectiva y el fondo hundido (como el de PARA ENVIAR).
func _draw() -> void:
	var w := size.x
	Dibujo.caja(self, Rect2(3, 4, w, size.y), Color(0, 0, 0, 0.35), 4.0)
	var madera := Color(0.42, 0.27, 0.16)
	Dibujo.madera_pieza(self, Rect2(0, 0, w, _fy() + 4.0), madera, 4.0)
	var a0 := Vector2(10, 6)
	var a1 := Vector2(w - 10.0, 6)
	var b0 := Vector2(4, _fy())
	var b1 := Vector2(w - 4.0, _fy())
	var fa0 := a0 + Vector2(4, 6)
	var fa1 := a1 + Vector2(-4, 6)
	var fb0 := b0 + Vector2(7, 0)
	var fb1 := b1 + Vector2(-7, 0)
	draw_polygon(PackedVector2Array([fa0, fa1, fb1, fb0]), PackedColorArray([Color(0.2, 0.13, 0.08), Color(0.16, 0.1, 0.06), Color(0.3, 0.2, 0.12), Color(0.36, 0.24, 0.14)]))
	draw_colored_polygon(PackedVector2Array([a0, a1, fa1, fa0]), madera.darkened(0.3))
	draw_polyline(PackedVector2Array([a0, a1]), Color(1, 0.85, 0.6, 0.25), 1.0, true)
	var placa := Rect2(fa0.x + 10.0, 8.0, fa1.x - fa0.x - 20.0, 8.0)   # el compresor del fondo
	Dibujo.degradado_v(self, placa, Color("8d8f94"), Color("4d4f55"))
	Dibujo.tornillo(self, placa.get_center(), 1.5)


## Dónde está la unión de la pared izquierda con el fondo (x local) a la altura `y`: de atrás (14) a adelante (11).
func _pared_x(y: float) -> float:
	return lerpf(14.0, 11.0, clampf((y - 6.0) / maxf(_fy() - 6.0, 1.0), 0.0, 1.0))


## La escala de lo que está de pie a la altura `y`: 1 al frente, y un poco menos hacia el fondo, lo mismo que se cierran las
## paredes (perspectiva suave: lo de atrás se ve más chico).
func _esc(y: float) -> float:
	return (size.x - 2.0 * _pared_x(y)) / (size.x - 2.0 * 11.0)


## Un trozo de madera cuya veta corre a lo largo del cajón (vertical en pantalla), con un color por vértice.
func _madera_larga(pts: PackedVector2Array, cols: PackedColorArray, desde: float) -> void:
	var m := Estilo.madera()
	if m == null:
		_lados.draw_polygon(pts, cols)
		return
	var tam := m.get_size()
	var uv := PackedVector2Array()
	for q in pts:
		uv.append(Vector2(q.y + desde, q.x + desde * 0.5) / tam)   # la veta (horizontal en la foto) gira: sigue la profundidad
	_lados.draw_polygon(pts, cols, uv, m)


## Los cantos de madera y las paredes de adentro. El canto es la cara de arriba de cada lado (veta a lo largo); la pared es la
## cara de adentro, que se ve en perspectiva: de la boca (clara) a la unión con el fondo (oscura), y más clara hacia el frente.
func _dibujar_lados() -> void:
	var w := size.x
	var fy := _fy()
	var madera := Color(0.42, 0.27, 0.16)
	var a0 := Vector2(10, 6)
	var a1 := Vector2(w - 10.0, 6)
	var b0 := Vector2(4, fy)
	var b1 := Vector2(w - 4.0, fy)
	var fa0 := a0 + Vector2(4, 6)
	var fa1 := a1 + Vector2(-4, 6)
	var fb0 := b0 + Vector2(7, 0)
	var fb1 := b1 + Vector2(-7, 0)
	# los cantos (el mismo grosor a los dos lados)
	# (arriba siguen la esquina redondeada de la caja y abajo llegan hasta el frente: un solo canto, sin muescas)
	var izq := PackedVector2Array([Vector2(0.7, 4.0), Vector2(1.5, 1.9), Vector2(3.4, 0.8), a0, b0, Vector2(b0.x, fy + 4.0), Vector2(0.7, fy + 4.0)])
	var der := PackedVector2Array([Vector2(w - 3.4, 0.8), Vector2(w - 1.5, 1.9), Vector2(w - 0.7, 4.0), Vector2(w - 0.7, fy + 4.0), Vector2(b1.x, fy + 4.0), b1, a1])
	var cols_c := PackedColorArray()
	for q in izq:
		cols_c.append(madera)
	_madera_larga(izq, cols_c, 40.0)
	cols_c = PackedColorArray()
	for q in der:
		cols_c.append(madera)
	_madera_larga(der, cols_c, 120.0)
	_lados.draw_line(Vector2(0.7, 5.0), Vector2(0.7, fy), Color(1, 0.88, 0.65, 0.2), 0.8, true)   # la luz del canto: en su borde de afuera
	# la pared izquierda: a la sombra de la lámpara, con la unión al fondo oscura y la boca más clara
	# (la oscuridad se junta en la unión con el fondo: del canto a casi toda la pared el tono apenas cambia)
	var boca_atras := madera.darkened(0.2)
	var boca_frente := madera.darkened(0.06)
	var medio_atras := madera.darkened(0.3)
	var medio_frente := madera.darkened(0.16)
	var unio_atras := madera.darkened(0.7)
	var unio_frente := madera.darkened(0.5)
	var u := 0.62
	var p0 := a0.lerp(fa0, u)
	var q0 := b0.lerp(fb0, u)
	_madera_larga(PackedVector2Array([a0, p0, q0, b0]), PackedColorArray([boca_atras, medio_atras, medio_frente, boca_frente]), 200.0)
	_madera_larga(PackedVector2Array([p0, fa0, fb0, q0]), PackedColorArray([medio_atras, unio_atras, unio_frente, medio_frente]), 200.0)
	_lados.draw_colored_polygon(PackedVector2Array([a1, b1, fb1, fa1]), madera.darkened(0.55))
	# las uniones interiores: la pared con el fondo (a los dos lados) y el fondo con el frente. Van ENCIMA de las piezas,
	# que así quedan dentro del volumen del cajón (sin rendijas claras entre sus esquinas y la pared)
	var sombra := Color(0.03, 0.015, 0.0)
	var cero := Color(sombra, 0.0)
	_lados.draw_polygon(PackedVector2Array([fa0, fa0 + Vector2(4, 0), fb0 + Vector2(4, 0), fb0]), PackedColorArray([Color(sombra, 0.34), cero, cero, Color(sombra, 0.28)]))
	_lados.draw_polygon(PackedVector2Array([fa1, fb1, fb1 + Vector2(-4, 0), fa1 + Vector2(-4, 0)]), PackedColorArray([Color(sombra, 0.2), Color(sombra, 0.2), cero, cero]))
	_lados.draw_polygon(PackedVector2Array([Vector2(fb0.x, fy - 6.0), Vector2(fb1.x, fy - 6.0), Vector2(fb1.x, fy), Vector2(fb0.x, fy)]), PackedColorArray([cero, cero, Color(sombra, 0.3), Color(sombra, 0.3)]))
	# donde cada separador entra en las paredes: una sombra de contacto chica, bajo su borde
	for sp in _seps:
		var y: float = sp.fondo
		var xi := _pared_x(y)
		var cl := Color(0.04, 0.02, 0.0, 0.4)
		var c0 := Color(0.04, 0.02, 0.0, 0.0)
		_lados.draw_polygon(PackedVector2Array([Vector2(xi - 5.0, y - 1.0), Vector2(xi + 1.5, y - 1.0), Vector2(xi + 1.5, y + 3.0), Vector2(xi - 5.0, y + 3.0)]), PackedColorArray([c0, cl, c0, c0]))
		_lados.draw_polygon(PackedVector2Array([Vector2(w - xi + 5.0, y - 1.0), Vector2(w - xi - 1.5, y - 1.0), Vector2(w - xi - 1.5, y + 3.0), Vector2(w - xi + 5.0, y + 3.0)]), PackedColorArray([c0, cl, c0, c0]))


## El frente: madera, el portaetiquetas de bronce y la manilla de copa.
func _dibujar_frente() -> void:
	var w := size.x
	var r := Rect2(0, _fy(), w, ALTO_FRENTE)   # a ras de los cantos: el contorno no se quiebra
	Dibujo.madera_pieza(_frente, r, Color(0.5, 0.33, 0.2), 3.0)
	_frente.draw_line(Vector2(r.position.x + 3.0, r.position.y + 0.8), Vector2(r.end.x - 3.0, r.position.y + 0.8), Color(1, 0.88, 0.65, 0.35), 1.0)
	var porta := Rect2(w / 2.0 - 32.0, r.position.y + 4.0, 64.0, 12.0)
	Dibujo.portaetiqueta(_frente, porta, tr("POR CALLE"))
	var copa := Rect2(w / 2.0 - 12.0, porta.end.y + 2.0, 24.0, 6.0)
	_frente.draw_rect(Rect2(copa.position + Vector2(1, 2), copa.size), Color(0, 0, 0, 0.3))
	Dibujo.laton(_frente, copa, 3.0)
	_frente.draw_rect(Rect2(copa.position + Vector2(3, 1.2), Vector2(copa.size.x - 6.0, 2.2)), Color(0.12, 0.08, 0.03, 0.75))


## Una franja iluminada sobre la calle donde caería el sobre que se arrastra (la dibuja el saco encima).
func brillo(id: String) -> Rect2:
	return rect_seccion(id) if id != "" else Rect2()
