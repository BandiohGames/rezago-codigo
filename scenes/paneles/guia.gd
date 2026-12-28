extends VBoxContainer
## Panel GUÍA TELEFÓNICA DE 1979 (noche 2 en adelante, en el atril): una página de guía de verdad.
## Papel amarillento, cabecera negra, cada abonado en un renglón (APELLIDO en negrita, el nombre, los
## puntos guía y la dirección) y un índice alfabético en el canto derecho. Con un sobre en la mesa, un
## clic en un renglón lo consulta con esa carta (si la carta se relaciona con él, se anota en Notas).
## La flecha del renglón muestra en el mapa qué hay HOY en esa dirección; si la casa ya no existe, lo
## dice (la guía es de 1979: que esté desactualizada es parte de la pista). Toda consulta va al log.

signal aviso(texto: String)
signal ver_en_mapa(lugar_id: String)
## (en el teléfono) tocar un número: llamarlo. `persona`: por quién preguntar ("" si no se sabe).
signal llamar(fono: String, persona: String)

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const C_PAPEL := Color("f1d95a")   # amarillo de las páginas amarillas
const C_TINTA := Color("3a2a12")

var _carta_id: String
var _en_telefono := false
var _estado: Label
var _scroll: ScrollContainer
var _lista: VBoxContainer
var _filas: Array = []


