extends HBoxContainer
## Panel TELÉFONO: un teléfono de disco de verdad.
##
##   1. Levantar el auricular (clic) y echar la FICHA ($ 300) por la ranura de la alcancía (se arrastra
##      desde el platito, o clic): suena el tono. (Solo se cobra si alguien contesta y preguntas.)
##   2. Marcar el número en el DISCO: clic en un agujero; el disco gira hasta el tope y vuelve
##      haciendo un clic por pulso (el 1 hace uno, el 0 hace diez). También se puede teclear.
##   3. Seis cifras y llama. Contesta la casa con su voz (`barrio.json`: `contesta`), o una fuente de
##      soda si te equivocaste, o nadie.
##   4. Si alguien contesta, el aparato se traga la ficha (si no, la devuelve al platito, como los
##      teléfonos públicos de verdad). Preguntas por alguien eligiendo una tarjetita con los nombres que
##      trae la carta de la mesa (`nombres:` en la carta), y te dicen si vive ahí. Nada exige teclado
## (GDD; se quitó el campo para escribir otro nombre).
##
## A la derecha, la GUÍA de 1979 con el número de cada casa (tocarlo hace todo el ritual solo) y al pie lo
## anotado a lápiz: los números de las páginas de la libreta que ya abriste. La lógica vive en `Juego.marcar/llamar`.

signal aviso(texto: String)
signal llamada_hecha
signal ver_en_mapa(lugar_id: String)

const Hud := preload("res://scenes/componentes/hud.gd")
const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const BotonObjeto := preload("res://scenes/componentes/boton_objeto.gd")
const PanelGuia := preload("res://scenes/paneles/guia.gd")
const CIFRAS := 6


