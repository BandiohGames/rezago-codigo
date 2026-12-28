extends Control
## LA MAÑANA DEL FINAL (PROPUESTA_FINAL.md F-A/F-B): lo que queda en la mesa cuando se acaba el cine del
## amanecer. Va encima del escritorio, por debajo de la luz (así le cae la luz de la mañana como a todo lo demás).
##
## Final cálido: las cartas de respuesta del barrio, dirigidas a la oficina (`Juego.respuestas_de_la_manana`).
## Se abren con un clic y se dejan con otro; si ya leíste una carta de esa mano, un papelito dice de quién es la letra.
## Final agridulce: la caja de Eliseo abierta, con su atado (y el tuyo, si guardaste cartas). Un clic la tapa.
## Final malo (E2, playtest 14-oct: las cajas se veían planas): sin cajas; sobre la mesa queda solo el sobre que Eliseo
## le dejó a la Rosa, y ese SÍ se abre y se lee (es el único lugar del juego donde se lee). Se abre como una respuesta.
## Después, en los dos, Tito deja la planilla del turno con el contador oculto escrito a mano (lo único que se ve de
## él en toda la partida). Firmarla cierra el juego: avisa `terminada` y el escritorio pasa a los créditos.
##
## No toca `Juego`: solo lee. Todo el texto sale de `datos/noches.json` → "manana".

signal terminada

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const SobreVisual := preload("res://scenes/componentes/sobre_visual.gd")

const CENTRO := Vector2(350, 168)            # el centro del secante, en la pantalla de 640×360
const TAM_SOBRE := Vector2(132, 88)
const TAM_HOJA := Vector2(252, 272)
const PILA := Vector2(224, 262)              # donde se dejan las ya leídas (abajo a la izquierda del secante)

var _final := ""
var _respuestas: Array = []
var _sobres: Array = []
var _leidas := 0
var _hoja: Control = null
var _ocupado := false
var _planilla: Planilla = null
var _cajas: Array = []   # agridulce: la de Eliseo; malo: la de Eliseo y la tuya


func _init(final: String) -> void:
	_final = final


func _ready() -> void:
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # lo de la mesa es lo único que atrapa clics: el resto del escritorio sigue (menú, té, recuerdos…)
	if _final == "calido":
		_respuestas = Juego.respuestas_de_la_manana()
		for i in _respuestas.size():
			_poner_sobre(i)
		if _respuestas.is_empty():
			_mostrar_planilla.call_deferred()
	elif _final == "malo" and not Datos.manana.get("carta_rosa", {}).is_empty():
		_respuestas = [Datos.manana["carta_rosa"]]
		_poner_sobre(0)
	else:
		var dc: Dictionary = Datos.manana.get("caja", {})
		var malo := _final == "malo"
		var eliseo := Caja.new()
		eliseo.size = Vector2(176, 132) if malo else Vector2(212, 150)
		eliseo.position = CENTRO - eliseo.size / 2.0 + (Vector2(-92, 0) if malo else Vector2.ZERO)
		eliseo.retuvo = Juego.retuvo > 0 and not malo   # en el malo, lo tuyo va en su propia caja
		eliseo.carta_rosa = (Juego.retuvo == 0 or malo) and not Juego.llego("n5_caja5")
		eliseo.rotulo = str(dc.get("rotulo", ""))
		eliseo.suyas = str(dc.get("suyas", ""))
		eliseo.tuyas = str(dc.get("tuyas", ""))
		_cajas.append(eliseo)
		if malo:   # la tuya: tan llena como la de él, con sobres nuevos y el rótulo a máquina
			var tuya := Caja.new()
			tuya.size = eliseo.size
			tuya.position = CENTRO - tuya.size / 2.0 + Vector2(92, 4)
			tuya.nuevas = true
			tuya.rotulo = str(dc.get("rotulo_tuya", ""))
			tuya.suyas = str(dc.get("tuyas", ""))
			_cajas.append(tuya)
		for c in _cajas:
			c.pressed.connect(_tapar_caja)
			add_child(c)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 1.2).set_delay(0.3)


# ----------------------------------------------------------------- respuestas



