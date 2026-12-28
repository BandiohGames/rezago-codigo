extends VBoxContainer
## Panel LIBRETA (en el atril, al lado de la carta): la libreta de Eliseo como una libreta de verdad (bloque 5,
## ; Esteban: «más cómoda, menos confusa, que tenga sentido cómo se busca, que se sienta que busco en una
## libreta real; el texto alineado con las líneas; que no sea una hoja plana»; y después: «más dinamismo y
## profundidad; que se entienda a plena vista que los números llevan a esa casa; las pestañas se ven por fuera,
## deben integrarse; la cinta va en la capa de la tapa, no encima»).
##  · la libreta entera, cosida como la del ícono: la tapa de cuero (con su costura y el elástico), el lomo con el
##    hilo, el canto de las hojas, la cinta marcapáginas que sale de ENTRE las hojas, y el lápiz al lado;
##  · las pestañas son de cartón y salen de debajo de la hoja, sobre la tapa (la elegida se asoma más);
##  · el rayado tiene la medida de la letra: cada renglón cae sobre su línea, y los controles también van en
##    renglones: arriba «casas:» con un trocito de cinta de papel por número (el de esta página, del color de
##    su calle); abajo «‹ anterior», «siguiente ›» y «ver en el mapa»; la esquina de abajo se dobla al pasarle
##    el mouse, y al tocarla se pasa la hoja;
##  · la hoja da vuelta enrollándose en un cilindro (como se dobla el papel), con luz sobre la curva, el reverso
##    (donde se trasluce la letra al revés) y su sombra sobre la siguiente; el lápiz rueda de cara en cara y la
##    cinta se mece.
## Lo que anota el juego va con la letra de Eliseo; lo que descubre el jugador, con la suya (verde).

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const C_TINTA := Color("1c3d6e")
const C_PAPEL := Color("f5ecd2")
const C_CINTA_PAPEL := Color(0.96, 0.93, 0.83)   # la cinta de enmascarar de los controles
const NOTAS := "_notas"     # página especial: lo de esta noche
const HOY := "hoy"
const TAPA := "tapa"
const SIMBOLOS := {"circulo": "●", "triangulo": "▲", "cuadrado": "■", "rombo": "◆", "estrella": "★"}
## El nombre corto de cada calle en su pestaña.
const CORTOS := {"A": "Golondrinas", "B": "Castaños", "C": "Aromos", "D": "Plaza", "E": "Canal"}   # i18n
## La libreta por dentro (desde el borde de la tapa).
const TAPA_BORDE := 5.0
const PESTANA := 15.0       # lo que asoman las pestañas sobre la hoja
const CANTO := 4.0          # el grosor de las hojas que asoma abajo y a la derecha
const LOMO := 12.0          # el lomo: donde la hoja se hunde hacia la costura, a la izquierda
const PIE := 14.0           # el aire bajo la libreta: ahí se apoya el lápiz y cuelga la cinta
const MARGEN_X := 22.0      # donde empieza la letra (pasado el margen rojo)


const Libro := preload("res://scenes/paneles/libreta/libro.gd")


const Hojas := preload("res://scenes/paneles/libreta/hojas.gd")


const Rayado := preload("res://scenes/paneles/libreta/rayado.gd")


const Pestana := preload("res://scenes/paneles/libreta/pestana.gd")


const Chip := preload("res://scenes/paneles/libreta/chip.gd")


const Esquina := preload("res://scenes/paneles/libreta/esquina.gd")


const Lapiz := preload("res://scenes/paneles/libreta/lapiz.gd")


const Cinta := preload("res://scenes/paneles/libreta/cinta.gd")
const Circular := preload("res://scenes/paneles/libreta/circular.gd")
const FichaMuni := preload("res://scenes/paneles/libreta/ficha_muni.gd")


const Volteo := preload("res://scenes/paneles/libreta/volteo.gd")
const Desgarro := preload("res://scenes/paneles/libreta/desgarro.gd")


signal ver_en_mapa(lugar_id: String)

var _secciones: Array = []        # [{id, texto, color, paginas: [id]}]
## (auditoría 17-oct, A-9) La última página abierta: al volver de mapa, o al cerrar y abrir la libreta, sigue donde estaba.
static var _ultima_pagina := ""
var _seccion := ""
var _pagina := ""
var _fila_secciones: Control      # las pestañas (salen de debajo de la hoja)
var _texto: RichTextLabel
var _rayado: Rayado
var _hoja: Control                # lo escrito en la hoja de arriba: rayado, texto y controles
var _hojas: Hojas
var _libro: Libro
var _vuelta: Tween
var _btn_uv: Button
var _indice: Control              # «casas:» y un trocito de cinta por número, en el primer renglón
var _btn_ant: Chip
var _btn_sig: Chip
var _btn_mapa: Chip               # «ver en el mapa»: la casa de esta página, en el plano
var _esquina: Esquina
var _circular: Control            # (D6) la circular del cambio de nombre, pegada en las páginas de Los Castaños
var _ficha_muni: Control          # (D7) Villa El Canal: la ficha suelta de la municipalidad, a máquina
var _desgarro: Desgarro           # la página arrancada (Mirta): la mitad de abajo no está
var _uv := false        # la linterna UV en la mano (noche 3 en adelante)
## (Esteban: «un botón se ve raro y ni se ve el efecto; usar la misma linterna»): la linterna de la mesa, en
## chico, apoyada en la hoja; al tomarla, la página queda en penumbra y lo que Eliseo borró FLUORESCE solo donde
## alumbra. Por eso el texto UV está siempre escrito pero invisible (ocupa su lugar) y una copia exacta del texto
## (`_texto_uv`) lo muestra, recortada a la mancha de luz por un shader.
const Lente := preload("res://scenes/componentes/lente.gd")
const C_UV_MARCA := "5b2a9e"   # el color con que `a_bbcode` marca lo de la UV
var _texto_uv: RichTextLabel
var _linterna: Control
const SHADER_MANCHA := """
shader_type canvas_item;
uniform vec2 luz = vec2(-1.0);   // dónde alumbra (en UV de pantalla)
uniform float aspecto = 1.7778;
uniform float radio = 0.09;      // en alto de pantalla
void fragment() {
	vec2 d = (SCREEN_UV - luz) * vec2(aspecto, 1.0);
	COLOR.a *= 1.0 - smoothstep(radio * 0.45, radio, length(d));
}
"""
var _lapiz: Lapiz
var _cinta: Cinta
var _en_vuelo: Array = []         # las hojas que están dando vuelta ahora (Volteo)
var _genericas: Array = []        # hojas escritas «de lejos» para las páginas que pasan entremedio
var _volteando := false
var _fotos: Dictionary = {}        # página -> su foto limpia (sin hojas encima), tomada cuando quedó quieta
var _hojeo := 0                  # cuál hojeo es el de ahora (uno que esperaba cuadros sabe si lo reemplazaron)
var _saliendo: Array = []         # hojas de un hojeo interrumpido: terminan su vuelo rápido y se desvanecen
var _paso := 18.0       # alto de un renglón
var _arriba := 3.0      # dónde empieza el primer renglón
var _y_pie := 0.0       # el renglón de abajo (anterior · siguiente · mapa)


