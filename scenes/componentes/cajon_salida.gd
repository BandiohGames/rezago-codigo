extends Control
## EL CAJÓN DE SALIDA (pedido de Esteban: "el típico cajón archivador visto desde arriba"): los sobres
## sellados van de pie, uno detrás de otro, en un cajón de madera con su placa de metal al fondo y, al frente,
## el portaetiquetas de bronce y la manilla. Clic en un sobre: vuelve a la mesa.
##
## La PERSPECTIVA: vistos desde arriba, los sobres de pie se ven achatados. Cada uno gira sobre su
## borde de abajo, que queda apoyado en el fondo del cajón:
##   · el que miras se ENDEREZA hacia ti (se ve más alto: se lee), apenas tirado hacia arriba;
##   · los de adelante se echan hacia adelante (muy achatados) y siguen dibujados encima: le tapan un poquito
##     de abajo, como en un cajón de verdad;
##   · los de atrás se echan hacia atrás (achatados y en sombra) y quedan escondidos tras el que miras.
## El frente del cajón tapa siempre la parte de abajo de los de más adelante.
## Cuál se mira: una línea invisible de tramos, uno por sobre, que coinciden con la franja que se ve de cada
## sobre en reposo (no con lo animado: así no parpadea).

signal recuperar(id: String)