## Un sobre de respuesta sobre el secante: abanicados, el primero arriba.
func _poner_sobre(i: int) -> void:
	var r: Dictionary = _respuestas[i]
	var c := {"id": str(r["id"]), "plantilla": str(r.get("plantilla", "carta_manuscrita")), "letra": str(r.get("letra", ""))}
	if r.has("sobre"):   # (E2) la de Eliseo a la Rosa nunca se mandó: sin estampilla ni matasellos
		c["sobre"] = r["sobre"]
	var s: Control = SobreVisual.new()
	s.size = TAM_SOBRE
	s.aplicar(c)
	s.fuente = Estilo.fuente_carta(c)
	s.tinta = Color(Estilo.tinta(c["letra"]))
	s.titulo = ""
	s.secundario = ""
	s.principal = str(r.get("frente", "")).replace(" / ", "\n")
	var abanico: Array = [Vector2(-22, -14), Vector2(26, 6), Vector2(-6, 30)]
	s.position = CENTRO - TAM_SOBRE / 2.0 + abanico[i % 3]
	s.rotation = [-0.06, 0.05, -0.02][i % 3]
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	s.mouse_entered.connect(func(): _alzar(s, true))
	s.mouse_exited.connect(func(): _alzar(s, false))
	s.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_abrir(i))
	add_child(s)
	move_child(s, 0)   # el primero queda arriba
	_sobres.append(s)


## Al pasar el mouse, el sobre se levanta apenas (sutil: es la única pista de que se toma).
func _alzar(s: Control, si: bool) -> void:
	if _ocupado or s.get_meta("leido", false):
		return
	create_tween().tween_property(s, "scale", Vector2.ONE * (1.04 if si else 1.0), 0.15).set_trans(Tween.TRANS_SINE)


## Abrir una respuesta (Esteban pidió que la carta vuelva a SU sobre al dejarla). El sobre ya viene
## abierto (es para ti: sin abrecartas ni útiles, que alargarían el final); va a la orilla del secante, la carta sale
## doblada por la boca y se despliega al centro. Al dejarla, se dobla y vuelve a entrar en el mismo sobre.
func _abrir(i: int) -> void:
	var s: Control = _sobres[i]
	if _ocupado or _hoja != null or s.get_meta("leido", false):
		return
	_ocupado = true
	_sobre_abierto = s
	s.set_meta("leido", true)
	if _final == "malo" and str(_respuestas[i].get("id", "")) == "eliseo_a_rosa":   # (E3) «La mañana con lluvia»
		Logros.dar("manana_lluvia")
	s.mouse_default_cursor_shape = Control.CURSOR_ARROW
	s.scale = Vector2.ONE
	Audio.play("sobre", -4.0)
	s.corte_x = 1.0
	s.tira_fuera = true
	s.queue_redraw()
	move_child(s, get_child_count() - 1)
	var donde := _lugar_en_pila(_leidas)
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "position", donde, 0.5)
	tw.tween_property(s, "scale", Vector2.ONE * ESCALA_PILA, 0.5)
	tw.tween_property(s, "rotation", -0.08 + _leidas * 0.06, 0.5)
	# la hoja, doblada en tres, nace dentro del sobre (detrás de él)
	var r: Dictionary = _respuestas[i]
	var h := Hoja.new()
	h.size = TAM_HOJA
	h.pivot_offset = TAM_HOJA / 2.0
	h.carta = {"id": str(r["id"]), "plantilla": str(r.get("plantilla", "carta_manuscrita")), "letra": str(r.get("letra", ""))}
	h.texto = str(r.get("texto", ""))
	var rec := str(r.get("recuerda", ""))
	if rec != "" and Juego.leida(rec):
		h.reconoce = str(r.get("de_quien", ""))
	h.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	h.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_dejar_hoja())
	add_child(h)
	move_child(h, s.get_index())   # detrás del sobre
	_hoja = h
	var boca := _boca(s, donde)
	h.position = boca - TAM_HOJA / 2.0 + Vector2(0, 10)
	h.scale = DOBLADA
	h.plegada = 1.0
	h.rotation = s.rotation
	h.modulate.a = 0.0
	var th := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	th.tween_interval(0.5)
	th.tween_property(h, "modulate:a", 1.0, 0.05)
	# sale por la boca, hacia arriba
	th.tween_property(h, "position", boca - TAM_HOJA / 2.0 + Vector2(0, -38), 0.4)
	th.tween_callback(func(): move_child(h, get_child_count() - 1))   # ya fuera: queda delante del sobre
	# y se despliega al centro
	th.set_parallel()
	th.tween_property(h, "position", CENTRO - TAM_HOJA / 2.0 + Vector2(10, 0), 0.55)
	th.tween_property(h, "scale", Vector2.ONE, 0.55)
	th.tween_property(h, "plegada", 0.0, 0.55)
	th.tween_property(h, "rotation", 0.012, 0.55)
	th.chain().tween_callback(func():
		Audio.play("papel", -6.0)
		_ocupado = false)