func _init() -> void:
	add_theme_constant_override("separation", 0)
	_libro = Libro.new()
	_libro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_libro.resized.connect(_acomodar)
	add_child(_libro)
	var pie := Control.new()   # el aire de abajo: ahí se apoya el lápiz y cuelga la cinta
	pie.custom_minimum_size = Vector2(0, PIE)
	pie.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pie)
	# las capas, de abajo hacia arriba: (tapa) · cinta · pestañas · hojas · lo escrito · la hoja que da vuelta · lápiz
	_cinta = Cinta.new()
	_cinta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_libro.add_child(_cinta)
	_hojas = Hojas.new()
	_hojas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_libro.add_child(_hojas)
	_fila_secciones = Control.new()
	_fila_secciones.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_libro.add_child(_fila_secciones)
	_hoja = Control.new()
	_hoja.mouse_filter = Control.MOUSE_FILTER_PASS
	_libro.add_child(_hoja)
	_rayado = Rayado.new()
	_rayado.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hoja.add_child(_rayado)
	_ficha_muni = FichaMuni.new()   # entre el rayado y lo escrito: tapa el rayado, no la letra
	_ficha_muni.visible = false
	_hoja.add_child(_ficha_muni)
	_texto = RichTextLabel.new()
	_texto.bbcode_enabled = true
	_texto.scroll_active = true
	_texto.add_theme_color_override("default_color", C_TINTA)
	_texto.add_theme_constant_override("line_separation", 0)
	_texto.mouse_filter = Control.MOUSE_FILTER_PASS
	Estilo.poner_fuente(_texto, Estilo.F_ELISEO, Ajustes.tam(13))
	Estilo.barra_laton_v(_texto.get_v_scroll_bar())
	_texto.get_v_scroll_bar().value_changed.connect(func(v: float):
		_rayado.desplazado = v
		_rayado.queue_redraw())
	_hoja.add_child(_texto)
	_texto_uv = RichTextLabel.new()   # la copia que fluorece bajo la linterna (ver arriba)
	_texto_uv.bbcode_enabled = true
	_texto_uv.scroll_active = true
	_texto_uv.add_theme_constant_override("line_separation", 0)
	_texto_uv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texto_uv.get_v_scroll_bar().modulate.a = 0.0
	Estilo.poner_fuente(_texto_uv, Estilo.F_ELISEO, Ajustes.tam(13))
	var sm := Shader.new()
	sm.code = SHADER_MANCHA
	var mm := ShaderMaterial.new()
	mm.shader = sm
	_texto_uv.material = mm
	_texto_uv.visible = false
	_texto_uv.z_index = 25   # encima de la linterna (su luz negra lo apagaría: recolorea por brillo)
	_texto.get_v_scroll_bar().value_changed.connect(func(v: float): _texto_uv.get_v_scroll_bar().value = v)
	_hoja.add_child(_texto_uv)
	_indice = Control.new()
	_indice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hoja.add_child(_indice)
	_desgarro = Desgarro.new()   # encima de lo escrito y debajo de los botones (que quedan pegados en la guarda)
	_desgarro.visible = false
	_hoja.add_child(_desgarro)

	# el renglón de abajo: hojear y llevar la casa al mapa (trocitos de cinta escritos a mano)
	_btn_ant = _chip(tr("‹ anterior"), 1)
	_btn_ant.tooltip_text = tr("La página de antes")
	_btn_ant.pulsado.connect(func(): _hojear(-1))
	_btn_sig = _chip(tr("siguiente ›"), 2)
	_btn_sig.tooltip_text = tr("La página de después (también: la esquina de la hoja)")
	_btn_sig.pulsado.connect(func(): _hojear(1))
	_btn_mapa = _chip(tr("ver en el mapa"), 3)
	_btn_mapa.icono = "pin"
	_btn_mapa.tooltip_text = tr("Ver esta casa en el plano")
	_btn_mapa.pulsado.connect(func(): ver_en_mapa.emit(_pagina))
	for c in [_btn_ant, _btn_sig, _btn_mapa]:
		_hoja.add_child(c)
	_esquina = Esquina.new()
	_esquina.pulsada.connect(func(): _hojear(1))
	_hoja.add_child(_esquina)
	_circular = Circular.new()
	_circular.visible = false
	_hoja.add_child(_circular)

	# la linterna UV, la misma de la mesa en chico, apoyada al final del primer renglón (desde la noche 3)
	_btn_uv = Button.new()
	_btn_uv.toggle_mode = true
	_btn_uv.focus_mode = Control.FOCUS_NONE
	_btn_uv.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn_uv.tooltip_text = tr("La linterna UV: pásala por la página y se lee lo que Eliseo borró  · clic derecho o Esc: dejarla")
	_btn_uv.icon = Estilo.objeto("util_uv")
	_btn_uv.expand_icon = true
	_btn_uv.custom_minimum_size = Vector2(28, 20)
	for e in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		_btn_uv.add_theme_stylebox_override(e, StyleBoxEmpty.new())
	_btn_uv.add_theme_color_override("icon_hover_color", Color(1.15, 1.1, 1.25))
	_btn_uv.add_theme_color_override("icon_pressed_color", Color(1, 1, 1, 0.25))   # en la mano: queda su lugar vacío
	_btn_uv.add_theme_color_override("icon_hover_pressed_color", Color(1, 1, 1, 0.25))
	# (Esteban: «el botón lo hace súper obvio»): sin linterna propia; lo borrado se ve con la linterna UV de la
	# mesa pasándola por la página (ver `_process`). El botón queda, oculto, para las pruebas.
	_btn_uv.visible = false
	_btn_uv.toggled.connect(_alternar_uv)
	_hoja.add_child(_btn_uv)

	_lapiz = Lapiz.new()
	_lapiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_libro.add_child(_lapiz)