## El disco: placa crema con los números alrededor, rueda negra con diez agujeros que gira, el tope
## de metal y al centro la tarjetita con el número de la oficina.
class Disco extends Control:
	signal digito(d: int)
	signal agarra   # (M-2) se tomó un agujero: si el teléfono está colgado, se levanta solo
	const TOPE := 45.0                      # grados (pantalla: y hacia abajo), entre las 4 y las 5
	var rot := 0.0:
		set(v):
			rot = v
			queue_redraw()
	var activo := false:
		set(v):
			activo = v
			queue_redraw()
	var girando := false

	static func _angulo(i: int) -> float:   # i = 0..9 para las cifras 1..9 y 0
		return deg_to_rad(TOPE - 60.0 - 30.0 * i)

	static func _cifra(i: int) -> int:
		return (i + 1) % 10

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0 - 2.0
		var f: Font = Estilo.fuente(Estilo.F_MAQUINA)
		var crema := Color("efe7cf") if activo else Color("c9c1aa")
		# el bisel de níquel: anillos que van de la sombra (abajo a la derecha) a la luz (arriba a la izquierda)
		draw_circle(c + Vector2(1.5, 3), r + 1.5, Color(0, 0, 0, 0.45))
		for i in 6:
			var t := i / 5.0
			draw_circle(c + Vector2(-0.5, -0.6) * t, r + 1.0 - t * 2.6, Color("4a4a52").lerp(Color("dcdce4"), t))
		# la placa crema, con su sombra de borde arriba y la luz que baja
		for i in 5:
			var t := i / 4.0
			draw_circle(c + Vector2(-1.0, -1.2) * t, r - 3.0 - t * 2.0, crema.darkened(0.12 * (1.0 - t)))
		draw_arc(c, r - 3.5, PI * 1.05, PI * 1.95, 32, Color(0, 0, 0, 0.18), 2.0, true)
		for i in 10:   # los números, fijos en la placa
			var a := _angulo(i)
			var p := c + Vector2(cos(a), sin(a)) * (r - 9.0)
			if f:
				draw_string(f, p + Vector2(-4, 4.5), str(_cifra(i)), HORIZONTAL_ALIGNMENT_CENTER, 8.0, 10, Color("231d16"))
		# la rueda de baquelita negra que gira: sombra sobre la placa, brillo ancho y un reflejo duro
		var rr := r - 17.0
		draw_circle(c + Vector2(1.2, 2.2), rr + 0.5, Color(0, 0, 0, 0.45))
		draw_circle(c, rr, Color("0c0b0f"))
		for i in 7:
			var t := i / 6.0
			draw_arc(c + Vector2(-1.5, -1.8) * t, rr - 3.0 - t * 4.0, PI * 1.02, PI * 1.62, 24, Color(1, 1, 1, 0.035 + 0.02 * t), 4.0, true)
		draw_arc(c, rr - 0.8, PI * 1.08, PI * 1.5, 20, Color(1, 1, 1, 0.45), 1.2, true)        # el canto con luz
		draw_arc(c, rr - 0.8, PI * 0.1, PI * 0.6, 20, Color(0, 0, 0, 0.6), 1.2, true)
		for i in 10:
			var a := _angulo(i) + rot
			var p := c + Vector2(cos(a), sin(a)) * (rr - 9.5)
			draw_circle(p, 7.6, Color("030304"))                                                   # el canto del agujero
			draw_arc(p, 7.2, PI * 0.05, PI * 0.75, 10, Color(1, 1, 1, 0.22), 1.0, true)           # luz abajo a la derecha
			draw_circle(p, 6.5, crema)                                                               # la placa, abajo
			draw_arc(p, 5.6, PI * 1.0, PI * 1.85, 10, Color(0, 0, 0, 0.30), 2.2, true)            # la sombra del grosor de la rueda
		# el reflejo duro, encima de todo lo de la rueda
		draw_circle(c + Vector2(-rr * 0.42, -rr * 0.55), 2.2, Color(1, 1, 1, 0.35))
		# la tarjetita del centro, bajo su aro
		draw_circle(c, rr - 20.5, Color("2a2a30"))
		draw_circle(c + Vector2(0.6, 1.0), rr - 22.0, Color(0, 0, 0, 0.35))
		draw_circle(c, rr - 22.5, Color("f4eedc"))
		if f:
			draw_string(f, c + Vector2(-20, -1), "52 10 00", HORIZONTAL_ALIGNMENT_CENTER, 40.0, 7, Color("2a2218"))
			draw_string(f, c + Vector2(-20, 7), tr("CORREOS"), HORIZONTAL_ALIGNMENT_CENTER, 40.0, 5, Color("6a5a40"))
		draw_arc(c, rr - 22.5, PI * 1.1, PI * 1.6, 12, Color(1, 1, 1, 0.5), 1.0, true)            # el vidrio de la tarjeta
		# el tope de metal: un gancho de níquel con su sombra
		var t := deg_to_rad(TOPE)
		var d := Vector2(cos(t), sin(t))
		var a0 := c + d * (rr - 4.0)
		var a1 := c + d * (r - 2.0)
		draw_line(a0 + Vector2(1, 2), a1 + Vector2(1, 2), Color(0, 0, 0, 0.45), 4.0, true)
		draw_line(a0, a1, Color("6a6a72"), 4.0, true)
		draw_line(a0, a1, Color("e8e8f0"), 1.4, true)
		draw_circle(a1, 2.6, Color("8a8a92"))
		draw_circle(a1 + Vector2(-0.6, -0.6), 1.1, Color(1, 1, 1, 0.8))

	var _agarrado := -1           # índice del agujero que tiene el dedo (-1 = ninguno)
	var _ang0 := 0.0
	var _ultimo_pulso := 0
	var _giro := 0.0              # cuánto lleva girado el dedo (acumulado, puede pasar del tope)

	## Se marca con el dedo: agarras un agujero, arrastras en el sentido del reloj hasta el tope de
	## metal y sueltas. Si sueltas antes del tope, el disco vuelve sin marcar nada.
	func _gui_input(ev: InputEvent) -> void:
		var c := size / 2.0
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed and activo and not girando:
				var rr := minf(size.x, size.y) / 2.0 - 18.0
				var d: Vector2 = ev.position - c
				if absf(d.length() - (rr - 9.5)) > 9.0:
					return
				var mejor := -1
				var dist := 99.0
				for i in 10:
					var a := _angulo(i)
					var p := Vector2(cos(a), sin(a)) * (rr - 9.5)
					if p.distance_to(d) < dist:
						dist = p.distance_to(d)
						mejor = i
				if mejor >= 0 and dist < 9.0:
					agarra.emit()
					_agarrado = mejor
					_ang0 = d.angle()
					_giro = 0.0
					_ultimo_pulso = 0
					Audio.play("trinquete", -6.0, 0.05)
					accept_event()
			elif not ev.pressed and _agarrado >= 0:
				var i := _agarrado
				_agarrado = -1
				var viaje := deg_to_rad(60.0 + 30.0 * i)
				if rot >= viaje - deg_to_rad(9.0):
					rot = viaje
					_volver(_cifra(i))
				else:
					_volver(-1)
				accept_event()
		elif ev is InputEventMouseMotion and _agarrado >= 0:
			# el giro se ACUMULA de a poco (cada movimiento suma su diferencia de ángulo): antes se calculaba
			# con el ángulo absoluto y, en el 0 (330°), pasarse unos grados del tope daba la vuelta entera
			# y el disco volvía a cero sin marcar (Esteban: "el 0 rueda y rueda pero no digita")
			var viaje := deg_to_rad(60.0 + 30.0 * _agarrado)
			var ang := ((ev.position - c) as Vector2).angle()
			_giro += wrapf(ang - _ang0, -PI, PI)
			_ang0 = ang
			rot = clampf(_giro, 0.0, viaje)
			var paso := int(rot / deg_to_rad(30.0))
			if paso > _ultimo_pulso:   # el trinquete: un tic seco por cada número que pasa
				Audio.play("trinquete", -2.0, 0.05)
			_ultimo_pulso = paso
			accept_event()

	## El disco vuelve solo, al ritmo de verdad (10 pulsos por segundo, con el zumbido del regulador y
	## un tic por pulso); si `cifra` >= 0, al llegar marca ese número.
	func _volver(cifra: int) -> void:
		girando = true
		var pulsos := 0 if cifra < 0 else (10 if cifra == 0 else cifra)
		var vuelta := 0.05 + 0.1 * pulsos if pulsos > 0 else 0.2
		if pulsos > 0:
			Audio.play("retorno%d" % pulsos, 0.0, 0.0)
		var tw := create_tween()
		tw.tween_property(self, "rot", 0.0, vuelta).set_trans(Tween.TRANS_LINEAR if pulsos > 0 else Tween.TRANS_SINE)
		tw.tween_callback(func():
			girando = false
			if cifra >= 0:
				digito.emit(cifra))

	## El gesto: la rueda va hasta el tope y vuelve sola, un clic por pulso.
	func girar(cifra: int) -> void:
		if not activo or girando:
			return
		girando = true
		var i := (cifra + 9) % 10
		var viaje := deg_to_rad(60.0 + 30.0 * i)
		var pulsos := 10 if cifra == 0 else cifra
		var ida := 0.14 + 0.035 * i
		var tw := create_tween()
		tw.tween_property(self, "rot", viaje, ida).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		for k in i + 1:   # el trinquete al pasar cada número
			tw.parallel().tween_callback(Audio.play.bind("trinquete", -2.0, 0.05)).set_delay(ida * (k + 0.5) / (i + 1))
		tw.tween_interval(0.06)
		var vuelta := 0.05 + 0.1 * pulsos
		tw.tween_callback(Audio.play.bind("retorno%d" % pulsos, 0.0, 0.0))
		tw.tween_property(self, "rot", 0.0, vuelta)
		tw.tween_callback(func():
			girando = false
			digito.emit(cifra))