## Un clic en la hoja: se dobla, vuelve a la boca de su sobre y entra. Con la última, Tito deja la planilla.
func _dejar_hoja() -> void:
	if _ocupado or _hoja == null:
		return
	_ocupado = true
	var h := _hoja
	var s := _sobre_abierto
	_hoja = null
	_leidas += 1
	Audio.play("papel_tap", -4.0)
	var boca := _boca(s, s.position)
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.set_parallel()
	tw.tween_property(h, "scale", DOBLADA, 0.45)   # se dobla
	tw.tween_property(h, "plegada", 1.0, 0.45)
	tw.tween_property(h, "position", boca - TAM_HOJA / 2.0 + Vector2(0, -38), 0.45)
	tw.tween_property(h, "rotation", s.rotation, 0.45)
	tw.chain().tween_callback(func(): move_child(h, s.get_index()))   # detrás del sobre: entra por la boca
	tw.tween_property(h, "position", boca - TAM_HOJA / 2.0 + Vector2(0, 12), 0.35).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func():
		Audio.play("sobre", -10.0)
		h.queue_free()
		_ocupado = false
		if _leidas >= _respuestas.size():
			_mostrar_planilla())


const ESCALA_PILA := 0.62
const DOBLADA := Vector2(0.29, 0.19)   # la hoja doblada en tres, del ancho del sobre (ya en la pila, chico)
var _sobre_abierto: Control = null


## Dónde queda cada sobre leído: abajo a la izquierda del secante, uno sobre otro.
func _lugar_en_pila(n: int) -> Vector2:
	return PILA - TAM_SOBRE * 0.5 + Vector2(n * 7, -n * 4)


## La boca del sobre (el borde de arriba, al centro) en coordenadas de la mañana, para un sobre puesto en `pos`.
func _boca(s: Control, pos: Vector2) -> Vector2:
	var esc := ESCALA_PILA
	return pos + s.pivot_offset + Vector2(0, -TAM_SOBRE.y * 0.5 * esc + 6)


# ----------------------------------------------------------------- la caja (agridulce)