func _chip(t: String, semilla: int) -> Chip:
	var c := Chip.new()
	c.texto = t
	c.semilla = semilla
	c.tam = 11
	return c


## La hoja, el rayado, los renglones de controles, las pestañas, la cinta y el lápiz, a la medida de la libreta
## (y del renglón de la letra).
func _acomodar() -> void:
	var h := _libro.hoja()
	_hojas.position = Vector2.ZERO
	_hojas.size = _libro.size
	_hoja.position = h.position
	_hoja.size = h.size
	var f := Estilo.fuente(Estilo.F_ELISEO)
	var tam := Ajustes.tam(13)
	var asc := 14.0
	if f:
		_paso = f.get_height(tam)
		asc = f.get_ascent(tam)
	var filas := floori((h.size.y - _arriba - 1.0) / _paso)
	_y_pie = _arriba + (filas - 1) * _paso
	_rayado.position = Vector2.ZERO
	_rayado.size = h.size
	_rayado.paso = _paso
	_rayado.base = _arriba + asc + 2.5
	_rayado.queue_redraw()
	# el texto, del segundo renglón al penúltimo (el primero es el índice; el último, hojear)
	_texto.position = Vector2(MARGEN_X, _arriba + _paso)
	_texto.size = Vector2(h.size.x - MARGEN_X - 8.0, _y_pie - _arriba - _paso)
	_indice.position = Vector2(MARGEN_X - 2.0, _arriba)
	_indice.size = Vector2(h.size.x - MARGEN_X - 8.0, _paso)
	var alto := _paso - 2.0
	for c in [_btn_ant, _btn_sig, _btn_mapa]:
		c.size = Vector2(c.ancho(), alto)
	# la franja de los botones: fija en toda la libreta, con el mismo margen a los dos lados
	var margen := MARGEN_X - 2.0
	_btn_ant.position = Vector2(margen, _y_pie + 1.0)
	_btn_sig.position = Vector2(_btn_ant.position.x + _btn_ant.size.x + 4.0, _y_pie + 1.0)
	_btn_mapa.position = Vector2(h.size.x - margen - _btn_mapa.size.x, _y_pie + 1.0)
	_esquina.size = Vector2(20, 20)
	_esquina.position = h.size - _esquina.size
	_circular.position = Vector2(h.size.x - Circular.TAM.x + 12.0, _y_pie - Circular.TAM.y - 2.0)   # asoma por el canto
	_ficha_muni.position = Vector2(MARGEN_X - 12.0, _arriba + _paso - 4.0)
	_ficha_muni.size = Vector2(h.size.x - MARGEN_X + 4.0, _y_pie - _arriba - _paso + 2.0)
	_ficha_muni.pivot_offset = _ficha_muni.size / 2.0
	_ficha_muni.rotation = -0.012
	_btn_uv.size = Vector2(0, alto)
	_btn_uv.position = Vector2(h.size.x - 10.0 - _btn_uv.get_combined_minimum_size().x, _arriba + 1.0)
	_poner_desgarro()
	# la cinta sale de entre las hojas, abajo, y cuelga por el borde de la tapa
	_cinta.position = Vector2(h.position.x + h.size.x * 0.7, h.end.y - 2.0)
	_cinta.quiebre = _libro.size.y - _cinta.position.y
	_cinta.queue_redraw()
	# el lápiz, en el atril, al pie de la libreta
	_lapiz.position = Vector2(14.0, _libro.size.y - 1.0)
	_lapiz.y0 = _lapiz.position.y
	_poner_pestanas()