const SobreVisual := preload("res://scenes/componentes/sobre_visual.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const Estilo := preload("res://scenes/componentes/estilo.gd")

const ESCENARIO := Vector2(216, 150)        # el tamaño en que se dibuja un sobre en la mesa
const SOBRE := Vector2(100, 69)              # el sobre derecho, de frente
const X0 := 23.0
const Y0 := 13.0                             # la placa de metal del fondo
const FONDO_ATRAS := 78.0                    # dónde apoya el sobre de más atrás (su borde de abajo)
const FONDO_ADELANTE := 113.0                # y el de más adelante (el frente del cajón le tapa 13 px)
const FRENTE_Y := 100.0                      # desde aquí para abajo, el frente del cajón
const ACHATADO := 0.54                       # de pie, visto desde arriba
const LEER := 1.12                           # enderezado hacia ti (y un poco más cerca)
const ADELANTE := 0.36                       # echado hacia adelante
const ATRAS := 0.4                           # echado hacia atrás

## Lo que pide el escritorio: ¿se puede tocar ahora? (sin ventanas abiertas encima)
var puede: Callable
var sobres: Control                          # los sobres (el escritorio los ve como `_salida_box`)
var _frente: Control
var _mirado := -1
var demo_raton := Vector2(-999, -999)       # pruebas y capturas: un ratón de mentira (local)
var _entrando := -1                          # el que está entrando: los demás le hacen lugar


## Un sobre de pie en el cajón, que gira sobre su borde de abajo. `text` lo leen las pruebas.
class SobreCajon extends Control:
	var id := ""
	var text := ""
	var vis: Control                 # el sobre dibujado (se pinta UNA vez en su `SubViewport`)
	var vp: SubViewport
	var k := 2.0                     # cuántos píxeles de verdad por cada uno de la mesa en su lienzo
	var fondo := 0.0                 # dónde apoya su borde de abajo (y local del cajón)
	var dx := 0.0                    # el desorden natural: corrido, ladeado y más o menos inclinado
	var giro := 0.0
	var inclina := 0.0
	var objetivo := {"alto": 0.54, "ancho": 1.0, "alza": 0.0, "luz": 1.0}
	var _alto := 0.54                # resortes: alto aparente (el giro hacia ti o hacia atrás), ancho, alza
	var _v_alto := 0.0
	var _ancho := 1.0
	var _v_ancho := 0.0
	var _alza := 0.0
	var _v_alza := 0.0
	var _luz := 1.0

	## Pone el sobre en una pose de golpe (sin velocidad): de ahí lo llevan sus resortes.
	func pose(alto: float, ancho: float, alza: float) -> void:
		_alto = alto
		_ancho = ancho
		_alza = alza
		_v_alto = 0.0
		_v_ancho = 0.0
		_v_alza = 0.0
		_luz = 1.04
		queue_redraw()

	## Un empujón (el golpe del sobre que acaba de caer): se mece hacia atrás y vuelve con sus resortes.
	func empujon(f: float) -> void:
		_v_alto -= f * 3.2
		_v_alza += f * 26.0
		queue_redraw()

	func reposo(a: float) -> void:
		_alto = a
		_v_alto = 0.0
		objetivo["alto"] = a
		avanzar(0.0)

	func avanzar(d: float) -> void:
		# un poco por debajo del amortiguamiento crítico: el gesto llega con un rebote chico y se asienta
		for _i in 3:   # subpasos fijos: con un cuadro largo no explota
			var h := d / 3.0
			_v_alto += ((float(objetivo["alto"]) + inclina - _alto) * 240.0 - _v_alto * 23.0) * h
			_v_ancho += ((float(objetivo["ancho"]) - _ancho) * 240.0 - _v_ancho * 23.0) * h
			_v_alza += ((float(objetivo["alza"]) - _alza) * 240.0 - _v_alza * 23.0) * h
			_alto += _v_alto * h
			_ancho += _v_ancho * h
			_alza += _v_alza * h
		_luz = lerpf(_luz, float(objetivo["luz"]), 1.0 - exp(-d * 10.0))
		queue_redraw()

	func _draw() -> void:
		var tex: Texture2D = vp.get_texture() if vp else null
		if tex == null:
			return
		var base := Vector2(X0 + SOBRE.x / 2.0 + dx, fondo + _alza)
		var filas := SobreCajon.filas_plano(base, SOBRE.x * _ancho, SOBRE.y * maxf(_alto, 0.05) * _ancho, _alto, giro, _luz, modulate.a)
		sombra_sobre_el_de_atras(self, filas, _alto)
		for i in FILAS:
			var f0: Array = filas[i]
			var f1: Array = filas[i + 1]
			var v0 := 1.0 - float(f0[2])
			var v1 := 1.0 - float(f1[2])
			draw_polygon(PackedVector2Array([f0[0], f0[1], f1[1], f1[0]]),
				PackedColorArray([f0[3], f0[3], f1[3], f1[3]]),
				PackedVector2Array([Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1)]), tex)
		filo_de_arriba(self, filas, modulate.a)


	## La geometría de un sobre de PIE en el cajón, visto desde arriba (Esteban: "no acostadas en el
	## fondo: paradas, apoyadas contra la pared del fondo"). Gira sobre su borde de abajo, que está hundido en el
	## cajón: el canto de arriba queda MÁS CERCA de ti que el de abajo, así que arriba es más ancho, abajo se
	## comprime y queda en la penumbra del cajón. Enderezado hacia ti (alto ≥ 1) se ve casi de frente.
	## Devuelve FILAS + 1 filas de arriba abajo: [izquierda, derecha, s (1 = arriba), color].
	static func filas_plano(base: Vector2, w: float, hh: float, alto: float, giro: float, luz: float, alfa: float) -> Array:
		var de_pie := clampf((1.0 - alto) / 0.7, -0.15, 1.0)   # 0 = de frente; 1 = muy echado
		var kt := -0.13 * de_pie                                 # arriba más ANCHO (más cerca)
		var q := 1.4 * maxf(de_pie, 0.0)                         # abajo más comprimido (más lejos)
		var penumbra := clampf(de_pie * 0.45, 0.0, 0.42)          # el fondo del cajón, en sombra
		var filas := []
		for i in FILAS + 1:
			var s := 1.0 - float(i) / FILAS
			var frac := s * (1.0 + q * s) / (1.0 + q)
			var ancho := w * (1.0 - kt * frac)
			var y := -hh * frac
			var tono := luz * (1.0 - penumbra * (1.0 - frac))
			filas.append([Vector2(-ancho / 2.0, y).rotated(giro) + base, Vector2(ancho / 2.0, y).rotated(giro) + base, s,
				Color(tono, tono, tono * 0.97, alfa)])
		return filas


	## La sombra blanda que un sobre deja sobre el que tiene detrás, justo encima de su canto de arriba.
	static func sombra_sobre_el_de_atras(ci: CanvasItem, filas: Array, alto: float, fuerza: float = 0.32) -> void:
		var t0: Array = filas[0]
		var giro := (t0[1] - t0[0] as Vector2).angle()
		var h := 7.0 * clampf(alto, 0.3, 1.0)
		ci.draw_polygon(PackedVector2Array([t0[0] + Vector2(1.5, -h).rotated(giro), t0[1] + Vector2(3.0, -h).rotated(giro),
			t0[1] + Vector2(2.0, 0), t0[0] + Vector2(1.0, 0)]),
			PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, fuerza), Color(0, 0, 0, fuerza)]))


	## El filo de arriba del papel, que mira a la lámpara: una línea de luz finita.
	static func filo_de_arriba(ci: CanvasItem, filas: Array, alfa: float) -> void:
		var t0: Array = filas[0]
		ci.draw_line(t0[0], t0[1], Color(1, 0.97, 0.88, 0.4 * alfa), 0.6, true)