func _tapar_caja() -> void:
	if _ocupado or _cajas.is_empty() or _cajas[0].tapa > 0.0:
		return
	_ocupado = true
	var tw := create_tween()
	for c in _cajas:   # se tapan una tras otra
		c.mouse_default_cursor_shape = Control.CURSOR_ARROW
		tw.tween_callback(Audio.play.bind("papel", -2.0))
		tw.tween_property(c, "tapa", 1.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_callback(Audio.play.bind("madera_down", -10.0))
		tw.tween_interval(0.3)
	tw.tween_interval(0.3)
	tw.set_parallel()
	for k in _cajas.size():   # y se apartan a la orilla del secante, para que quepa la planilla
		var c: Control = _cajas[k]
		tw.tween_property(c, "position", Vector2(228 + k * 18, 176 + k * 58) - c.size / 2.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(c, "scale", Vector2.ONE * 0.55, 0.7).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(func():
		_ocupado = false
		_mostrar_planilla())


# ----------------------------------------------------------------- la planilla

func _mostrar_planilla() -> void:
	if _planilla != null:
		return
	var p := Planilla.new()
	p.size = Vector2(204, 232)
	p.pivot_offset = p.size / 2.0
	var datos: Dictionary = Datos.manana.get("planilla", {})
	p.d = datos
	p.entregadas = Juego.entrego
	p.guardadas = Juego.retuvo
	p.nota_tito = str(datos.get("nota_tito_" + _final, ""))
	p.sin_vb = _final == "malo"   # Tito no firma: deja la planilla y se va
	var destino := CENTRO - p.size / 2.0 + Vector2(36, 0)
	p.position = destino + Vector2(40, -300)   # Tito la deja desde arriba (desde la puerta)
	p.rotation = 0.08
	p.firmar.connect(_firmar)
	add_child(p)
	_planilla = p
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.5)
	tw.chain().tween_callback(Audio.play.bind("papel", -3.0))
	tw.tween_property(p, "position", destino, 0.8)
	tw.tween_property(p, "rotation", -0.02, 0.8)


func _firmar() -> void:
	if _ocupado or _planilla == null:
		return
	_ocupado = true
	Audio.play("marcar", -3.0)
	var tw := create_tween()
	tw.tween_property(_planilla, "trazo", 1.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(1.6)
	tw.tween_callback(func(): terminada.emit())


# ======================================================================= dibujos

## Una carta de respuesta desplegada: el papel de su plantilla y la letra de su mano. El papelito de arriba
## (si ya conoces la letra) va pegado con su sombra: nunca texto suelto sobre la mesa.
class Hoja extends Control:
	var carta: Dictionary = {}
	var texto := ""
	var reconoce := ""
	var _t: RichTextLabel
	## 1 = doblada en tres (se ve el papel liso con sus dobleces, sin letra); 0 = abierta.
	var plegada := 0.0:
		set(v):
			plegada = v
			if _t:
				_t.modulate.a = clampf(1.0 - v * 2.0, 0.0, 1.0)
			queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # el grano del papel se repite (si no, estira su borde: rayas)
		var t := RichTextLabel.new()
		t.bbcode_enabled = false
		t.scroll_active = false
		t.fit_content = true
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_theme_color_override("default_color", Color(Estilo.tinta(str(carta.get("letra", "")))))
		t.add_theme_constant_override("line_separation", 1)
		t.position = Vector2(16, 18 if reconoce == "" else 30)
		t.size = Vector2(size.x - 30, size.y - 30)
		# (E2) una carta larga (la de Eliseo a la Rosa) no se corta: la letra se achica hasta que cabe entera
		var tam := Estilo.tam_carta(carta)
		var f := Estilo.fuente(Estilo.fuente_carta(carta))
		while f and tam > 8 and f.get_multiline_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, t.size.x - 4.0, tam).y > t.size.y - 4.0:
			tam -= 1
		Estilo.poner_fuente(t, Estilo.fuente_carta(carta), tam)
		t.text = texto
		add_child(t)
		_t = t
		plegada = plegada

	func _draw() -> void:
		var papel: Color = Estilo.plantilla(str(carta.get("plantilla", "")))["papel"]
		Dibujo.papel(self, Rect2(Vector2.ZERO, size), papel, absi(hash(str(carta.get("id", "")))) % 97, "lisa", 0.4)
		# los dobleces de haber venido en un sobre: dos marcas suaves
		for k: int in [1, 2]:
			var y := size.y * k / 3.0
			draw_line(Vector2(3, y), Vector2(size.x - 3, y), Color(0, 0, 0, 0.05 + 0.3 * plegada), 1.0 + 2.0 * plegada)
			draw_line(Vector2(3, y + 1), Vector2(size.x - 3, y + 1), Color(1, 1, 1, 0.12), 1.0)
		if plegada > 0.5:   # doblada: el revés del papel, un poco más oscuro (se ve la hoja de afuera, sin letra)
			draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color(0.35, 0.25, 0.12, 0.08 * plegada))
		if reconoce != "" and plegada < 0.5:
			var f := Estilo.fuente(Estilo.F_MAQUINA)
			var r := Rect2(size.x - 134, -8, 128, 30)
			draw_set_transform(r.get_center(), 0.04, Vector2.ONE)
			var rr := Rect2(-r.size / 2.0, r.size)
			Dibujo.papel(self, rr, Color("f2e3a0"), 3, "lisa", 0.1)
			draw_rect(Rect2(rr.position + Vector2(rr.size.x / 2 - 12, -3), Vector2(24, 7)), Color(0.95, 0.93, 0.85, 0.55))   # la cinta
			if f:
				var lineas := _partir(f, reconoce, 7, rr.size.x - 10)
				for j in lineas.size():
					draw_string(f, rr.position + Vector2(5, 11 + j * 8), lineas[j], HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("2a2a2a"))
			draw_set_transform(Vector2.ZERO)

	static func _partir(f: Font, t: String, tam: int, ancho: float) -> Array:
		var out: Array = []
		var linea := ""
		for w in t.split(" "):
			var prueba := w if linea == "" else linea + " " + w
			if f.get_string_size(prueba, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > ancho and linea != "":
				out.append(linea)
				linea = w
			else:
				linea = prueba
		if linea != "":
			out.append(linea)
		return out


## La caja de Eliseo vista desde arriba, abierta: cartón gastado, el atado de sus cartas con su cordel, y si
## guardaste cartas, el tuyo al lado. `tapa` 0..1 la va cubriendo (entra desde arriba).
class Caja extends Button:
	var retuvo := false
	var nuevas := false   # la tuya (final malo): sobres nuevos, rótulo a máquina
	var carta_rosa := false
	var rotulo := ""
	var suyas := ""
	var tuyas := ""
	var tapa := 0.0:
		set(v):
			tapa = v
			queue_redraw()

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		pivot_offset = size / 2.0
		for k in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(k, StyleBoxEmpty.new())

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# la sombra en la mesa
		draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.22))
		Dibujo.carton(self, r, Color("9c7a48"))
		var dentro := r.grow(-9)
		Dibujo.hueco(self, dentro, Color("3a2a1a"))
		Dibujo.degradado_v(self, Rect2(dentro.position, Vector2(dentro.size.x, 10)), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0))
		# el atado de Eliseo: muchos sobres viejos, amarillos, con un cordel cruzado
		var ancho := dentro.size.x * (0.56 if retuvo else 0.8)
		var atado := Rect2(dentro.position + Vector2(8, 10), Vector2(ancho - 10, dentro.size.y - 22))
		if nuevas:
			_atado(atado, 9, [Color("ece3c6"), Color("e9dcc0"), Color("efe6cf")], 29)
			_etiqueta(Rect2(atado.position + Vector2(atado.size.x * 0.5 - 30, atado.size.y - 14), Vector2(60, 13)), suyas, Estilo.F_MAQUINA, 7, 0.04)
		else:
			_atado(atado, 9, [Color("d8c288"), Color("e0cfa0"), Color("cdb47a"), Color("d9c9a2")], 11)
			_etiqueta(Rect2(atado.position + Vector2(atado.size.x * 0.5 - 30, atado.size.y - 14), Vector2(60, 13)), suyas, Estilo.F_ELISEO, 9, -0.05)
		if retuvo:   # el tuyo: menos sobres, más nuevos
			var tuyo := Rect2(Vector2(atado.end.x + 8, dentro.position.y + 22), Vector2(dentro.end.x - atado.end.x - 16, dentro.size.y - 40))
			_atado(tuyo, 3, [Color("ece3c6"), Color("e9dcc0")], 23)
			_etiqueta(Rect2(tuyo.position + Vector2(tuyo.size.x * 0.5 - 30, tuyo.size.y - 12), Vector2(60, 12)), tuyas, Estilo.F_MAQUINA, 7, 0.04)
		if carta_rosa:   # la de Eliseo para Rosa, encima de todo: se perdió en el camino
			var s := Rect2(dentro.position + Vector2(dentro.size.x * 0.42, 22), Vector2(70, 46))
			draw_set_transform(s.get_center(), 0.12, Vector2.ONE)
			var sr := Rect2(-s.size / 2.0, s.size)
			Dibujo.sobre(self, sr, Color("efe6cf"), 5, false)
			var f := Estilo.fuente(Estilo.F_ELISEO)
			if f:
				draw_string(f, sr.position + Vector2(8, 26), tr("Para la Rosa"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("2a2a2a"))
			draw_set_transform(Vector2.ZERO)
		Dibujo.tornillo(self, dentro.end - Vector2(9, 8), 2.0)   # lo que siempre queda en el fondo de un locker
		# la tapa, que entra desde arriba
		if tapa > 0.0:
			var alto := r.size.y * tapa
			var tr := Rect2(Vector2(-2, alto - r.size.y - 2), r.size + Vector2(4, 4))
			draw_rect(Rect2(tr.position + Vector2(2, 3), tr.size), Color(0, 0, 0, 0.25 * tapa))
			Dibujo.carton(self, tr, Color("a88452"))
			_etiqueta(Rect2(tr.get_center() - Vector2(56, 10), Vector2(112, 20)), rotulo, Estilo.F_MAQUINA if nuevas else Estilo.F_ELISEO, 9 if nuevas else 11, -0.03)
		# el rótulo, en la pestaña de cartón del frente (también con la caja abierta)
		if tapa < 1.0:
			_etiqueta(Rect2(Vector2(r.size.x / 2 - 56, r.size.y - 8), Vector2(112, 16)), rotulo, Estilo.F_MAQUINA if nuevas else Estilo.F_ELISEO, 8 if nuevas else 10, 0.0)

	func _atado(r: Rect2, n: int, colores: Array, semilla: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = semilla
		var tinta := Color(0.16, 0.2, 0.35, 0.55)
		for k in n:   # de abajo hacia arriba: de frente, de tamaños distintos, cada uno un poco corrido y girado
			var tam := Vector2(r.size.x * rng.randf_range(0.82, 1.0), r.size.y * rng.randf_range(0.8, 1.0))
			var o := Vector2(rng.randf_range(-4, 4), rng.randf_range(-3, 3)) - Vector2(n - k, n - k) * 0.5 + (r.size - tam) / 2.0
			var sr := Rect2(-tam / 2.0, tam)
			draw_set_transform(r.position + o + tam / 2.0, rng.randf_range(-0.06, 0.06), Vector2.ONE)
			Dibujo.sobre(self, sr, colores[k % colores.size()], semilla + k, false)
			# la estampilla y la dirección a mano (rayas de tinta: no se alcanza a leer; lo de adentro es lo que importa)
			var est := Rect2(sr.end.x - tam.x * 0.2, sr.position.y + 3, tam.x * 0.14, tam.y * 0.2)
			draw_rect(est, [Color("b5523a"), Color("3f6a8a"), Color("c9a24a"), Color("6a8a4a")][rng.randi() % 4])
			draw_rect(est, Color(1, 1, 1, 0.35), false, 0.6)
			for j in 3:
				var y := sr.position.y + tam.y * (0.48 + j * 0.14)
				var x0 := sr.position.x + tam.x * 0.22
				draw_line(Vector2(x0, y), Vector2(x0 + tam.x * rng.randf_range(0.35, 0.55), y + rng.randf_range(-0.6, 0.6)), tinta, 0.8)
			draw_set_transform(Vector2.ZERO)
		var cordel := Color("b8a07a")   # el cordel cruzado, con el nudo
		var c := r.get_center()
		draw_line(Vector2(r.position.x - 1, c.y), Vector2(r.end.x + 1, c.y), cordel.darkened(0.3), 2.0)
		draw_line(Vector2(r.position.x - 1, c.y - 0.5), Vector2(r.end.x + 1, c.y - 0.5), cordel, 1.2)
		draw_line(Vector2(c.x, r.position.y - 1), Vector2(c.x, r.end.y + 1), cordel.darkened(0.3), 2.0)
		draw_line(Vector2(c.x - 0.5, r.position.y - 1), Vector2(c.x - 0.5, r.end.y + 1), cordel, 1.2)
		draw_circle(c, 3.0, cordel.darkened(0.2))
		draw_circle(c + Vector2(-0.6, -0.6), 1.8, cordel.lightened(0.1))

	## Una etiqueta de papel pegada, con su texto (nada de letras sueltas sobre el cartón).
	func _etiqueta(r: Rect2, t: String, fuente: String, tam: int, giro: float) -> void:
		if t == "":
			return
		draw_set_transform(r.get_center(), giro, Vector2.ONE)
		var rr := Rect2(-r.size / 2.0, r.size)
		Dibujo.papel(self, rr, Color("ece3c6"), 2, "lisa", 0.1)
		var f := Estilo.fuente(fuente)
		if f:
			Dibujo.texto_centrado(self, f, t, rr, tam, Color("2a2a2a"))
		draw_set_transform(Vector2.ZERO)


## La planilla del turno: un formulario a máquina que Tito llenó a mano (las cifras y su visto bueno). Al pasar
## el mouse por la línea de la firma, la línea se marca; un clic firma (`trazo` 0..1 dibuja la firma).
class Planilla extends Control:
	signal firmar

	var d: Dictionary = {}
	var entregadas := 0
	var guardadas := 0
	var nota_tito := ""
	var sin_vb := false
	var _sobre_firma := false
	var trazo := 0.0:
		set(v):
			trazo = v
			queue_redraw()

	const LINEA_FIRMA := Rect2(18, 196, 168, 20)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseMotion:
			var dentro := LINEA_FIRMA.grow(4).has_point(ev.position) and trazo == 0.0
			if dentro != _sobre_firma:
				_sobre_firma = dentro
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if dentro else Control.CURSOR_ARROW
				queue_redraw()
		elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if LINEA_FIRMA.grow(4).has_point(ev.position) and trazo == 0.0:
				_sobre_firma = false
				mouse_default_cursor_shape = Control.CURSOR_ARROW
				firmar.emit()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Dibujo.papel(self, r, Color("ebe6d6"), 41, "lisa", 0.3)
		var maq := Estilo.fuente(Estilo.F_MAQUINA)
		var mano := Estilo.fuente("res://art/fonts/kalam.ttf")   # la letra de Tito: la misma de sus recados toda la partida
		if maq == null or mano == null:
			return
		var tinta := Color("22221f")
		Dibujo.texto_centrado(self, maq, tr(str(d.get("membrete", ""))), Rect2(0, 12, size.x, 12), 9, tinta)
		Dibujo.texto_centrado(self, maq, str(d.get("subtitulo", "")), Rect2(0, 26, size.x, 10), 6, tinta)
		Dibujo.texto_centrado(self, maq, str(d.get("semana", "")), Rect2(0, 37, size.x, 10), 6, tinta)
		draw_line(Vector2(14, 52), Vector2(size.x - 14, 52), Color(0.13, 0.13, 0.12, 0.6), 1.0)
		# las dos filas: el rótulo a máquina, la línea de puntos y la cifra a mano (de Tito, en azul)
		var filas := [[str(d.get("entregadas", "")), entregadas], [str(d.get("guardadas", "")), guardadas]]
		for i in filas.size():
			var y := 76.0 + i * 26.0
			draw_string(maq, Vector2(18, y), filas[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, tinta)
			var x0 := 22.0 + maq.get_string_size(filas[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			var x := x0
			while x < size.x - 48:
				draw_circle(Vector2(x, y + 1), 0.45, Color(0.13, 0.13, 0.12, 0.5))
				x += 3.0
			draw_string(mano, Vector2(size.x - 40, y + 1), str(filas[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, C_PASTA)
		# el visto bueno de Tito: su nombre a mano con un rasgo debajo y, si hay, dos palabras
		draw_string(maq, Vector2(18, 140), str(d.get("visto_bueno", "")) + ":", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, tinta)
		for s in ([] if sin_vb else _firma_tito(Vector2(104, 140))):   # Una firma de verdad, no su nombre en letra de molde
			_pasta(s)
		if nota_tito != "":
			draw_string(mano, Vector2(30, 170), nota_tito, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, C_PASTA)
		# la línea de la firma (la tuya): se marca al pasar el mouse
		var yl := LINEA_FIRMA.end.y - 4
		var rotulo := str(d.get("firma", "")) + ":"
		var x_linea := LINEA_FIRMA.position.x + maq.get_string_size(rotulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x + 4
		if _sobre_firma:
			draw_rect(Rect2(x_linea - 2, LINEA_FIRMA.position.y, LINEA_FIRMA.end.x - x_linea + 4, LINEA_FIRMA.size.y), Color(0.95, 0.85, 0.4, 0.28))
		draw_line(Vector2(x_linea, yl), Vector2(LINEA_FIRMA.end.x, yl), tinta.lerp(Color.TRANSPARENT, 0.3), 0.8)
		draw_string(maq, Vector2(LINEA_FIRMA.position.x, yl - 1), rotulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, tinta)
		if trazo > 0.0:   # la firma se escribe trazo a trazo, en el orden en que se hace a mano
			var trazos := _firma(Vector2(x_linea + 8, yl - 2))
			var total := 0
			for s in trazos:
				total += s.size()
			var queda := int(total * trazo)
			for s: PackedVector2Array in trazos:
				var n := mini(queda, s.size())
				if n >= 2:
					_pasta(s.slice(0, n))
				queda -= n

	## Tinta de lápiz pasta azul (Esteban: «que parezca escrito con lápiz pasta, con el grosor correcto y
	## definición»): un trazo fino y parejo, con el centro un poco más cargado de tinta. Nada de trazo grueso borroso.
	const C_PASTA := Color("1e3a8c")

	func _pasta(pts: PackedVector2Array) -> void:
		if pts.size() < 2:
			return
		draw_polyline(pts, Color(C_PASTA, 0.85), 0.7, true)
		draw_polyline(pts, C_PASTA.darkened(0.25), 0.35, true)

	## Una curva suave por puntos de control (Catmull-Rom), para los rasgos a mano.
	static func _curva(ctrl: Array) -> PackedVector2Array:
		var c := Curve2D.new()
		for k in ctrl.size():
			var prev: Vector2 = ctrl[maxi(k - 1, 0)]
			var sig: Vector2 = ctrl[mini(k + 1, ctrl.size() - 1)]
			var tan := (sig - prev) * 0.25
			c.add_point(ctrl[k], -tan, tan)
		return c.tessellate(5, 3.0)

	## La firma de Tito: la T grande con el travesaño que arranca en un gancho, el «ito» corrido y chico, el punto de la
	## i y una rúbrica que vuelve sobre sí misma. Se lee «Tito» si uno sabe que es él, como toda firma.
	static func _firma_tito(o: Vector2) -> Array:
		var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y)
		var travesano := _curva([p.call(-2, -9), p.call(0, -12.5), p.call(6, -12), p.call(13, -13), p.call(19, -11.5)])
		var resto := _curva([p.call(9, -12.5), p.call(8.4, -6), p.call(7.6, -1), p.call(9.5, 0.8), p.call(12, -1.5),
			p.call(13, -4.5), p.call(13.6, -1), p.call(15.6, 0), p.call(17.6, -3.5), p.call(18.4, -8.5), p.call(18.6, -1),
			p.call(20.6, 0), p.call(22.6, -3), p.call(25, -3.6), p.call(26, -1), p.call(23.4, 0.2), p.call(23, -2.4),
			p.call(26.4, -2.6), p.call(31, -2.2), p.call(37, -0.6)])
		var cruce := _curva([p.call(15.8, -5.6), p.call(21.2, -6.2)])
		var punto := _curva([p.call(13.4, -8.2), p.call(14.0, -8.6)])
		var rubrica := _curva([p.call(0, 4.2), p.call(14, 5.2), p.call(30, 3.6), p.call(41, 0.6), p.call(44, -2), p.call(40, -1.6),
			p.call(36, 1.6), p.call(42, 3)])
		return [travesano, resto, cruce, punto, rubrica]

	## Una firma: la inicial alta con su lazo, el apellido corrido que se achica, la salida larga y el subrayado.
	static func _firma(o: Vector2) -> Array:
		var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y)
		var inicial := _curva([p.call(2, 0), p.call(6, -14), p.call(10, -17), p.call(9, -8), p.call(3, -2), p.call(0, 1),
			p.call(6, -3), p.call(12, -6)])
		var resto := _curva([p.call(12, -6), p.call(15, -1), p.call(18, -7), p.call(20, -1), p.call(24, -9), p.call(25, -2),
			p.call(29, -6), p.call(31, -1), p.call(35, -5), p.call(37, -1), p.call(42, -4), p.call(48, -3), p.call(60, -6)])
		var subrayado := _curva([p.call(4, 4), p.call(26, 3), p.call(50, 1), p.call(66, -2)])
		return [inicial, resto, subrayado]