## Las pestañas en fila, saliendo de debajo de la hoja; si no caben, la letra se achica y después se enciman.
func _poner_pestanas() -> void:
	var tabs: Array = []   # en el orden de las secciones (la elegida se dibuja encima, pero no cambia de lugar)
	for s in _secciones:
		for p in _fila_secciones.get_children():
			if p.get_meta("id") == s["id"]:
				tabs.append(p)
	if tabs.is_empty():
		return
	var h := _libro.hoja()
	var x0 := h.position.x + 1.0
	var disponible := h.size.x - 2.0
	_fila_secciones.position = Vector2(0, h.position.y - PESTANA - 1.0)
	_fila_secciones.size = Vector2(_libro.size.x, PESTANA + 4.0)
	var tam := 11
	var total := 0.0
	for t in [11, 10, 9]:
		tam = t
		total = 0.0
		for p in tabs:
			total += p.ancho(t)
		if total + (tabs.size() - 1) * 1.0 <= disponible:
			break
	# a lo ancho de la hoja: lo que sobra se reparte entre las pestañas (si falta, se enciman un poco)
	var hueco := 2.0
	var extra := (disponible - total - hueco * (tabs.size() - 1)) / tabs.size()
	if extra < 0.0:
		hueco = clampf((disponible - total) / maxf(tabs.size() - 1, 1), -6.0, 2.0)
		extra = 0.0
	var x := x0
	for p in tabs:
		p.tam = tam
		p.en_lomo = (x - h.position.x) if x - h.position.x < 16.0 else 0.0
		p.position = Vector2(x, 0)
		p.size = Vector2(p.ancho(tam) + extra, PESTANA + 4.0)
		x += p.size.x + hueco


func _ready() -> void:
	_armar_secciones()
	for s in _secciones:
		var p := Pestana.new()
		p.texto = s["texto"]
		p.color = s["color"]
		p.tooltip_text = str(s.get("ayuda", ""))
		p.set_meta("id", s["id"])
		p.pulsada.connect(abrir_seccion.bind(s["id"]))
		_fila_secciones.add_child(p)
	_acomodar()
	# Se abre donde quedó la última vez; la primera, en las notas de hoy si ya hay algo anotado y si no, en la tapa.
	if _ultima_pagina != "" and _todas_las_paginas().has(_ultima_pagina):
		abrir_pagina(_ultima_pagina)
	else:
		abrir_seccion(HOY if not Juego.hechos.is_empty() else TAPA)


## Las pestañas: Notas, Tapa y una por calle (con las páginas de la libreta que ya existen esta noche).
func _armar_secciones() -> void:
	_secciones = [
		{"id": HOY, "texto": tr("Notas %d") % Juego.hechos.size(), "color": Color("f2d95c"), "paginas": [NOTAS], "ayuda": tr("Lo que anotaste esta noche")},
		{"id": TAPA, "texto": tr("Tapa"), "color": Color("c8b48a"), "paginas": ["portada"], "ayuda": tr("La tapa y las reglas de Eliseo")},
	]
	var por_sector := {}
	for id in Datos.libreta:
		var e: Dictionary = Datos.libreta[id]
		if id == "portada" or int(e["noche_desde"]) > Juego.noche:
			continue
		var sec := sector_de_pagina(id)
		if not por_sector.has(sec):
			por_sector[sec] = []
		por_sector[sec].append(id)
	for s in Datos.barrio.get("sectores", []):
		if not por_sector.has(s["id"]):
			continue
		var nombre: String = s["nombre"]
		var corto: String = CORTOS.get(s["id"], s["id"])
		if Juego.noche >= 3 and nombre == "Calle Los Castaños":
			nombre = tr("Eliseo Fuentes (antes Los Castaños)")   # Circular N° 63/96
			corto = tr("E. Fuentes")
		var color := Color(s["color"])
		if s["id"] == "E":   # (D7) no es una pestaña de Eliseo: es el canto de las fichas sueltas de la municipalidad
			nombre = tr("Villa El Canal: fichas de la municipalidad")
			corto = tr("Municipal")
			color = Color("e6e4da")
		_secciones.append({"id": s["id"], "texto": corto, "color": color, "paginas": por_sector[s["id"]],
			"ayuda": nombre, "nombre": nombre})


## La calle (sector A..E) de una página de la libreta, por la dirección de la casa.
static func sector_de_pagina(id: String) -> String:
	var l := Datos.lugar(id)
	if l.is_empty():
		return "D"
	var calle: Dictionary = Datos.barrio.get("_calles", {}).get(l["calle"], {})
	return str(calle.get("sector", "D"))


func _datos_seccion(id: String) -> Dictionary:
	for s in _secciones:
		if s["id"] == id:
			return s
	return {}


## Todas las páginas de la libreta en orden, como se hojean: notas, tapa y cada calle con sus casas.
func _todas_las_paginas() -> Array:
	var out: Array = []
	for s in _secciones:
		out.append_array(s["paginas"])
	return out


## Abre una pestaña en su primera página (o en `pagina`, si se la da).
func abrir_seccion(id: String, pagina: String = "") -> void:
	var s := _datos_seccion(id)
	if s.is_empty():
		return
	_seccion = id
	for p in _fila_secciones.get_children():
		p.elegida = p.get_meta("id") == id
		if p.elegida:
			_fila_secciones.move_child(p, -1)   # la elegida, encima de sus vecinas
	var paginas: Array = s["paginas"]
	abrir_pagina(pagina if pagina in paginas else paginas[0])