## El aparato del panel (v2): el MISMO teléfono de la repisa, de frente y en grande (pintado:
## `telefono_panel` + `telefono_panel_auri`), con el disco del juego encima. El auricular descansa en las
## horquillas; un clic lo levanta (sube, se ladea y se acerca) y el cordón en rulo lo sigue. Abajo, en la
## ventanita, el número que se va marcando. Sin alcancía ni fichas: las llamadas van a la planilla.
## Avisa lo que se toca; no decide nada.
class Aparato extends Control:
	signal auricular
	signal ficha_soltada                  # (ya no hay ficha; queda por compatibilidad)
	const TAM := Vector2(230, 242)
	const OFF := Vector2(0, 14)           # el cuerpo, un poco más abajo: arriba descansa el auricular
	const DISCO_C := Vector2(115, 138)    # el centro del disco (el aro del dibujo, + OFF)
	var descolgado := 0.0:                # 0 = en la horquilla, 1 = en la mano
		set(v):
			descolgado = v
			queue_redraw()
	var numero := "":
		set(v):
			numero = v
			queue_redraw()
	var invita := ""                      # "auricular": respira, para que se note qué se toca
	var hay_ficha := false                # (compatibilidad)
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = TAM

	func _process(d: float) -> void:
		_t += d
		if invita != "":
			queue_redraw()

	## [centro, ángulo, escala] del auricular: en la horquilla o en la mano.
	func _auricular_pose() -> Array:
		var c0 := Vector2(115, 16)
		var c1 := Vector2(122, 2)    # levantado: un poco más arriba, ladeado (la boca hacia el cordón) y más cerca
		return [c0.lerp(c1, descolgado), lerpf(0.0, -0.1, descolgado), 1.0 + 0.1 * descolgado]

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			var po := _auricular_pose()
			var l: Vector2 = (ev.position - po[0]).rotated(-po[1]) / po[2]
			if absf(l.x) < 100.0 and absf(l.y) < 30.0:
				auricular.emit()
				accept_event()

	func _draw() -> void:
		var base := Estilo.objeto("telefono_panel")
		var auri := Estilo.objeto("telefono_panel_auri")
		var po := _auricular_pose()
		# el cordón en rulo: sale del costado izquierdo del cuerpo y llega a la copa de la boca del auricular
		var punta: Vector2 = po[0] + Vector2(-73, 22).rotated(po[1]) * po[2]
		var a := Vector2(20, 190)
		var ctrl := Vector2(-6, 120).lerp(Vector2(-4, 70), descolgado)
		var prev := Vector2.ZERO
		var n := 120
		for i in n + 1:
			var t := float(i) / n
			var p := a.lerp(ctrl, t).lerp(ctrl.lerp(punta, t), t)
			var dirv := (ctrl.lerp(punta, t) - a.lerp(ctrl, t)).normalized()
			var nn := Vector2(-dirv.y, dirv.x)
			var fase := t * TAU * 22.0
			var q := p + nn * sin(fase) * 3.2 + dirv * cos(fase) * 0.9
			if i > 0:
				draw_line(prev + Vector2(1.5, 2.5), q + Vector2(1.5, 2.5), Color(0, 0, 0, 0.18), 2.8, true)
				draw_line(prev, q, Color("060508"), 3.0, true)
				draw_line(prev, q, Color("141318").lerp(Color("4a4954"), clampf(cos(fase), 0.0, 1.0)), 1.6, true)
			prev = q
		if base:
			draw_texture_rect(base, Rect2(OFF, Vector2(230, 228)), false)
		# la ventanita del número marcado
		var f := Estilo.fuente(Estilo.F_MAQUINA)
		if f:
			var tx := numero
			while tx.length() < 6:
				tx += "_"
			draw_string(f, Vector2(80, 220.5), "%s %s %s" % [tx.substr(0, 2), tx.substr(2, 2), tx.substr(4, 2)], HORIZONTAL_ALIGNMENT_CENTER, 70, 8, Color("2a2218"))
		# el auricular, con su sombra (más lejos cuanto más alto) y el respiro que invita a tomarlo
		if auri:
			var tam := Vector2(200, 58) * float(po[2])
			draw_set_transform(po[0] + Vector2(3, 6) + Vector2(6, 12) * descolgado, po[1], Vector2.ONE)
			draw_texture_rect(auri, Rect2(-tam / 2.0, tam), false, Color(0, 0, 0, 0.32 - 0.12 * descolgado))
			draw_set_transform(po[0], po[1], Vector2.ONE)
			var brillo := 1.0 + (0.18 * (0.5 + 0.5 * sin(_t * 3.0)) if invita == "auricular" else 0.0)
			draw_texture_rect(auri, Rect2(-tam / 2.0, tam), false, Color(brillo, brillo, brillo))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var _aparato: Aparato
var _disco: Disco
var _conv: Conversacion
var _planilla: PanelContainer
var _planilla_txt: RichTextLabel
var _guia: Control
var _persona_guia := ""      # por quién preguntar si se llamó desde un renglón de la guía
var _nombres: HFlowContainer
var _caja_pregunta: Control
var _carta := ""
var _numero := ""
var _fase := "colgado"        # colgado · descolgado · tono · llamando · hablando
var _lugar := ""
var _cobrada := false         # la ficha de esta llamada ya se la tragó el aparato
var _voz := "voz"             # el murmullo de quien contesta: "voz" (mujer) o "vozh" (hombre), según barrio.json
var _cola: Array[int] = []      # cifras pendientes (el tarjetero marca solo, una tras otra)