## Un renglón de la guía: APELLIDO (negrita), nombre, puntos guía y la dirección a la derecha.
class Fila extends Button:
	var apellido := ""
	var nombre := ""
	var direccion := ""
	var fono := ""          # (en el teléfono) el número de esa casa: la línea queda con la casa

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		clip_text = true
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(0, 16)
		for e in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(e, StyleBoxEmpty.new())
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			add_theme_color_override(c, Color(0, 0, 0, 0))
		mouse_entered.connect(func():
			Audio.play("hover", -8.0, 0.12)
			queue_redraw())
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		if is_hovered():
			draw_rect(Rect2(0, 1, size.x, size.y - 2), Color(0.8, 0.12, 0.1, 0.14))
		draw_line(Vector2(0, size.y - 0.5), Vector2(size.x, size.y - 0.5), Color(0.25, 0.2, 0.05, 0.22), 1.0)
		var f := Estilo.fuente(Estilo.F_MAQUINA)
		if f == null:
			return
		var y := size.y - 4.5
		var tinta := Color("a01818") if is_hovered() else C_TINTA
		draw_string(f, Vector2(2, y), apellido, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, tinta)
		draw_string(f, Vector2(2.6, y), apellido, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, tinta)   # negrita a mano
		var x := 4.0 + f.get_string_size(apellido, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 3.0
		draw_string(f, Vector2(x, y), nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, tinta)
		x += f.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 2.0
		var ancho_fono := 0.0
		if fono != "":   # el número, a la derecha, en tinta azul de lápiz (lo que se marca)
			ancho_fono = f.get_string_size(fono, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 6.0
			draw_string(f, Vector2(size.x - ancho_fono + 4.0, y), fono, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("1c3d8e") if not is_hovered() else Color("a01818"))
		var ancho_dir := f.get_string_size(direccion, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
		var x_dir := size.x - ancho_dir - 2.0 - ancho_fono
		var p := x
		while p < x_dir - 4.0:   # los puntos guía
			draw_circle(Vector2(p, y - 1.0), 0.45, Color(C_TINTA.r, C_TINTA.g, C_TINTA.b, 0.55))
			p += 3.0
		draw_string(f, Vector2(x_dir, y), direccion, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, tinta)


## El papel de la página: amarillo, con el grano y las orillas un poco tostadas.
## (playtest 15-oct D-4) Lo que otros anotaron en la guía, como en las de verdad: un número a lápiz pasta o a lápiz,
## torcido, metido entre dos renglones, contra el margen. Son los números raros de `secretos.json` con `en: guia`.
class Garabato extends Control:
	const TINTAS := {"pasta_azul": Color(0.12, 0.2, 0.55, 0.85), "pasta_roja": Color(0.68, 0.1, 0.1, 0.8),
		"lapiz": Color(0.3, 0.28, 0.26, 0.6), "lapiz_fuerte": Color(0.2, 0.19, 0.18, 0.8)}
	var texto := ""
	var tinta := "lapiz"
	var giro := 0.0
	var corrido := 0.0   # de 0 (pegado al lomo) a 1 (contra el canto)

	func _init() -> void:
		custom_minimum_size = Vector2(0, 13)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var f := Estilo.fuente(Estilo.F_ELISEO)
		if f == null:
			return
		var w := f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var x := lerpf(18.0, size.x - w - 18.0, corrido)
		var col: Color = TINTAS.get(tinta, TINTAS["lapiz"])
		draw_set_transform(Vector2(x, 10.5), giro, Vector2.ONE)
		draw_string(f, Vector2.ZERO, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
		if tinta.begins_with("pasta"):   # el lápiz pasta deja un pelo de tinta corrida en el trazo
			draw_string(f, Vector2(0.4, 0.2), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(col, 0.25))
		draw_set_transform(Vector2.ZERO)


class Pagina extends PanelContainer:
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(Rect2(Vector2(1.5, 2.5), size), Color(0, 0, 0, 0.25))
		Dibujo.degradado_v(self, r, Color("f3dd68"), Color("e6c84a"))
		draw_texture_rect(Estilo.grano_papel(), r, true, Color(1, 1, 1, 0.45))
		var e := Color(0.45, 0.3, 0.05, 0.18)
		Dibujo.degradado_h(self, Rect2(size.x - 10, 0, 10, size.y), Color(e.r, e.g, e.b, 0.0), e)
		Dibujo.degradado_v(self, Rect2(0, size.y - 8, size.x, 8), Color(e.r, e.g, e.b, 0.0), e)
		# Un LIBRO abierto: el lomo a la izquierda (la hoja se curva y se sombrea), el canto de
		# las páginas apiladas a la derecha y abajo, y una esquina gastada
		Dibujo.degradado_h(self, Rect2(0, 0, 14, size.y), Color(0.25, 0.15, 0.0, 0.35), Color(0.25, 0.15, 0.0, 0.0))
		draw_line(Vector2(1, 0), Vector2(1, size.y), Color(0.2, 0.12, 0.0, 0.5), 1.0)
		for k in 4:
			draw_line(Vector2(size.x + 1.0 + k, 2.0 + k), Vector2(size.x + 1.0 + k, size.y + k), Color("e8cf58").darkened(0.08 * k), 1.0)
			draw_line(Vector2(3.0 + k, size.y + 1.0 + k), Vector2(size.x + k, size.y + 1.0 + k), Color("e8cf58").darkened(0.08 * k), 1.0)
		draw_colored_polygon(PackedVector2Array([Vector2(size.x - 9, size.y), Vector2(size.x, size.y - 9), Vector2(size.x, size.y)]), Color(0.3, 0.2, 0.05, 0.25))


## `en_telefono` (Esteban eligió "la guía junto al teléfono"): la página va al lado del
## aparato; cada renglón muestra el número de esa casa y tocarlo lo consulta Y lo llama. `con_guia`: false
## antes de que Tito la traiga (solo se ven los números anotados a lápiz).
func _init(carta_id: String, en_telefono: bool = false, con_guia: bool = true) -> void:
	_carta_id = carta_id
	_en_telefono = en_telefono
	add_theme_constant_override("separation", 3)
	var cab := PanelContainer.new()
	var sbc := StyleBoxFlat.new()
	sbc.bg_color = Color("1c1a16")
	sbc.set_corner_radius_all(2)
	sbc.set_content_margin_all(3)
	cab.add_theme_stylebox_override("panel", sbc)
	add_child(cab)
	var tit := Label.new()
	tit.text = tr("GUÍA TELEFÓNICA · 1979 · ABONADOS DE VILLA LAS GOLONDRINAS")
	tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tit.clip_text = true
	tit.add_theme_color_override("font_color", C_PAPEL)
	Estilo.poner_fuente(tit, Estilo.F_MAQUINA, 6)
	cab.add_child(tit)

	var cuerpo := HBoxContainer.new()
	cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cuerpo.add_theme_constant_override("separation", 0)
	add_child(cuerpo)
	var papel := Pagina.new()
	papel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sbp := StyleBoxEmpty.new()
	sbp.set_content_margin_all(5)
	papel.add_theme_stylebox_override("panel", sbp)
	cuerpo.add_child(papel)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	papel.add_child(_scroll)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 0)
	_scroll.add_child(_lista)

	var letras := {}
	var notas: Array = Datos.secretos.get("numeros", []).filter(func(n): return str(n.get("en", "")) == "guia") if con_guia else []
	var n_guia: int = Datos.guia.size()
	var i_fila := 0
	for g in (Datos.guia if con_guia else []):
		var texto: String = g["texto"]
		var izq := texto.get_slice(" — ", 0)
		var dir := texto.get_slice(" — ", 1)
		var renglon := HBoxContainer.new()
		renglon.add_theme_constant_override("separation", 2)
		_lista.add_child(renglon)
		var b := Fila.new()
		b.apellido = izq.get_slice(" ", 0)
		b.nombre = izq.substr(b.apellido.length()).strip_edges()
		b.direccion = dir
		b.text = texto
		var lugar_g := Datos.lugar_por_direccion(dir)
		if _en_telefono and lugar_g != "":
			b.fono = Juego.fono_de(lugar_g)
		b.tooltip_text = (tr("Llamar (y consultar con la carta que tienes al lado)") if b.fono != "" else tr("Consultar con la carta que tienes al lado")) if _en_telefono \
			else tr("Consultar con la carta que tienes al lado")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("entrada", g["id"])
		var persona := _persona(izq)
		var fono_b := b.fono
		b.pressed.connect(func():
			_consultar(g["id"])
			if _en_telefono and fono_b != "":
				llamar.emit(fono_b.replace(" ", ""), persona))
		renglon.add_child(b)
		_filas.append(b)
		var lugar := Datos.lugar_por_direccion(dir)
		var ir := Button.new()
		ir.text = "→" if lugar != "" else "×"
		ir.tooltip_text = tr("Ver en el mapa qué hay hoy en esa dirección") if lugar != "" else tr("Esa dirección ya no está en el plano de hoy")
		ir.focus_mode = Control.FOCUS_NONE
		ir.custom_minimum_size = Vector2(14, 14)
		ir.flat = true
		ir.add_theme_color_override("font_color", C_TINTA if lugar != "" else Color(C_TINTA.r, C_TINTA.g, C_TINTA.b, 0.35))
		ir.add_theme_color_override("font_hover_color", Color("a01818"))
		Estilo.poner_fuente(ir, Estilo.F_MAQUINA, 8)
		if lugar != "":
			ir.pressed.connect(func(): ver_en_mapa.emit(lugar))
		else:
			ir.pressed.connect(func(): _estado.text = tr("%s: esa casa ya no está en el plano de hoy.") % dir)
		renglon.add_child(ir)
		var l := b.apellido.left(1)
		if not letras.has(l):
			letras[l] = renglon
		i_fila += 1
		for k in notas.size():   # los números anotados por otros, repartidos por la guía
			if i_fila == int((k + 0.6) * n_guia / notas.size()):
				var gb := Garabato.new()
				gb.texto = str(notas[k].get("rayado", ""))
				gb.tinta = str(notas[k].get("tinta", "lapiz"))
				gb.giro = [-0.06, 0.04, -0.03, 0.07][k % 4]
				gb.corrido = [0.85, 0.15, 0.6, 0.95][k % 4]
				_lista.add_child(gb)

	# el índice del canto: una pestañita por letra; un clic baja hasta ella
	var indice := VBoxContainer.new()
	indice.add_theme_constant_override("separation", 1)
	cuerpo.add_child(indice)
	for l in letras:
		var t := Button.new()
		t.text = l
		t.focus_mode = Control.FOCUS_NONE
		t.custom_minimum_size = Vector2(13, 13)
		t.tooltip_text = tr("Ir a la %s") % l
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("c9a63a")
		sb.border_color = Color("6a4c0c")
		sb.set_border_width_all(1)
		sb.border_width_left = 0
		sb.corner_radius_top_right = 3
		sb.corner_radius_bottom_right = 3
		for e in ["normal", "hover", "pressed"]:
			t.add_theme_stylebox_override(e, sb if e != "hover" else _mas_claro(sb))
		t.add_theme_color_override("font_color", Color("2a1d06"))
		Estilo.poner_fuente(t, Estilo.F_MAQUINA, 7)
		var destino: Control = letras[l]
		t.pressed.connect(func(): _scroll.scroll_vertical = int(destino.position.y))
		indice.add_child(t)

	if _en_telefono:   # al pie de la página: lo que Eliseo anotó a lápiz (las casas que ya abriste en la libreta)
		if not con_guia:
			_lista.add_child(_lapiz_rotulo(tr("(la guía de 1979 la trae Tito mañana)")))
		_lista.add_child(_lapiz_rotulo(tr("— anotado a lápiz —")))
		var agenda := Juego.agenda()
		if agenda.is_empty():
			_lista.add_child(_lapiz_rotulo(tr("(nada todavía: cada página de la libreta trae su número)")))
		for a in agenda:
			var fl := Fila.new()
			fl.apellido = str(a["nombre"])
			fl.nombre = ""
			fl.direccion = ""
			fl.fono = str(a["fono"])
			fl.text = str(a["nombre"])
			fl.tooltip_text = tr("Llamar")
			fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var f2 := str(a["fono"]).replace(" ", "")
			fl.pressed.connect(func(): llamar.emit(f2, ""))
			_lista.add_child(fl)

	_estado = Label.new()
	_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_estado.custom_minimum_size = Vector2(200, 0)
	Estilo.poner_fuente(_estado, Estilo.F_MAQUINA, 7)
	_estado.add_theme_color_override("font_color", C_PAPEL)
	_estado.text = tr("Clic en un abonado: lo consultas con la carta que tienes al lado. → : dónde queda hoy.") if _carta_id != "" \
		else tr("No hay ningún sobre en la mesa: solo puedes leerla.")
	if _en_telefono:
		_estado.text = tr("Toca un número: se marca solo. → : dónde queda hoy esa casa.")
	add_child(_estado)
	_ficha_de_la_carta()


## (auditoría: «la consulta ocupa un modal y exige recordar la carta»): lo que dice el sobre de la carta
## que está en la mesa, a la vista mientras se busca y se llama: para quién y adónde, y por quién se puede
## preguntar. Una tirita de papel prendida al pie de la guía.
func _ficha_de_la_carta() -> void:
	if _carta_id == "":
		return
	var c := Juego.carta(_carta_id)
	var frente := str(c.get("sobre", {}).get("frente", "")).replace(" / ", " — ")
	if frente == "":
		return
	var tira := PanelContainer.new()
	Dibujo.vestir_papel(tira, Color("efe7cf"), 31, "lisa", 3.0)
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.scroll_active = false
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_color_override("default_color", Color(0.2, 0.15, 0.08))
	Estilo.poner_fuente(t, Estilo.F_MANO, 10)
	var nombres: Array = Juego.nombres_de_carta(_carta_id)
	var txt := "[font=%s][font_size=7][color=#7a6440]%s[/color][/font_size][/font]  %s" % [Estilo.F_MAQUINA, tr("EL SOBRE DE LA MESA:"), frente.replace("[", "[lb]")]
	if not nombres.is_empty():
		txt += "   [font=%s][font_size=7][color=#7a6440]%s[/color][/font_size][/font] %s" % [Estilo.F_MAQUINA, tr("NOMBRES:"), ", ".join(nombres).replace("[", "[lb]")]
	t.text = txt
	tira.add_child(t)
	add_child(tira)


static func _mas_claro(sb: StyleBoxFlat) -> StyleBoxFlat:
	var c := sb.duplicate() as StyleBoxFlat
	c.bg_color = sb.bg_color.lightened(0.2)
	return c


func filas() -> int:
	return _filas.size()


func _consultar(entrada_id: String) -> void:
	if _carta_id == "":
		return
	var r := Juego.consultar_guia(_carta_id, entrada_id)
	SessionLog.log_event("GUIA", "%s · %s · %s" % [_carta_id, entrada_id, r.get("hecho", "nada")])
	Audio.play("pagina")
	if r.is_empty():
		_estado.text = tr("Nada que anotar con esta carta.")
	elif r["nuevo"]:
		_estado.text = tr("Apuntado en Notas.")
		aviso.emit(tr("Apuntado en Notas."))
	else:
		_estado.text = tr("Ya lo tenías anotado.")


## "VALDÉS Ortiz, Rosa" → "Rosa Valdés": por quién se pregunta al llamar a ese abonado.
static func _persona(izq: String) -> String:
	var ape := izq.get_slice(" ", 0).capitalize()
	var nom := izq.get_slice(",", 1).strip_edges() if "," in izq else ""
	return (nom + " " + ape).strip_edges()


func _lapiz_rotulo(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", Color(0.22, 0.24, 0.42, 0.85))
	Estilo.poner_fuente(l, Estilo.F_ELISEO, 9)
	return l