## Abre una página (una casa, la tapa o las notas de hoy). Si es de otra calle, cambia la pestaña.
func abrir_pagina(id: String) -> void:
	if id != NOTAS and id != "portada" and _seccion != sector_de_pagina(id):
		abrir_seccion(sector_de_pagina(id), id)   # su calle, directo en esta casa (sin pasar por la primera)
		return
	if id == NOTAS and _seccion != HOY:
		abrir_seccion(HOY)
		return
	if id == "portada" and _seccion != TAPA:
		abrir_seccion(TAPA)
		return
	var todas := _todas_las_paginas()
	var adelante := todas.find(id) >= todas.find(_pagina)
	var hojear := _pagina != "" and id != _pagina
	var cuantas := absi(todas.find(id) - todas.find(_pagina)) if hojear else 0
	var previa := _pagina
	if not hojear:
		_fotos.clear()   # se escribe de nuevo (al abrir, con la UV): las fotos guardadas ya no sirven
	if hojear and adelante:   # hacia adelante, la foto es de la hoja de ANTES de escribir la nueva
		_pasar_pagina(true, true, cuantas, previa)
	_pagina = id
	_ultima_pagina = id
	var i := todas.find(id)
	_btn_ant.activo = i > 0
	_btn_sig.activo = i >= 0 and i < todas.size() - 1
	_esquina.visible = _btn_sig.activo
	_btn_mapa.visible = id != NOTAS and id != "portada"
	_circular.visible = Juego.noche >= 3 and _seccion == "B" and id != NOTAS and id != "portada"
	_ficha_muni.visible = _seccion == "E" and id != NOTAS and id != "portada"
	_armar_indice(id)
	if id == NOTAS:
		_texto.text = notas_bbcode(Juego.notas_de_la_noche())
	elif id == "portada":
		_texto.text = a_bbcode(Datos.libreta[id]["texto"], _uv_disponible(), Juego.huecos)
	else:
		_escribir_casa(id)
	_capas_uv()
	_poner_desgarro()
	if hojear and not adelante:
		_pasar_pagina(true, false, cuantas, previa)
	elif not hojear:
		_guardar_foto()


func _escribir_casa(id: String) -> void:
	Juego.ver_pagina(id)
	if sector_de_pagina(id) == "E":   # (D7) la ficha de la municipalidad: a máquina, con su encabezado impreso
		_ficha_muni.semilla = absi(id.hash()) % 7
		_ficha_muni.queue_redraw()
		_texto.text = "[font=%s][font_size=%d][color=#2b2b33]      %s\n      %s\n\n%s\n\n%s[/color][/font_size][/font]" % [
			Estilo.F_MAQUINA, Ajustes.tam(9), tr("MUNICIPALIDAD · DIRECCIÓN DE OBRAS"), tr("FICHA DE REGISTRO DE VECINOS"),
			"Villa El Canal · Pasaje 1", a_bbcode(Datos.libreta[id]["texto"], false, Juego.huecos)]
		return
	_texto.text = "[color=#7a6440]%s[/color]\n" % Datos.nombre_libreta(id).to_upper()
	var fono := Juego.fono_de(id)
	var arrancada: bool = Datos.libreta[id].get("arrancada", false)
	if fono != "" and arrancada:   # la mitad de abajo no está: el teléfono, arriba a la derecha, bajo la dirección
		_texto.text += "[right]%s[/right]\n" % (tr("Fono: %s") % fono)
	_texto.text += a_bbcode(Datos.libreta[id]["texto"], _uv_disponible(), Juego.huecos)
	if fono != "" and not arrancada:   # Eliseo anotaba el teléfono al pie de cada casa
		_texto.text += "\n\n[right]%s[/right]" % (tr("Fono: %s") % fono)