const FILAS := 10



func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	sobres = Control.new()
	sobres.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sobres)
	_frente = Control.new()
	_frente.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frente.draw.connect(_dibujar_frente)
	add_child(_frente)


func _ready() -> void:
	sobres.size = size
	_frente.size = size
	get_window().size_changed.connect(_al_cambiar_ventana)


## Dónde apoya el k-ésimo de n sobres (de atrás hacia adelante).
static func fondo_de(k: int, n: int) -> float:
	# Pegados al relleno, uno detrás de otro (antes se repartían por todo el cajón y uno solo
	# quedaba lejos, contra el frente)
	var paso := minf(9.0, (FONDO_ADELANTE - FONDO_ATRAS) / float(maxi(n - 1, 1)))
	return FONDO_ATRAS + paso * k


## Pone los sobres: [{id, sello, numero, principal, secundario, rot, marca: Vector2, oculto}] de atrás
## (el primero que se selló) hacia adelante.
func poner(lista: Array) -> void:
	for h in sobres.get_children():
		sobres.remove_child(h)
		h.queue_free()
	_mirado = -1
	for k in lista.size():
		var d: Dictionary = lista[k]
		var s := SobreCajon.new()
		s.id = d["id"]
		s.text = d.get("texto", "")
		s.set_meta("carta", d["id"])
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.size = size
		var azar := RandomNumberGenerator.new()   # el desorden natural, siempre el mismo para la misma carta
		azar.seed = hash(str(d["id"]))
		s.dx = azar.randf_range(-3.5, 3.5)
		s.giro = azar.randf_range(-0.026, 0.026)
		s.inclina = azar.randf_range(-0.035, 0.035)
		s.fondo = fondo_de(k, lista.size()) + azar.randf_range(-1.5, 1.5)
		s.modulate.a = 0.0 if d.get("oculto", false) else 1.0
		# el sobre se dibuja UNA vez, al doble, en su propio lienzo; después se pinta en perspectiva
		s.vp = SubViewport.new()
		var px := resolucion_sobre()
		s.k = px
		s.vp.size = Vector2i(ESCENARIO * px)
		s.vp.oversampling_override = px   # (A-11) la letra se rasteriza al tamaño al que se ve, no al doble de la mesa
		s.vp.transparent_bg = true
		s.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		s.add_child(s.vp)
		var v := SobreVisual.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.size = ESCENARIO
		v.aplicar({"id": d["id"]})
		v.rotation = 0.0
		v.pivot_offset = Vector2.ZERO
		v.scale = Vector2(px, px)
		v.sombra = false
		v.nuevo = true
		v.papel = Color("ebe4d0")
		v.fuente = Estilo.F_MAQUINA
		v.tinta = Color("2b2b33")
		v.principal = d.get("principal", "")
		v.secundario = d.get("secundario", "")
		v.marcas_tinta = [{"sello": d["sello"], "pos": d.get("marca", Vector2(0.8, 0.4)), "rot": d.get("rot", 0.0), "numero": d.get("numero", 0)}]
		s.vis = v
		s.vp.add_child(v)
		sobres.add_child(s)
		s.reposo(ACHATADO)


## (Esteban: el sobre sellado "se teletransporta" al cajón): el vuelo del sello termina JUSTO en
## la pose con que el sobre del cajón empieza a entrar (derecho, del ancho de leer, encima de su lugar), y
## ahí el del cajón toma la posta: baja con su resorte, se inclina y se para en su ranura.
const ENTRA_ALZA := -36.0


## (auditoría 17-oct, A-11) Con el sobre enderezado para leerlo se ve ~1,12× el tamaño de la mesa; si su lienzo tiene
## menos píxeles que la pantalla por cada uno de la mesa, se estira y se ve borroso. Se pinta a la resolución de la
## ventana (con tope, por memoria) y se repinta si la ventana cambia.
static func resolucion_sobre() -> float:
	var v := Vector2(DisplayServer.window_get_size())
	var por_pixel := maxf(1.0, minf(v.x / 640.0, v.y / 360.0))
	return clampf(ceilf(por_pixel * LEER), 2.0, 5.0)