func _init(carta_id: String = "") -> void:
	_carta = carta_id
	add_theme_constant_override("separation", 10)
	var izq := VBoxContainer.new()
	izq.add_theme_constant_override("separation", 4)
	add_child(izq)
	var aire := Control.new()   # aire arriba: el auricular levantado no tapa el título del panel
	aire.custom_minimum_size = Vector2(0, 14)
	izq.add_child(aire)
	_aparato = Aparato.new()
	_aparato.auricular.connect(_tocar_auricular)
	izq.add_child(_aparato)
	# la planilla de llamadas (en vez de la alcancía de fichas): lo que contestan se anota
	# solo, a lápiz, y Correos lo descuenta en la Madrugada
	_planilla = PanelContainer.new()
	_planilla.custom_minimum_size = Vector2(230, 0)
	Dibujo.vestir_papel(_planilla, Color("eee6cc"), 23, "lisa", 4.0)
	izq.add_child(_planilla)
	_planilla_txt = RichTextLabel.new()
	_planilla_txt.bbcode_enabled = true
	_planilla_txt.fit_content = true
	_planilla_txt.autowrap_mode = TextServer.AUTOWRAP_OFF   # (sin ancho al principio, envolvía letra por letra y estiraba el panel)
	_planilla_txt.scroll_active = false
	_planilla_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_planilla.add_child(_planilla_txt)
	_pintar_planilla()
	_disco = Disco.new()
	_disco.position = Aparato.DISCO_C - Vector2(64, 64)
	_disco.size = Vector2(128, 128)
	_disco.digito.connect(_al_marcar)
	# (playtest 15-oct M-2: «es confuso tener que agarrar el auricular primero»): se marca directo; al tomar el
	# disco (o teclear), el auricular se levanta solo, con su tono, como cuando se llama desde la guía
	_disco.agarra.connect(func(): if _fase == "colgado": _descolgar())
	_aparato.add_child(_disco)

	# (Esteban: "la guía junto al teléfono"): a la derecha, la GUÍA de 1979 abierta, con el
	# número de cada casa (tocarlo lo marca solo y lo consulta con la carta) y al pie lo anotado a lápiz
	# (las casas de la libreta); abajo, en papel, lo que se oye y, cuando contestan, por quién preguntar.
	var der := VBoxContainer.new()
	der.add_theme_constant_override("separation", 4)
	der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(der)
	var con_guia := Juego.noche >= int(Datos.Parser.NOCHE_HERRAMIENTA["guia"])
	_guia = PanelGuia.new(_carta, true, con_guia)
	_guia.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_guia.llamar.connect(_llamar_desde_guia)
	_guia.aviso.connect(func(t): aviso.emit(t))
	_guia.ver_en_mapa.connect(func(l): ver_en_mapa.emit(l))
	der.add_child(_guia)
	var papel := PanelContainer.new()
	papel.custom_minimum_size = Vector2(0, 108)
	Dibujo.vestir_papel(papel, Color("ece3c8"), 17, "arrancada", 5.0)
	der.add_child(papel)
	var cuerpo := VBoxContainer.new()
	cuerpo.add_theme_constant_override("separation", 2)
	papel.add_child(cuerpo)
	_conv = Conversacion.new()
	_conv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_conv.custom_minimum_size = Vector2(0, 92)
	cuerpo.add_child(_conv)
	# por quién preguntar: aparece solo cuando contestan (la persona de la guía primero, luego la carta)
	_caja_pregunta = VBoxContainer.new()
	cuerpo.add_child(_caja_pregunta)
	_nombres = HFlowContainer.new()
	_nombres.add_theme_constant_override("h_separation", 4)
	_nombres.add_theme_constant_override("v_separation", 3)
	_caja_pregunta.add_child(_nombres)
	_armar_nombres()
	_conv.nota(tr("Marca el número (el auricular se levanta solo). Si contestan, la llamada queda en la planilla (%s; se descuenta en la Madrugada).") % Hud.formato_pesos(int(Juego.tuning["ficha"])))
	_pintar()



## Las tarjetitas de por quién preguntar: si se llamó desde la guía, esa persona primero; luego los nombres
## que trae la carta de la mesa (sin repetir).
func _armar_nombres() -> void:
	for c in _nombres.get_children():
		c.queue_free()
	var lista: Array = []
	if _persona_guia != "":
		lista.append(_persona_guia)
	# (playtest 15-oct: «me daba 2 opciones de Gladys Soto»): un nombre de la carta que es la misma persona que la del
	# renglón de la guía («Gladys Soto» / «Gladys Soto Cárcamo») no se repite
	var de_la_guia: Array = Juego.personas_que_calzan(_persona_guia) if _persona_guia != "" else []
	for n in Juego.nombres_de_carta(_carta):
		var misma := Juego.personas_que_calzan(str(n)).any(func(id): return id in de_la_guia)
		if not (str(n) in lista) and not misma:
			lista.append(str(n))
	for n in Juego.nombres_de_libreta():   # (18-oct) lo que Eliseo anotó en una página que ya abriste
		if not (str(n) in lista):
			lista.append(str(n))
	for n in lista:
		var b := _tarjeta(tr("¿Está %s?") % n if n == _persona_guia else str(n), Color("f6efd9"))
		b.pressed.connect(func(): preguntar(str(n)))
		_nombres.add_child(b)
	_ajustar_conv.call_deferred()


## (26-oct, Esteban: «la etiqueta de Rubén se ve cortada por abajo: hay demasiados nombres») cada fila de tarjetitas de más le quita
## su alto a lo que se oye, en vez de empujar la planilla fuera de la ventana.
func _ajustar_conv() -> void:
	if not is_inside_tree() or _nombres == null:
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var una_fila := 22.0
	var extra := maxf(_nombres.get_combined_minimum_size().y - una_fila, 0.0)
	_conv.custom_minimum_size.y = maxf(70.0 - 2.5 * extra, 36.0)


## Un renglón de la guía (o un número anotado a lápiz): todo el ritual solo, y se pregunta por esa persona.
func _llamar_desde_guia(fono: String, persona: String) -> void:
	if _fase in ["llamando", "hablando"] or _disco.girando or _numero != "":
		return
	_persona_guia = persona
	llamar_a_tarjeta(fono)

## Una tarjetita de cartulina con texto a máquina (un nombre, o un número del tarjetero).
func _tarjeta(t: String, papel: Color) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var n := Estilo.hoja(papel, 3)
	var h := Estilo.hoja(papel.lightened(0.25), 3)
	var dis := Estilo.hoja(papel.darkened(0.25), 3)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", dis)
	b.add_theme_stylebox_override("disabled", dis)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, Color("2a2218"))
	b.add_theme_color_override("font_disabled_color", Color(0.16, 0.13, 0.09, 0.45))
	Estilo.poner_fuente(b, Estilo.F_MAQUINA, 8)
	b.mouse_entered.connect(func(): if not b.disabled: Audio.play("papel_tap", -16.0, 0.1))
	return b