## El primer renglón: en una calle, «casas:» y un trocito de cinta por número (el de esta página, del color de la
## calle y subrayado); en las notas y la tapa, a qué corresponde la página.
func _armar_indice(id: String) -> void:
	for c in _indice.get_children():
		c.queue_free()
	var s := _datos_seccion(_seccion)
	var f := Estilo.fuente(Estilo.F_ELISEO)
	var rotulo := Label.new()
	rotulo.add_theme_color_override("font_color", Color("7a5a2a"))
	Estilo.poner_fuente(rotulo, Estilo.F_ELISEO, 11)
	rotulo.position = Vector2(0, (_paso - 16.0) * 0.5 - 1.0)
	_indice.add_child(rotulo)
	if id == NOTAS or id == "portada":
		rotulo.text = tr("Lo que anoté esta noche:") if id == NOTAS else ""
		return
	rotulo.text = "casas:"
	var x := (f.get_string_size("casas:", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x if f else 34.0) + 5.0
	var k := 0
	var fin := _indice.size.x - (_btn_uv.get_combined_minimum_size().x + 6.0 if _btn_uv.visible else 0.0)
	var chips: Array = []
	for p in s.get("paginas", []):
		var c := _chip(str(Datos.lugar(p).get("numero", "s/n")) if p != "pla_kiosco" else "kiosco", k + 4)
		c.tooltip_text = Datos.nombre_libreta(p)
		c.color = (s["color"] as Color).lerp(C_PAPEL, 0.15)
		c.elegido = p == id
		c.pulsado.connect(abrir_pagina.bind(p))
		_indice.add_child(c)
		chips.append(c)
		k += 1
	# si no caben, la letra de las cintas se achica
	for t in [12, 11, 10, 9]:
		var total := 0.0
		for c in chips:
			c.tam = t
			total += c.ancho() + 3.0
		if x + total <= fin:
			break
	for c in chips:
		c.size = Vector2(c.ancho(), _paso - 2.0)
		c.position = Vector2(x, 1.0)
		x += c.size.x + 3.0


## La página arrancada: el desgarro cruza justo bajo la última línea escrita. Debajo, una hoja en blanco (aunque la
## libreta siga: la entrada de Mirta conserva siempre su fragmento roto y en el hueco no asoma letra de otra casa).
func _poner_desgarro() -> void:
	if _desgarro == null:
		return
	var rota: bool = Datos.libreta.has(_pagina) and Datos.libreta[_pagina].get("arrancada", false)
	_desgarro.visible = rota
	_esquina.visible = _btn_sig.activo and not rota   # no queda punta que doblar
	if not rota:
		return
	_desgarro.position = Vector2.ZERO
	_desgarro.size = _hoja.size
	_desgarro.semilla = absi(_pagina.hash()) % 97
	_desgarro.paso = _paso
	_desgarro.base = _rayado.base
	_desgarro.limite = _y_pie - 2.0   # nunca baja hasta la franja de los botones
	var fin := _texto.position.y + _texto.get_content_height() + _paso * 0.45   # aire bajo «no se habla»
	_desgarro.corte = clampf(fin, _arriba + _paso * 2.0, _y_pie - _paso)
	_desgarro.queue_redraw()


## Hojear: la página de antes o la de después, en el orden de la libreta (cruza de una calle a otra).
func _hojear(paso: int) -> void:
	var todas := _todas_las_paginas()
	var i := todas.find(_pagina)
	if i < 0:
		return
	var j := clampi(i + paso, 0, todas.size() - 1)
	if j != i:
		abrir_pagina(str(todas[j]))


## Con el hilo rojo: la página bajo este punto (global) es una casa: devuelve su lugar, o "".
func lugar_en(g: Vector2) -> String:
	if _pagina == "" or _pagina == "portada" or _pagina == NOTAS or not _texto.get_global_rect().has_point(g):
		return ""
	return _pagina


func pagina_actual() -> String:
	return _pagina


func _alternar_uv(encendida: bool) -> void:
	_uv = encendida
	Audio.play("uv")
	SessionLog.log_event("UV_LIBRETA", "encendida" if encendida else "apagada")
	if encendida and _linterna == null:
		_linterna = Lente.new()
		_linterna.modo = "uv"
		_linterna.detalles = func(): return []
		_linterna.puede = func(): return is_visible_in_tree() and _texto.get_global_rect().grow(24.0).has_point(get_global_mouse_position())
		add_child(_linterna)
	if _linterna:
		_linterna.visible = encendida
	_texto_uv.visible = encendida
	_texto.mouse_default_cursor_shape = Control.CURSOR_CROSS if encendida else Control.CURSOR_ARROW   # (la mira: sin cursor)


## ¿Ya se tiene la linterna? (desde la noche 3)
func _uv_disponible() -> bool:
	return Juego.noche >= int(Datos.Parser.NOCHE_HERRAMIENTA["uv"])


## Lo escrito con la UV queda en su lugar pero invisible en la página; su copia exacta (`_texto_uv`) lo muestra
## fluorescente y todo lo demás transparente, y el shader la recorta a la mancha de la linterna.
func _capas_uv() -> void:
	if _texto_uv == null:
		return
	var bb := _texto.text
	_texto.text = bb.replace("[color=#%s]" % C_UV_MARCA, "[color=#00000000]")
	var o := bb.replace("[color=#%s]" % C_UV_MARCA, "[[UV]]")
	var r := RegEx.new()
	r.compile("\\[color=#[0-9a-fA-F]+\\]")
	o = r.sub(o, "[color=#00000000]", true)
	_texto_uv.text = "[color=#00000000]" + o.replace("[[UV]]", "[color=#c4ecff]") + "[/color]"
	Estilo.poner_fuente(_texto_uv, Estilo.F_ELISEO, _texto.get_theme_font_size("normal_font_size"))
	_texto_uv.get_v_scroll_bar().value = _texto.get_v_scroll_bar().value


func _process(_d: float) -> void:
	var esc := get_tree().current_scene if get_tree() else null
	var mesa_uv: bool = esc != null and esc.get("_mesa") != null and bool(esc.get("_mesa").get("_uv"))
	var cubierta: bool = esc != null and esc.get("_panel") != null   # un panel (teléfono, guía…) encima: lo escrito con UV no debe asomar por sobre él
	if _texto_uv and not _uv:   # la linterna de la mesa, en la mano: alumbra también la libreta
		_texto_uv.visible = mesa_uv and not cubierta
		_texto.mouse_default_cursor_shape = Control.CURSOR_CROSS if mesa_uv else Control.CURSOR_ARROW
	elif _texto_uv:
		_texto_uv.visible = not cubierta
		if _linterna:
			_linterna.visible = not cubierta
	if _texto_uv and _texto_uv.visible:
		_texto_uv.position = _texto.position
		_texto_uv.size = _texto.size
		_texto_uv.get_v_scroll_bar().value = _texto.get_v_scroll_bar().value
		var vp := get_viewport().get_visible_rect().size
		var mat: ShaderMaterial = _texto_uv.material
		var m: Vector2 = _linterna.demo_pos if _linterna and _linterna.demo_pos.x >= 0.0 else get_global_mouse_position()
		mat.set_shader_parameter("luz", m / vp)
		mat.set_shader_parameter("aspecto", vp.x / vp.y)
		mat.set_shader_parameter("radio", 40.0 / vp.y)
		# (E3, logros) lo borrado de esta página ya se alumbró: queda anotado para «Lo que Eliseo borró»
		var con_uv := Datos.libreta.has(_pagina) and "{uv:" in str(Datos.libreta[_pagina].get("texto", ""))
		if con_uv and _uv_disponible() and _texto.get_global_rect().has_point(m) and not Juego.uv_libreta.has(_pagina):
			Juego.uv_libreta[_pagina] = true


func _unhandled_input(ev: InputEvent) -> void:
	if _uv and (ev.is_action_pressed("ui_cancel") or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT)):
		_btn_uv.button_pressed = false
		get_viewport().set_input_as_handled()


## La foto de la hoja tal como se ve ahora (para la hoja que da vuelta). null si no se puede (pruebas sin pantalla).
func _foto_hoja() -> Texture2D:
	var vp := get_viewport()
	if vp == null or DisplayServer.get_name() == "headless":
		return null
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return null
	var escala := Vector2(img.get_size()) / vp.get_visible_rect().size
	var g := Rect2(_libro.global_position + _libro.hoja().position, _libro.hoja().size)
	if g.size.x <= 0.0 or g.size.y <= 0.0:   # (con la libreta todavía en viaje la hoja aún no tiene tamaño)
		return null
	var region := Rect2i(Vector2i(g.position * escala), Vector2i(g.size * escala))
	region = region.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if region.size.x < 4 or region.size.y < 4:
		return null
	return ImageTexture.create_from_image(img.get_region(region))