func _al_cambiar_ventana() -> void:
	var k := resolucion_sobre()
	for s in sobres.get_children():
		if s is SobreCajon and not is_equal_approx(s.k, k):
			s.k = k
			s.vp.size = Vector2i(ESCENARIO * k)
			s.vp.oversampling_override = k
			s.vis.scale = Vector2(k, k)
			s.vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## El ancho con que tiene que llegar el sobre que vuela (el de la pose de entrada).
func ancho_llegada() -> float:
	return SOBRE.x * LEER


## Dónde aterriza (en global) el centro del sobre de esta carta, en su pose de entrada.
func llegada(id: String) -> Vector2:
	var n := sobres.get_child_count()
	var k := n
	var dx := 0.0
	for i in n:
		if sobres.get_child(i).id == id:
			k = i
			dx = sobres.get_child(i).dx
	var fondo := fondo_de(k, maxi(n, k + 1))
	var alto := SOBRE.y * LEER
	return global_position + Vector2(X0 + SOBRE.x / 2.0 + dx, fondo + ENTRA_ALZA - alto / 2.0)


## El sobre que llegó volando entra al cajón desde su pose de llegada y se para en su lugar.
func entrada(id: String) -> void:
	for i in sobres.get_child_count():
		var s: SobreCajon = sobres.get_child(i)
		if s.id != id:
			continue
		s.modulate.a = 1.0
		s.pose(1.0, LEER, ENTRA_ALZA)
		_entrando = i
		get_tree().create_timer(0.28).timeout.connect(func():
			_entrando = -1
			# (G-E) el golpe: cae con peso, los que ya estaban se mecen (más los de al lado) y suena sordo
			Audio.play("papel_tap", -5.0, 0.1)
			Audio.play("madera_down", -15.0, 0.12)
			for j in sobres.get_child_count():
				if j != i:
					var otro: SobreCajon = sobres.get_child(j)
					otro.empujon(1.0 / (1.0 + absi(j - i) * 0.8)))


func mostrar(id: String) -> void:
	for s in sobres.get_children():
		if s.id == id:
			s.modulate.a = 1.0


func _process(d: float) -> void:
	var mirado := _sobre_bajo_el_raton() if _entrando == -1 else -1
	if mirado != _mirado:
		_mirado = mirado
		if mirado != -1:
			Audio.play("papel", -10.0, 0.12)
	for k in sobres.get_child_count():
		var s: SobreCajon = sobres.get_child(k)
		if _entrando != -1 and k > _entrando:   # le hacen lugar al que entra
			s.objetivo = {"alto": ADELANTE + 0.06, "ancho": 1.0, "alza": 2.0, "luz": 0.97}
		elif _mirado == -1:
			s.objetivo = {"alto": ACHATADO, "ancho": 1.0, "alza": 0.0, "luz": 1.0}
		elif k == _mirado:
			s.objetivo = {"alto": LEER, "ancho": LEER, "alza": -4.0, "luz": 1.04}
		elif k > _mirado:
			s.objetivo = {"alto": ADELANTE, "ancho": 1.0, "alza": 2.0, "luz": 0.97}
		else:
			s.objetivo = {"alto": ATRAS, "ancho": 0.97, "alza": 0.0, "luz": 0.78}
		s.avanzar(d)


## La línea invisible: cada sobre tiene su tramo, desde el canto de arriba de su franja en reposo hasta el
## del siguiente (el último, hasta el fondo del cajón). Fuera del cajón, ninguno.
func _sobre_bajo_el_raton() -> int:
	if puede.is_valid() and not puede.call():
		return -1
	var m := demo_raton if demo_raton.x > -900.0 else get_local_mouse_position()
	if not Rect2(Vector2.ZERO, size).has_point(m):
		return -1
	var visibles: Array[int] = []
	for k in sobres.get_child_count():
		if sobres.get_child(k).modulate.a >= 0.5:
			visibles.append(k)
	var n := sobres.get_child_count()
	for i in range(visibles.size() - 1, -1, -1):
		var arriba := fondo_de(visibles[i], n) - SOBRE.y * ACHATADO
		if i == 0 or m.y >= arriba:
			return visibles[i]
	return -1