func _rotulo(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", Color("d9c79a"))
	Estilo.poner_fuente(l, Estilo.F_MAQUINA, 7)
	return l


## Lo que se oye, como subtítulos de verdad (guía de accesibilidad de juegos: quién habla siempre con
## su nombre al principio, los sonidos aparte entre corchetes, nada de onomatopeyas mezcladas):
##   TÚ          Buenas noches, disculpe la hora. ¿Vive ahí Teresa?        (tinta azul)
##   AROMOS 6    ¿Aló? Diga, diga.                                         (tinta roja)
##               [ de fondo, un gallo ]                                    (gris, chico)
const C_TU := "2f4f8a"
const C_ELLOS := "8a2e1e"
const C_SONIDO := "8a7a5a"


## Un sonido (lo que no es habla): centrado, chico, gris y entre corchetes.
## (auditoría 17-oct, A-17) Lo que se describe entre paréntesis en una llamada también SUENA, además de leerse como
## subtítulo (quien no puede oírlo lo lee igual). La primera palabra clave que aparezca decide el sonido.
const SONIDOS_DE_LLAMADA := [
	["tren", "tren_lejano", -6.0], ["respira", "respiracion", -3.0], ["estática", "estatica", -9.0],
	["trueno", "ev_trueno", -8.0], ["gallo", "gallo", -10.0],
]


## La palabra clave de cada sonido, en el idioma activo (escrita aquí con tr() para que llegue a la traducción).
func _palabra(k: String) -> String:
	# TL: one keyword per sound, as it appears inside the parentheses of the call subtitles (lowercase)
	return {"tren": tr("tren"), "respira": tr("respira"), "estática": tr("estática"), "trueno": tr("trueno"), "gallo": tr("gallo")}.get(k, k)


func _sonido(t: String) -> void:
	_conv.sonido(t)
	var bajo := t.to_lower()
	for par in SONIDOS_DE_LLAMADA:
		if _palabra(str(par[0])).to_lower() in bajo or str(par[0]) in bajo:   # (la palabra, en el idioma del subtítulo)
			Audio.play(str(par[1]), float(par[2]), 0.0)
			break


## Alguien habla: lo de la otra casa, globo a la izquierda con su nombre; lo tuyo, a la derecha en azul.
## `voz`: aparece letra a letra con el murmullo de la voz por el auricular.
func _habla(quien: String, t: String, voz: bool) -> void:
	_conv.habla(quien, t, _voz if voz and quien != "TÚ" else "")


## Un texto de los datos ("—¿Aló? (De fondo, un gallo.) ¡Cállate, tú!"): lo que va entre paréntesis
## es sonido y va aparte; las comillas y la raya del diálogo sobran (ya dice quién habla).
func _oir(quien: String, crudo: String) -> void:
	var sonidos: Array = []
	var dicho := crudo
	var re := RegEx.create_from_string("[(（]([^)）]*)[)）]")   # (también los de ancho completo: chino, japonés, coreano)
	for m in re.search_all(crudo):
		sonidos.append(m.get_string(1).strip_edges().trim_suffix("."))
	dicho = re.sub(dicho, "", true)
	dicho = dicho.replace("«", "").replace("»", "").replace("“", "").replace("”", "").replace("„", "").replace("  ", " ")   # (las comillas de cada idioma).strip_edges().trim_prefix("—").strip_edges()
	if dicho != "":
		_habla(quien, dicho, true)
	for so in sonidos:
		_sonido(so.substr(0, 1).to_lower() + so.substr(1))


## Una línea de los `lineas` de una llamada rara: «TÚ: …» es lo que dice el cartero (va a la derecha); el resto se oye.
func _linea(quien: String, crudo: String) -> void:
	if crudo.begins_with("TÚ:"):
		_habla("TÚ", crudo.trim_prefix("TÚ:").strip_edges(), false)
	else:
		_oir(quien, crudo)


## Todo lo que se ha oído, en texto (para las pruebas y el log).
func texto_oido() -> String:
	return _conv.texto()


## La planilla de llamadas: un renglón a lápiz por cada llamada que contestaron esta noche.
func _pintar_planilla() -> void:
	if _planilla_txt == null:
		return
	var maq := Estilo.fuente(Estilo.F_MAQUINA)
	var lap := Estilo.fuente(Estilo.F_ELISEO)
	var t := "[font=%s][font_size=7][color=#3a2a18]%s[/color][/font_size][/font]" % [maq.resource_path, tr("PLANILLA DE LLAMADAS · OF. DE CORREOS  ·  %s c/u") % Hud.formato_pesos(int(Juego.tuning["ficha"]))]
	# alto FIJO: solo las 2 últimas a la vista; con más, el panel se salía de la pantalla.
	# La lista entera, al pasar el ratón.
	var n := Juego.planilla.size()
	var todas := PackedStringArray()
	for i in n:
		var ll: Dictionary = Juego.planilla[i]
		var donde := _quien(str(ll.get("lugar", ""))).capitalize() if str(ll.get("lugar", "")) != "" else tr("¿?")
		var num := str(ll.get("numero", "")).replace(" ", "")
		if num.length() == 6:   # "52 67 06", como en la guía
			num = "%s %s %s" % [num.substr(0, 2), num.substr(2, 2), num.substr(4, 2)]
		todas.append("%d.  %s  ·  %s" % [i + 1, num, donde])
	if n > 2:
		t += "[font=%s][font_size=8][color=#6a6a80]   %s[/color][/font_size][/font]" % [lap.resource_path, tr("(+%d antes)") % (n - 2)]
	for i in range(maxi(n - 2, 0), n):
		t += "\n[font=%s][font_size=10][color=#2a2e48]%s[/color][/font_size][/font]" % [lap.resource_path, todas[i]]
	_planilla.tooltip_text = "\n".join(todas)
	if n == 0:
		t += "\n[font=%s][font_size=10][color=#6a6a80]%s[/color][/font_size][/font]" % [lap.resource_path, tr("(ninguna todavía)")]
	_planilla_txt.text = t


## Lo que el lugar marcado se llama en el subtítulo: su dirección corta, en mayúsculas.
func _quien(lugar: String) -> String:
	if lugar == "":
		return tr("VOZ")
	var d := Datos.direccion(lugar)
	for pre in ["Pasaje ", "Calle ", "Av. ", "Los ", "Las ", "La "]:
		d = d.trim_prefix(pre)
	return d.to_upper()


func _pintar() -> void:
	_disco.activo = _fase in ["tono", "colgado"]
	var hablando := _fase == "hablando"
	for b in _nombres.get_children():
		if b is Button:
			b.disabled = not hablando
	_caja_pregunta.visible = hablando
	_aparato.numero = _numero
	_aparato.invita = "auricular" if _fase == "colgado" else ""
	_aparato.queue_redraw()


# ------------------------------------------------------------------ la llamada

func _tocar_auricular() -> void:
	if _fase == "colgado":
		_descolgar()
	else:
		colgar()


func _descolgar() -> void:
	_fase = "tono"   # (sin ficha) se levanta y hay tono de marcar
	_numero = ""
	_cobrada = false
	Audio.play("descolgar", 0.0, 0.03)
	create_tween().tween_property(_aparato, "descolgado", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_callback(func(): if _fase == "tono" and _numero == "": Audio.play("tono", -6.0, 0.0))
	_sonido(tr("tono de marcar"))
	_pintar()


## (De cuando había fichas.) Deja el teléfono listo para marcar: levantado y con tono.
func meter_ficha() -> void:
	if _fase == "colgado":
		_descolgar()


## Una tarjeta del tarjetero: todo el ritual solo (levantar, ficha, marcar), sin apuro, para verlo.
func llamar_a_tarjeta(fono: String) -> void:
	if _fase in ["llamando", "hablando"] or _disco.girando or _numero != "":
		return
	var tw := create_tween()
	if _fase == "colgado":
		tw.tween_callback(_descolgar)
		tw.tween_interval(0.7)
	tw.tween_callback(func():
		if _fase == "tono" and _numero == "":
			marcar_numero(fono))


func _al_marcar(cifra: int) -> void:
	if _fase != "tono":
		return
	_numero += str(cifra)
	_pintar()
	if _numero.length() >= CIFRAS:
		_cola.clear()
		_llamar_a(_numero, true)
	elif not _cola.is_empty():
		_disco.girar(_cola.pop_front())


## Marca un número entero. `animado`: con el disco (tarjetero); si no, de golpe (pruebas).
func marcar_numero(digitos: String, animado: bool = true) -> void:
	if _fase != "tono":
		return
	_numero = ""
	if animado:
		_cola.clear()
		for ch in digitos:
			_cola.append(int(ch))
		_disco.girar(_cola.pop_front())
	else:
		_numero = digitos
		_pintar()
		_llamar_a(digitos, false)


func _llamar_a(digitos: String, con_espera: bool) -> void:
	_fase = "llamando"
	_pintar()
	var r: Dictionary = Juego.marcar(digitos)
	SessionLog.log_event("LLAMADA", "%s · %s · %s" % [digitos, r["lugar"], r["estado"]])
	if not con_espera:
		_atiende(r)
		return
	var tw := create_tween()
	tw.tween_callback(func(): Audio.play("central", -4.0, 0.0))   # los relés de la central buscando la línea
	tw.tween_interval(1.1)
	tw.tween_callback(_sonido.bind(tr("está sonando allá")))
	var veces := 2 if r["estado"] in ["contesta", "nadie"] else 1
	for k in veces:
		tw.tween_callback(func(): Audio.play("llamada", -4.0, 0.0))
		tw.tween_interval(2.6)   # el "llamando" chileno: un segundo sonando y una pausa larga
	tw.tween_callback(_atiende.bind(r))


## Contestan (o no). Si alguien levanta, el aparato se traga la ficha (clonc); si no, la devuelve.
func _atiende(r: Dictionary) -> void:
	if _fase != "llamando":   # colgaste mientras sonaba
		return
	if r["estado"] == "rareza":
		_atiende_rareza(r)
		return
	if r["contestan"]:
		Audio.play("contestan", 0.0, 0.03)   # alguien levanta allá
		_voz = "vozh" if str(Datos.lugar(str(r["lugar"])).get("voz", "m")) == "h" else "voz"
		_cobrada = Juego.anotar_llamada(_numero, str(r["lugar"]))
		_sonido(tr("contestan · la llamada queda en la planilla"))
		_pintar_planilla()
		llamada_hecha.emit()
		_oir(_quien(r["lugar"]) if r["estado"] == "contesta" else tr("VOZ"), str(r["texto"]))
	else:
		_sonido(_sin_puntos(str(r["texto"])))
	if r["estado"] == "contesta" and _cobrada:
		_lugar = r["lugar"]
		_fase = "hablando"
		_armar_nombres()
		_pintar()
	elif r["contestan"]:
		_sonido(tr("número equivocado · cuelgas"))
		_colgar_aparato(false)
	else:
		_sonido("cuelgas")
		_colgar_aparato(false)


## 79 79 79 (no está en la guía): quien hizo el juego, muy cortito (dice sus líneas, con lo que contesta el cartero entre medio) y se
## corta. Regala la foto de su gata a la lata y no cobra la llamada. Si cuelgas antes, se queda ahí.
func _atiende_rareza(r: Dictionary) -> void:
	Audio.play("contestan", 0.0, 0.03)
	_voz = "vozh" if str(r.get("voz", "")) == "grave" else "voz"   # (secretos.json: `voz`; el nombre de quien habla va traducido)
	var id := str(r.get("id", ""))
	if id == "":   # la del 79 79 79
		Juego.llamo_1979 = true
		Juego.recibir_recuerdo("gata")   # la foto de la gata, a la lata en el momento (no es una llamada de trabajo: no se cobra)
		SessionLog.log_event("LLAMADA_1979", "")
	else:   # (E4) uno de los números raros anotados por ahí: contesta una sola vez y no cobra
		Juego.secretos_llamados[id] = true
		SessionLog.log_event("LLAMADA_RAYADA", id)
	llamada_hecha.emit()
	_fase = "colgando"
	_pintar()
	var tw := create_tween()
	for li in r["lineas"]:
		tw.tween_callback(func(): if _fase == "colgando": _linea(str(r["quien"]), str(li)))
		tw.tween_interval(1.2 + str(li).length() / 28.0)
	tw.tween_callback(func():
		if _fase == "colgando":
			if id == "":
				_sonido(tr("la foto va a la lata de recuerdos"))
			Audio.play("estatica_clic", -6.0, 0.0)
			Audio.play("tono_viejo", -8.0, 0.0))
	tw.tween_interval(2.0)
	tw.tween_callback(func(): if _fase == "colgando": _colgar_aparato(false))


## (E4) La única vez que el teléfono suena solo: se levanta el auricular y se oye lo que hay (`lineas`); después se
## cuelga. No va a la planilla (no la hiciste tú).
func contestar_entrante(r: Dictionary) -> void:
	_fase = "colgando"
	_numero = ""
	Audio.play("descolgar", 0.0, 0.03)
	create_tween().tween_property(_aparato, "descolgado", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pintar()
	var tw := create_tween()
	tw.tween_interval(0.5)
	for li in r.get("lineas", []):
		tw.tween_callback(func(): if _fase == "colgando": _oir(str(r.get("quien", "")), str(li)))
		tw.tween_interval(1.4 + str(li).length() / 26.0)
	tw.tween_callback(func(): if _fase == "colgando": Audio.play("tono_viejo", -10.0, 0.0))
	tw.tween_interval(1.6)
	tw.tween_callback(func(): if _fase == "colgando": _colgar_aparato(false))

## Un texto de narración pasado a subtítulo de sonido: sin el punto final y en minúscula.
func _sin_puntos(t: String) -> String:
	t = t.strip_edges().trim_suffix(".")
	return t.substr(0, 1).to_lower() + t.substr(1)


## Preguntar por alguien en la casa que contestó (la ficha ya está pagada). Sin `consulta`, lo escrito.
func preguntar(consulta: String = "") -> void:
	if _fase != "hablando":
		return
	if consulta.strip_edges().length() < 3:
		_sonido(tr("elige una tarjeta: por quién preguntas"))
		return
	_habla("TÚ", tr("Buenas noches, disculpe la hora. ¿Vive ahí %s?") % consulta, false)
	var r: Dictionary = Juego.preguntar(consulta, _lugar, _carta)
	SessionLog.log_event("PREGUNTA", "%s · %s · %s" % [_lugar, consulta, r["texto"]])
	_oir(_quien(_lugar), str(r["texto"]))
	# (playtest 15-oct M-1: «cortar así, sin más, es raro: soy un cartero, no un asesino»): das las gracias, dices
	# quién eres, y la casa se despide a su manera (`despide` en barrio.json). Recién ahí se cuelga
	var l: Dictionary = Datos.lugar(_lugar)
	if l.has("contesta") and not l.get("residentes", []).is_empty():
		if r.get("vive", false):
			_habla("TÚ", tr("Muchas gracias. Es del Correo: estoy confirmando una dirección. Buenas noches."), false)
		elif r.get("anotado", false) or r.get("rumor", false):
			_habla("TÚ", tr("Ah, muchas gracias. Es del Correo, nomás. Buenas noches."), false)
		else:
			_habla("TÚ", tr("Disculpe la molestia. Es del Correo. Buenas noches."), false)
		_oir(_quien(_lugar), str(l.get("despide", tr("—Ya, buenas noches."))))
	if r.get("anotado", false):
		_sonido(tr("anotado en un papelito, detrás del destino: se le puede atar un hilo"))
	elif r.get("rumor", false):
		_sonido(tr("lo de la Nena es de oídas: no se anota"))
	_fase = "colgando"
	_pintar()
	var tw := create_tween()
	tw.tween_interval(maxf(1.4, _conv.resto() + 1.2))   # se cuelga cuando terminaron de hablar (y un respiro)
	tw.tween_callback(func():
		_colgar_aparato(false))
	llamada_hecha.emit()


func colgar() -> void:
	if _fase == "colgado":
		return
	_cola.clear()
	_sonido("cuelgas")
	_colgar_aparato(false)


## El auricular vuelve a la horquilla (golpe seco); si la ficha no se cobró, cae de vuelta al platito.
func _colgar_aparato(devuelve: bool) -> void:
	Audio.play("colgar", 0.0, 0.03)
	_fase = "colgado"
	_numero = ""
	_lugar = ""
	_persona_guia = ""
	_cobrada = false
	create_tween().tween_property(_aparato, "descolgado", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_pintar()


func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or not (_fase in ["tono", "colgado"]) or _disco.girando:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.unicode >= 48 and ev.unicode <= 57:
		if _fase == "colgado":
			_descolgar()
		_disco.girar(ev.unicode - 48)
		get_viewport().set_input_as_handled()


## LO QUE SE OYE, anotado como un LIBRETO en una hoja de cuaderno ("que no parezca
## WhatsApp"; antes: "que se entienda súper fácil quién habla o las acciones"). Lo investigado (subtítulos de
## Xbox y guías de accesibilidad de juegos): quién habla con NOMBRE y color (nunca solo color), los sonidos
## aparte y entre corchetes, buen contraste. El formato es el del guion de radioteatro: a la izquierda del
## margen rojo, en mayúsculas de máquina, quién habla (la casa en rojo, TÚ en azul); a la derecha, lo
## dicho, en la tinta de cada uno; los sonidos, en gris y entre corchetes, sangrados; las indicaciones, en
## lápiz tenue. Lo de ellos aparece letra a letra con su voz por el auricular.
class Conversacion extends ScrollContainer:
	const MARGEN := 58.0       # el ancho de la columna de nombres (hasta la raya roja)
	var _lista: VBoxContainer
	var _ultimo := ""          # quién habló último (el nombre no se repite)
	var _textos: Array = []
	# (playtest 15-oct: «calcular mejor el tiempo de los subtítulos; que el scroll siga al texto»): lo que se agrega
	# hace COLA (cada línea empieza cuando terminó de escribirse la anterior) y el scroll sigue a lo último escrito,
	# salvo que el jugador lo suba a mano (si lo vuelve a bajar hasta el final, sigue de nuevo)
	const LETRAS_POR_SEG := 24.0   # (20-oct) 28 → 24: las llamadas largas no daban tiempo de leer
	var _libre_en := 0.0       # (s) cuándo termina de escribirse lo que ya está en cola
	var _seguir := true
	var _auto := -1            # el último scroll que puso el seguimiento (para no confundirlo con el del jugador)

	func _init() -> void:
		horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		Estilo.barra_laton(self)
		_lista = VBoxContainer.new()
		_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lista.add_theme_constant_override("separation", 2)
		add_child(_lista)
		get_v_scroll_bar().value_changed.connect(func(v: float):
			if int(v) == _auto:
				return
			var sb := get_v_scroll_bar()
			_seguir = v >= sb.max_value - sb.page - 4.0)
		draw.connect(func():   # la raya roja del margen, como en un cuaderno
			draw_line(Vector2(MARGEN + 3.5, 0), Vector2(MARGEN + 3.5, size.y), Color(0.75, 0.2, 0.15, 0.35), 1.0))

	func texto() -> String:
		return "\n".join(_textos)

	## Cuánto falta (s) para que termine de escribirse todo lo que está en cola.
	func resto() -> float:
		return maxf(0.0, _libre_en - Time.get_ticks_msec() / 1000.0)

	func _process(_d: float) -> void:
		if not _seguir:
			return
		var sb := get_v_scroll_bar()
		var fin := int(clampf(_fin_escrito() - sb.page + 6.0, 0.0, maxf(sb.max_value - sb.page, 0.0)))
		if scroll_vertical != fin:
			_auto = fin
			scroll_vertical = fin

	## (20-oct, Esteban: «la barra baja al final al instante y no da tiempo a leer») Hasta dónde llega lo ya ESCRITO: una línea
	## larga ocupa su alto entero desde que empieza, pero el scroll sigue las letras que ya salieron, no el final de la línea.
	func _fin_escrito() -> float:
		var y := 0.0
		for fila in _lista.get_children():
			if not (fila as Control).visible:
				continue
			var h: float = (fila as Control).size.y
			var tipeando := false
			if fila.get_child_count() > 1 and fila.get_child(1) is Label:
				var l := fila.get_child(1) as Label
				if l.visible_characters >= 0 and l.visible_characters < l.text.length():
					tipeando = true
					h = float(l.get_visible_line_count()) * (l.get_line_height() + 1.0) if l.visible_characters > 0 else 0.0
			y = (fila as Control).position.y + h
			if tipeando:
				break
		return y

	func nota(t: String) -> void:
		var l := _etiqueta(t, Estilo.F_MANO, 10, Color(0.35, 0.3, 0.22, 0.7))
		_agregar(_fila("", l), 0.2)
		_textos.append(t)
		_ultimo = ""

	func sonido(t: String) -> void:
		var l := _etiqueta("[ %s ]" % t, Estilo.F_MAQUINA, 7, Color(0.42, 0.37, 0.28, 0.9))
		_agregar(_fila("", l), 0.35)
		_textos.append("[ %s ]" % t)
		_ultimo = ""

	## Una línea del libreto: `quien` "TÚ" (azul) o el nombre de la casa (rojo). `voz`: el murmullo
	## mientras aparece letra a letra ("" = de golpe).
	func habla(quien: String, t: String, voz: String) -> void:
		var tuyo := quien == "TÚ"
		var l := _etiqueta(t, Estilo.F_MANO, 11, Color("1f3a7a") if tuyo else Color("2a2016"))
		var fila := _fila((tr("TÚ") if tuyo else quien) if quien != _ultimo else "", l, Color("2f4f9a") if tuyo else Color("9a2e1e"))
		_ultimo = quien
		var letra_a_letra := voz != "" and is_inside_tree() and not Ajustes.texto_de_golpe
		var total := t.length()
		var espera := _agregar(fila, (total / LETRAS_POR_SEG if letra_a_letra else 0.2) + 0.35)
		_textos.append("%s: %s" % [tr("TÚ") if tuyo else quien, t])
		if letra_a_letra:
			l.visible_characters = 0
			var tw := create_tween()
			tw.tween_interval(espera)
			tw.tween_method(func(v: float):
				var n := int(v)
				if n != l.visible_characters:
					if n / 4 != l.visible_characters / 4:
						Audio.play(voz, -6.0, 0.06)
					l.visible_characters = n, 0.0, float(total), total / LETRAS_POR_SEG)
			tw.tween_callback(func(): l.visible_characters = -1)

	## [nombre | lo dicho]: el nombre a la izquierda del margen, alineado a la derecha.
	func _fila(nombre: String, cuerpo: Label, col := Color.BLACK) -> HBoxContainer:
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 9)
		var nom := _etiqueta(nombre, Estilo.F_MAQUINA, 7, col)
		nom.custom_minimum_size = Vector2(MARGEN, 0)
		nom.autowrap_mode = TextServer.AUTOWRAP_OFF
		nom.clip_text = true
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER   # a la altura de la primera línea de lo dicho
		nom.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		nom.custom_minimum_size.y = 18
		fila.add_child(nom)
		cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(cuerpo)
		return fila

	func _etiqueta(t: String, fuente: String, tam: int, col: Color) -> Label:
		var l := Label.new()
		l.text = t
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_color_override("font_color", col)
		Estilo.poner_fuente(l, fuente, tam)
		return l

	## Agrega una fila a la cola: aparece cuando terminó lo anterior y ocupa `dura` segundos. Devuelve cuánto espera.
	func _agregar(c: Control, dura: float) -> float:
		_lista.add_child(c)
		_seguir = true   # algo nuevo: se vuelve a seguir
		var espera := resto() if is_inside_tree() and not Ajustes.texto_de_golpe else 0.0
		if espera > 0.0:
			c.visible = false
			get_tree().create_timer(espera).timeout.connect(func(): if is_instance_valid(c): c.visible = true)
		_libre_en = Time.get_ticks_msec() / 1000.0 + espera + dura
		return espera