## Una hoja escrita «de lejos» (papel, rayado y renglones de letra borrosa) para las páginas que pasan entremedio
## al hojear: van tan rápido que no se leen, pero se ve que están escritas. Se hacen 3 distintas y se reusan.
func _hoja_generica(k: int) -> Texture2D:
	var h := _libro.hoja()
	if _genericas.size() < 3 or (_genericas[0] as Texture2D).get_size() != h.size * 2.0:
		_genericas.clear()
		var f := Estilo.fuente(Estilo.F_ELISEO)
		var asc := f.get_ascent(Ajustes.tam(13)) if f else 14.0
		var w := int(h.size.x * 2.0)
		var alto := int(h.size.y * 2.0)
		for v in 3:
			var img := Image.create(w, alto, false, Image.FORMAT_RGBA8)
			img.fill(C_PAPEL)
			var rng := RandomNumberGenerator.new()
			rng.seed = 7100 + v
			var linea := C_PAPEL.lerp(Color(0.35, 0.5, 0.75), 0.32)
			var tinta := C_PAPEL.lerp(C_TINTA, 0.45)
			var y := (_arriba + asc + 2.5) * 2.0
			var fila := 0
			while y < alto - 2:
				img.fill_rect(Rect2i(0, int(y), w, 2), linea)
				if fila >= 1 and y < (_y_pie) * 2.0 and rng.randf() < 0.85:   # una línea de letra: palabras de largo al azar
					var x := int((MARGEN_X + 1.0) * 2.0)
					var fin := int(w - 20 - rng.randf() * w * 0.35)
					while x < fin:
						var largo := rng.randi_range(14, 52)
						img.fill_rect(Rect2i(x, int(y - 9), mini(largo, fin - x), 5), tinta)
						x += largo + rng.randi_range(8, 12)
				y += _paso * 2.0
				fila += 1
			img.fill_rect(Rect2i(int((MARGEN_X - 4.0) * 2.0), 0, 2, alto), C_PAPEL.lerp(Color(0.75, 0.2, 0.2), 0.42))
			_genericas.append(ImageTexture.create_from_image(img))
	return _genericas[k % 3]


## Una hoja en vuelo, encima de lo escrito y debajo del lápiz (cada una nueva queda encima de las anteriores).
func _hoja_en_vuelo(foto: Texture2D, t0: float) -> Volteo:
	var h := _libro.hoja()
	var v := Volteo.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.position = h.position
	v.size = h.size
	v.foto = foto
	v.t = t0
	v.set_meta("fin", 1.0 - t0)   # hacia dónde va (para terminarla si la interrumpen)
	_libro.add_child(v)
	_libro.move_child(v, _lapiz.get_index())
	_en_vuelo.append(v)
	return v


func _terminar_vuelo() -> void:
	if _vuelta:
		_vuelta.kill()
	for v in _en_vuelo:
		if is_instance_valid(v):
			v.queue_free()
	_en_vuelo.clear()
	_hoja.modulate.a = 1.0
	_volteando = false
	_guardar_foto()