func _input(ev: InputEvent) -> void:
	if _mirado == -1 or not (ev is InputEventMouseButton) or not ev.pressed or ev.button_index != MOUSE_BUTTON_LEFT:
		return
	if _sobre_bajo_el_raton() == _mirado and _mirado < sobres.get_child_count():
		get_viewport().set_input_as_handled()
		var id: String = sobres.get_child(_mirado).id
		_mirado = -1
		recuperar.emit(id)


## El cajón por dentro: las paredes en perspectiva (se ve desde arriba), el fondo hundido y la placa de
## metal que sujeta los sobres al fondo.
func _draw() -> void:
	var w := size.x
	Dibujo.caja(self, Rect2(3, 4, w, size.y), Color(0, 0, 0, 0.35), 4.0)
	var madera := Color(0.42, 0.27, 0.16)
	Dibujo.madera_pieza(self, Rect2(0, 0, w, FRENTE_Y + 4.0), madera, 4.0)
	# el hueco: más angosto atrás (perspectiva); paredes de adentro, la izquierda con luz, la derecha en sombra
	var a0 := Vector2(12, 7)
	var a1 := Vector2(w - 12.0, 7)
	var b0 := Vector2(5, FRENTE_Y)
	var b1 := Vector2(w - 5.0, FRENTE_Y)
	var fa0 := a0 + Vector2(5, 6)
	var fa1 := a1 + Vector2(-5, 6)
	var fb0 := b0 + Vector2(8, 0)
	var fb1 := b1 + Vector2(-8, 0)
	# el fondo: madera más oscura, en penumbra al fondo y con la luz de la lámpara cerca del frente
	draw_polygon(PackedVector2Array([fa0, fa1, fb1, fb0]), PackedColorArray([Color(0.2, 0.13, 0.08), Color(0.16, 0.1, 0.06), Color(0.3, 0.2, 0.12), Color(0.36, 0.24, 0.14)]))
	draw_colored_polygon(PackedVector2Array([a0, fa0, fb0, b0]), madera.darkened(0.05))               # pared izquierda: luz
	draw_colored_polygon(PackedVector2Array([a1, b1, fb1, fa1]), madera.darkened(0.55))               # pared derecha: sombra
	draw_colored_polygon(PackedVector2Array([a0, a1, fa1, fa0]), madera.darkened(0.3))                # la pared del fondo
	draw_polyline(PackedVector2Array([a0, a1]), Color(1, 0.85, 0.6, 0.25), 1.0, true)                 # el canto de arriba
	# la placa de metal del fondo (el "compresor" que aprieta los sobres), con su tornillo
	var placa := Rect2(fa0.x + 10.0, Y0 - 4.0, fa1.x - fa0.x - 20.0, 9.0)
	Dibujo.degradado_v(self, placa, Color("8d8f94"), Color("4d4f55"))
	draw_line(placa.position + Vector2(1, 0.5), Vector2(placa.end.x - 1.0, placa.position.y + 0.5), Color(1, 1, 1, 0.35), 0.8)
	Dibujo.tornillo(self, placa.get_center() + Vector2(0, -0.5), 1.6)
	_dibujar_relleno()


## El cajón no está vacío. Contra la placa del fondo, apretados y de pie, sobres viejos de otros
## días (papeles distintos, uno de correo aéreo) y un separador de cartón con su pestaña: así se entiende que
## los de la noche están PARADOS. Solo adorno: los únicos que se levantan son los de la noche.
const RELLENO := [
	["ebe2c8", 0.98, 0.0, 0.0], ["d9c79c", 1.02, 2.0, 0.0], ["e8e8e2", 0.95, -2.5, 0.0], ["d0b483", 1.05, 1.0, 1.0],
	["efe6cf", 0.97, -1.0, 0.0], ["dfe3e8", 1.0, 3.0, 2.0], ["e6dcc0", 0.99, -3.0, 0.0], ["e2d2a8", 1.03, 0.5, 0.0]]