## Si llega otro cambio de página con hojas aún en el aire, no se congelan ni desaparecen de golpe: cada una
## termina su vuelo hacia donde iba, más rápido, y se desvanece mientras las nuevas salen encima.
func _interrumpir_vuelo() -> bool:
	if _en_vuelo.is_empty():
		return false
	if _vuelta:
		_vuelta.kill()
	for v: Volteo in _en_vuelo:
		if not is_instance_valid(v):
			continue
		_saliendo.append(v)
		var fin: float = v.get_meta("fin", 1.0)
		var tw := v.create_tween().set_parallel(true)
		tw.tween_property(v, "t", fin, 0.22 * absf(fin - v.t) + 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(v, "modulate:a", 0.0, 0.2).set_delay(0.04)
		tw.chain().tween_callback(func():
			_saliendo.erase(v)
			v.queue_free())
	_en_vuelo.clear()
	_hoja.modulate.a = 1.0
	_volteando = false
	return true


## La foto limpia de la página de ahora, un par de cuadros después de que quedó quieta (para cuando la
## interrumpan: así la hoja que se va no lleva pegadas las hojas que aún venían volando).
func _guardar_foto() -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var id := _pagina
	await get_tree().process_frame
	await get_tree().process_frame
	if id != _pagina or _volteando or not _en_vuelo.is_empty() or not _saliendo.is_empty() or not is_inside_tree():
		return
	var f := _foto_hoja()
	if f:
		_fotos[id] = f


## Pasar página como en una libreta de verdad. Hacia adelante: la hoja de ahora se enrolla hacia el lomo y deja
## ver la siguiente. Hacia atrás: la anterior se desenrolla desde el lomo y se apoya encima. Si se salta lejos
## (con las pestañas, o del mapa), pasan TODAS las hojas de entremedio, escalonadas, una tras otra (hasta 9 a la
## vista; cuantas más, un poquito más rápido cada una: nunca tarda más de un segundo). Cada hoja suena, el lápiz
## rueda y la cinta se mece más mientras más hojas pasan. (Al abrir el panel, nada: solo se escribe la página.)
func _pasar_pagina(suena: bool, adelante: bool = true, cuantas: int = 1, previa: String = "") -> void:
	if _hoja == null or not is_inside_tree() or not suena:
		return
	var interrumpida := _interrumpir_vuelo()
	_hojeo += 1
	var este := _hojeo
	_texto.get_v_scroll_bar().value = 0.0
	var n := clampi(cuantas, 1, 9)
	var empuje := 1.0 + 0.35 * (n - 1)
	_lapiz.empujar((5.0 if adelante else -5.0) * minf(empuje, 2.2))
	_cinta.empujar((0.9 if adelante else -0.9) * minf(empuje, 1.8))
	var dur := 0.62 if n == 1 else lerpf(0.5, 0.36, (n - 2) / 7.0)    # lo que tarda cada hoja
	var paso := 0.0 if n == 1 else lerpf(0.11, 0.06, (n - 2) / 7.0)   # cada cuánto sale la siguiente
	# la foto de la página que se va: la pantalla tal cual, salvo que haya hojas en el aire (entonces la foto
	# limpia guardada de esa página, o una hoja escrita «de lejos» si nunca alcanzó a quedar quieta)
	var foto: Texture2D = _foto_hoja()
	if foto != null and interrumpida:
		foto = _fotos.get(previa, _hoja_generica(1))
	if foto == null:   # (sin pantalla: solo el sonido)
		Audio.play("pagina", -6.0, 0.1)
		return
	_volteando = true
	if adelante:
		_vuelta = create_tween().set_parallel(true)
		# la de arriba es la foto de la página de antes; debajo, las de entremedio (de abajo hacia arriba)
		var hojas: Array = []
		for k in range(n - 1, 0, -1):
			hojas.append(_hoja_en_vuelo(_hoja_generica(k), 0.0))
		hojas.append(_hoja_en_vuelo(foto, 0.0))
		hojas.reverse()   # [0] = la de arriba, la primera que sale
		for k in n:
			_vuelta.tween_property(hojas[k], "t", 1.0, dur).set_delay(k * paso).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_vuelta.tween_callback(Audio.play.bind("pagina", -6.0 - 2.0 * minf(k, 3), 0.12)).set_delay(k * paso)
	else:
		# hacia atrás: abajo queda la página de antes (foto) hasta que la tapen; llegan las de entremedio y al
		# final, encima, la nueva (para fotografiarla ya escrita se espera un cuadro)
		var base := _hoja_en_vuelo(foto, 0.0)
		base.set_meta("fin", 0.0)   # la de abajo no vuela: si la interrumpen, solo se desvanece
		_hoja.modulate.a = 1.0
		base.visible = false
		for v in _saliendo:   # que la foto de la nueva no las lleve
			v.visible = false
		await get_tree().process_frame
		await get_tree().process_frame
		var nueva := _foto_hoja()
		for v in _saliendo:
			if is_instance_valid(v):
				v.visible = true
		base.visible = true
		if este != _hojeo:   # otro cambio de página llegó mientras se esperaba: ese manda
			return
		if nueva == null:
			_terminar_vuelo()
			return
		_hoja.modulate.a = 0.0
		_vuelta = create_tween().set_parallel(true)   # (recién ahora: un tween vacío durante la espera se acaba solo)
		for k in n - 1:
			var v := _hoja_en_vuelo(_hoja_generica(k), 1.0)
			_vuelta.tween_property(v, "t", 0.0, dur).set_delay(k * paso).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_vuelta.tween_callback(Audio.play.bind("pagina", -8.0, 0.12)).set_delay(k * paso)
		var ultima := _hoja_en_vuelo(nueva, 1.0)
		_vuelta.tween_property(ultima, "t", 0.0, dur).set_delay((n - 1) * paso).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_vuelta.tween_callback(Audio.play.bind("pagina", -6.0, 0.1)).set_delay((n - 1) * paso)
	_vuelta.chain().tween_callback(_terminar_vuelo)


## Los hechos que el jugador encontró esta noche, agrupados por la carta de donde salieron.
## (Lo que aquí se anota va con la letra del jugador; la de Eliseo es la de la libreta.)
static func notas_bbcode(grupos: Array) -> String:
	if grupos.is_empty():
		return "[i]%s[/i]" % TranslationServer.translate("Todavía no has anotado nada.\nSubraya frases de las cartas o pasa la lupa por los sobres.")
	var out: Array = []
	for g in grupos:
		var lineas: Array = ["[b]%s[/b]" % (TranslationServer.translate("Carta %d") % g["numero"])]
		for n in g["notas"]:
			lineas.append("• [color=#2c5a2a]%s[/color]" % str(n).replace("[", "[lb]"))
		out.append("\n".join(lineas))
	return "\n\n".join(out)


## Convierte las marcas de libreta.txt a BBCode. `uv`: si la lámpara está activa.
## `llenos`: huecos ya descubiertos (id -> true); se escriben con la letra del jugador
## (verde, cursiva); los demás quedan en blanco y NO revelan la respuesta.
static func a_bbcode(t: String, uv: bool = false, llenos: Dictionary = {}) -> String:
	var r := RegEx.new()
	r.compile("~~(.+?)~~")
	t = r.sub(t, "[color=#a01818][s]$1[/s][/color]", true)
	r.compile("\\[hueco:([a-z0-9_]+)\\|([^\\]]*)\\]")
	var partes := ""
	var pos := 0
	for m in r.search_all(t):
		partes += t.substr(pos, m.get_start() - pos)
		if llenos.has(m.get_string(1)):
			partes += "[color=#2c5a2a][i]%s[/i][/color]" % m.get_string(2)
		else:
			partes += "________"
		pos = m.get_end()
	t = partes + t.substr(pos)
	r.compile("\\{uv:([^}]*)\\}")
	t = r.sub(t, "[color=#5b2a9e]$1[/color]" if uv else "", true)
	r.compile("\\(noche>=\\d+\\)")
	t = r.sub(t, "", true)
	t = t.replace("[arrancada]", "")   # (la rotura se dibuja: ver `_poner_desgarro`)
	return t.strip_edges()