func _dibujar_relleno() -> void:
	var n := RELLENO.size()
	for i in n:
		var r: Array = RELLENO[i]
		var azar := RandomNumberGenerator.new()
		azar.seed = 1996 + i * 31
		var fondo := lerpf(44.0, FONDO_ATRAS - 4.0, float(i) / float(n - 1))
		var w := SOBRE.x * float(r[1])
		var alto := ACHATADO + azar.randf_range(-0.04, 0.03)
		var giro := azar.randf_range(-0.02, 0.02)
		var base := Vector2(X0 + SOBRE.x / 2.0 + float(r[2]), fondo)
		var tipo := int(r[3])
		var hh := SOBRE.y * alto * (1.12 if tipo == 1 else 1.0)
		var filas := SobreCajon.filas_plano(base, w, hh, alto, giro, 0.86 + 0.1 * float(i) / n, 1.0)
		SobreCajon.sombra_sobre_el_de_atras(self, filas, alto, 0.26)
		var papel := Color(str(r[0])) if tipo != 1 else Color("a3804e")   # el separador: cartón
		for k in FILAS:
			var f0: Array = filas[k]
			var f1: Array = filas[k + 1]
			var c0: Color = papel * f0[3]
			var c1: Color = papel * f1[3]
			c0.a = 1.0
			c1.a = 1.0
			draw_polygon(PackedVector2Array([f0[0], f0[1], f1[1], f1[0]]), PackedColorArray([c0, c0, c1, c1]))
		var t0: Array = filas[0]
		var t1: Array = filas[2]
		var tinta := Color(0.2, 0.22, 0.3, 0.45)
		if tipo == 2:   # correo aéreo: el ribete de franjas rojas y azules en el canto
			var largo: float = (t0[1] - t0[0]).length()
			for m in int(largo / 5.0):
				var p0: Vector2 = (t0[0] as Vector2).lerp(t0[1], m * 5.0 / largo)
				draw_line(p0 + Vector2(0, 1), p0 + Vector2(2.5, 1), Color("b33a3a") if m % 2 == 0 else Color("2f4f93"), 1.4)
		elif tipo == 1:   # la pestaña del separador, con su rótulo a mano
			var pt: Vector2 = (t0[0] as Vector2).lerp(t0[1], 0.62)
			var pestana := Rect2(pt + Vector2(0, -6), Vector2(22, 6.5))
			draw_rect(pestana, Color("a3804e").lightened(0.06))
			draw_line(pestana.position, pestana.position + Vector2(pestana.size.x, 0), Color(1, 0.95, 0.8, 0.35), 0.6)
			var f: Font = Estilo.fuente(Estilo.F_ELISEO)
			if f:
				draw_string(f, pestana.position + Vector2(0, 5.6), tr("junio"), HORIZONTAL_ALIGNMENT_CENTER, pestana.size.x, 7, Color(0.15, 0.1, 0.05, 0.8))
		else:           # un par de renglones a máquina que asoman
			var y0: Vector2 = (t0[0] as Vector2).lerp(t1[0], 0.55) + Vector2(10, 0)
			draw_line(y0, y0 + (t0[1] - t0[0]) * azar.randf_range(0.3, 0.5), tinta, 0.8)
		SobreCajon.filo_de_arriba(self, filas, 1.0)


## El frente del cajón (tapa la parte de abajo de los sobres): madera, el portaetiquetas de bronce con
## su tarjetita a máquina y la manilla de copa debajo.
func _dibujar_frente() -> void:
	var w := size.x
	var r := Rect2(1, FRENTE_Y, w - 2.0, size.y - FRENTE_Y)
	Dibujo.madera_pieza(_frente, r, Color(0.5, 0.33, 0.2), 3.0)
	_frente.draw_line(Vector2(r.position.x + 3.0, r.position.y + 0.8), Vector2(r.end.x - 3.0, r.position.y + 0.8), Color(1, 0.88, 0.65, 0.35), 1.0)
	var porta := Rect2(w / 2.0 - 30.0, r.position.y + 4.0, 60.0, 12.0)
	Dibujo.portaetiqueta(_frente, porta, tr("PARA ENVIAR"))
	# la manilla de copa
	var copa := Rect2(w / 2.0 - 14.0, porta.end.y + 2.5, 28.0, 7.0)
	_frente.draw_rect(Rect2(copa.position + Vector2(1, 2), copa.size), Color(0, 0, 0, 0.3))
	Dibujo.laton(_frente, copa, 3.0)
	_frente.draw_rect(Rect2(copa.position + Vector2(3, 1.2), Vector2(copa.size.x - 6.0, 2.6)), Color(0.12, 0.08, 0.03, 0.75))
