extends Node
## EL TUTOR (19-oct, Esteban: «que en la primera noche se entienda perfectamente cómo funciona todo; en la noche del
## teléfono, igual»): mira cómo está el escritorio y le dice a la SEÑAL (`senal.gd`) qué es lo siguiente que hay que
## tocar. Una cosa a la vez; en cuanto se hace, la señal pasa a la siguiente. No toca nada del juego: solo mira.
##
## Cuándo se ve:
##   · la noche 1, todo el recorrido completo con la primera carta (y el saco con su primer sobre común y su primera
##     carta rara); la noche 2, el teléfono y la guía (la primera vez que se usan);
##   · después, solo si uno se queda QUIETO (sin clics ni teclas) un rato en ese paso: una ayuda que llega cuando
##     hace falta, no un dedo encima todo el rato;
##   · nunca con las ayudas de la mesa apagadas (Opciones), ni con un panel abierto (salvo los recados y el teléfono).

const Senal := preload("res://scenes/componentes/senal.gd")
const Estilo := preload("res://scenes/componentes/estilo.gd")
const QUIETO := 15.0          # segundos sin hacer nada para que aparezca la ayuda fuera de su noche
const LEER := 9.0             # con la carta recién abierta, primero se lee: los pasos de la lectura esperan esto
const TRAS_LUPA := 2.5        # al dejar la lupa, un respiro antes del paso siguiente (no apenas encuentra algo)

var esc   # el escritorio (sin tipo: se leen sus variables de capa)
var senal: Control
var _quieto := 0.0
var _paso := ""
var _primera := ""            # la carta guiada de la noche 1 (la primera que se toma)
var _libreta_vista := {}      # carta → ya se abrió la libreta con ella en la mesa
var _lupa_usada := {}         # carta → ya se tomó la lupa con ella en la mesa
var _abierta_desde := {}      # carta → segundos desde que se abrió en la mesa
var _tel_guiado := false      # el teléfono ya se usó una vez en esta sesión
var _ofrecido := {}           # carta → segundos que lleva ofrecido el segundo fundamento (el marcador)
var _sobre_visto := {}        # carta → ya se le dio vuelta al sobre cerrado (la noche 1 se pide antes de abrirlo)
var _sin_lupa := {}           # carta → segundos desde que se dejó la lupa
var _calle_ini := {}          # carta → la calle de la libreta al empezar «hojea las calles»
var _hojeo := {}              # carta → ya cambió de pestaña: el papelito calla hasta que se quede quieto

## (19-oct, Esteban: «no se entiende por qué esta es para devolver») Lo que se le explica a la carta guiada de la
## noche 1, en sus pasos: por qué no se entrega, a quién se busca y qué sello va.
const EXPLICA := {
	"n1_comico1": {
		"libreta": "La Municipalidad no está en el barrio: esta vuelve a QUIEN LA ESCRIBIÓ. Lo que encontraste habla de él: búscalo en la LIBRETA",   # i18n
		"sellar": "No hay a quién entregarla aquí: vuelve a quien la escribió → DEVOLVER. (Si dudas, REZAGO la guarda sin entregar)",   # i18n
	},
}


func _init(escritorio) -> void:
	esc = escritorio


func _ready() -> void:
	senal = Senal.new()
	senal.z_index = 50
	esc.add_child(senal)
	esc.child_entered_tree.connect(func(_n): _arriba.call_deferred())
	Juego.noche_iniciada.connect(func(_n): _olvidar())


## (Esteban: «después de ordenar los sobres no salió ningún tutorial») Cada noche (y cada partida nueva desde el menú,
## que no rehace el escritorio) parte de cero: si no, la «primera carta» quedaba la de la partida anterior y la noche 1
## ya no guiaba (solo ayudaba tras un rato quieto).
func _olvidar() -> void:
	_primera = ""
	_paso = ""
	_quieto = 0.0
	for d in [_libreta_vista, _lupa_usada, _abierta_desde, _ofrecido, _sobre_visto, _sin_lupa, _calle_ini, _hojeo]:
		d.clear()
	_tel_guiado = false
	if senal != null:
		senal.ocultar()


## La señal siempre encima de todo lo que se abra después (paneles, recados).
func _arriba() -> void:
	if is_instance_valid(senal) and senal.get_parent() == esc:
		esc.move_child(senal, -1)


func _input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventKey and ev.pressed):
		_quieto = 0.0


func _process(delta: float) -> void:
	_quieto += delta
	var p := _que_toca(delta)
	if p.is_empty():
		senal.ocultar()
		_paso = ""
		_pista_mesa()
		return
	if str(p["id"]) != _paso:
		_paso = str(p["id"])
		_quieto = 0.0
	var siempre: bool = p.get("siempre", false)
	if siempre or _quieto >= (QUIETO if Juego.noche <= 2 else QUIETO * 3.0):   # (20-oct) de la noche 3 en adelante, la ayuda por quedarse quieto tarda 45 s: ya no es tutorial
		senal.mostrar(str(p["id"]), p["donde"], str(p["texto"]), p.get("op", {}))
	else:
		senal.ocultar()
	_pista_mesa()


## El papelito bajo el sobre dice lo mismo que la señal: mientras ella lo dice, él calla (al timbrar no: ahí explica
## para qué sirve cada sello).
func _pista_mesa() -> void:
	var m = esc.get("_mesa")
	if m == null or not is_instance_valid(m) or m.get("_pista") == null:
		return
	var calla: bool = senal.activa() in ["voltear", "lupa_sobre", "abrecartas", "corte", "sacar", "meter", "solapa"]
	(m.get("_pista") as Control).modulate.a = 0.0 if calla else 1.0


# ------------------------------------------------------------------ qué toca ahora

func _que_toca(delta: float) -> Dictionary:
	if not Ajustes.ayudas_mesa or not esc.is_visible_in_tree() or esc.get("_de_manana") or Juego.noche_cerrada_ya:
		return {}
	var fade = esc.get("_fade")   # (19-oct, Esteban: «se vio por encima de la intro y del jueves…») ni con el negro
	if fade != null and is_instance_valid(fade) and fade.visible and fade.modulate.a > 0.01:
		return {}
	var cine = esc.get("_cine_actual")
	if cine != null and is_instance_valid(cine):
		return {}
	# (Esteban: «el halo de las pestañas aparece flotando a la izquierda mientras se abre la libreta») mientras la
	# libreta o el mapa viajan al atril (o el atril se corre), la señal espera a que todo quede quieto
	var viajes = esc.get("_traslados")
	if viajes is Array and viajes.any(func(t): return is_instance_valid(t)):
		return {}
	if esc.get("_apartando"):
		return {}
	var franjas = esc.get("_franjas")
	if franjas is Array and not franjas.is_empty() and is_instance_valid(franjas[0]) and franjas[0].position.y > -30.0:
		return {}
	var panel: Control = esc.get("_panel")
	if panel != null and is_instance_valid(panel):
		var ruta: String = panel.get_script().resource_path if panel.get_script() else ""
		if ruta.ends_with("recados.gd"):
			return _recados(panel)
		var tel = _hallar(panel, "telefono.gd", 4)   # (va dentro de su ventana)
		if tel != null:
			return _telefono(tel)
		return {}
	var saco: Control = esc.get("_saco")
	if saco != null and is_instance_valid(saco):
		return _saco(saco)
	var n1 := Juego.noche == 1
	if esc.carta_en_mesa == "":
		if Juego.en_bandeja() > 0:
			return _p("bandeja", func(): return _g(esc._btn_rezago), tr("Toma un sobre de la ENTRADA"), n1 and _primera == "", {"sin_halo": esc._btn_rezago.invitar, "objeto": esc._btn_rezago})
		if Juego.todas_timbradas():
			return _p("turno", func(): return _g(esc._btn_cerrar_turno), tr("Listo por hoy: cierra el turno"), n1, {"sin_halo": esc._btn_cerrar_turno.invitar, "objeto": esc._btn_cerrar_turno})
		return {}
	if n1 and _primera == "":
		_primera = esc.carta_en_mesa
	var paso := _mesa(esc._mesa, delta, n1 and esc.carta_en_mesa == _primera)
	if not paso.is_empty():   # (Esteban: «el papelito tapa la carta, y a veces hay que releerla») la carta, a la vista
		paso["op"] = (paso["op"] as Dictionary).duplicate()
		paso["op"]["evitar"] = _carta_a_la_vista.bind(esc._mesa)
	return paso


func _p(id: String, donde: Callable, texto: String, siempre: bool, op: Dictionary = {}) -> Dictionary:
	return {"id": id, "donde": donde, "texto": texto, "siempre": siempre, "op": op}


## (25-oct, auditoría: «el mensaje de las pestañas tapa la libreta») la página abierta de la libreta: el papelito no la tapa.
func _hoja_libreta(lib) -> Array:
	return [_g(lib.get("_hoja"))]


## El rectángulo global de un control (vacío si no está a la vista).
func _g(c: Control) -> Rect2:
	if c == null or not is_instance_valid(c) or not c.is_visible_in_tree():
		return Rect2()
	return c.get_global_rect()


## Un rectángulo en coordenadas de `nodo`, a global.
func _a_global(nodo: CanvasItem, r: Rect2) -> Rect2:
	var t := nodo.get_global_transform()
	return Rect2(t * r.position, t.basis_xform(r.size).abs())


# --- los recados de Tito: un clic y el de arriba se va al pinche
func _recados(r) -> Dictionary:
	if not r.get("traer") or r.get("_ocupado") or (r.get("_notas") as Array).is_empty():
		return {}
	var nota: Control = (r.get("_notas") as Array).back()
	var ref: WeakRef = weakref(nota)   # (se va al pinche y se libera: una captura directa reclama «was freed»)
	return _p("recado_%d" % nota.get_instance_id(), func(): return _g(ref.get_ref()) if ref.get_ref() else Rect2(), tr("Clic para seguir leyendo"), Juego.noche == 1,
		{"lado": "abajo", "margen": 8.0, "objeto": nota})


# --- el saco: el de arriba de la pila → su calle (o, la violeta, a la ENTRADA)
func _saco(s) -> Dictionary:
	var n: int = s._en_pila()
	if s.get("_llegada") < s._fin_cascada() or s.get("_ocupado"):
		return {}
	var i: int = s.get("_i")
	var sobres: Array = s.get("sobres")
	if i >= sobres.size():
		return {}
	var rara: bool = sobres[i]["tipo"] == "carta"
	var primera_rara := -1
	for k in sobres.size():
		if sobres[k]["tipo"] == "carta":
			primera_rara = k
			break
	var guiado := Juego.noche == 1 and (i == 0 or i == primera_rara)
	if not s.get("_en_mano"):
		if n <= 0:
			return {}
		return _p("pila_%d" % i, _pila.bind(s), tr("Toma el sobre de arriba de la pila"), guiado,
			{"lado": "arriba", "margen": 8.0, "radio": 2.0})
	if s.get("_arrastrando"):
		return {}
	var vis: Control = s.get("_visual")
	if rara:
		return _p("rara_%d" % i, func(): return s.bandeja_global, tr("Timbre violeta de NO ENTREGADA: arrástrala a la ENTRADA"), guiado,
			{"lado": "der", "objeto": esc._btn_rezago, "gesto": func(): return [vis.get_global_rect().get_center(), (s.bandeja_global as Rect2).get_center()]})
	var sector := str(sobres[i]["sector"])
	return _p("calle_%d" % i, func(): return _a_global(s, s.rect_casillero(sector)), tr("Arrástralo a su calle (mira la dirección)"), guiado,
		{"lado": "abajo", "margen": 8.0, "objeto": _separador(s, sector), "gesto": func(): return [vis.get_global_rect().get_center(), _a_global(s, s.rect_casillero(sector)).get_center()]})


# --- la mesa: abrir, leer, buscar, el sobre nuevo, cerrar y timbrar
func _mesa(m, delta: float, guiada: bool) -> Dictionary:
	var id: String = esc.carta_en_mesa
	if m.get("_lupa") or m.get("_uv") or m.get("_ocupado") or (m.get("_marcando") and not (guiada and (Juego.estados.get(id, {}).get("marcadas", []) as Array).is_empty())):
		if m.get("_lupa"):
			_lupa_usada[id] = true
			_sin_lupa[id] = 0.0
		return {}
	if _lupa_usada.get(id, false):
		_sin_lupa[id] = float(_sin_lupa.get(id, 0.0)) + delta
		if float(_sin_lupa[id]) < TRAS_LUPA:
			return {}
	var fase: String = m.get("_fase")
	match fase:
		"cerrado":
			var u: Control = m.get("_utiles")
			if u != null and u.get("en_mano"):
				return _p("corte", func(): return _a_global(m, m.rect_corte().grow_individual(0, 3, 0, 3)), tr("Deslízalo por el borde de arriba, de lado a lado"), guiada,
					{"lado": "arriba", "margen": 4.0, "radio": 2.0, "gesto": _gesto_corte.bind(m)})
			# (Esteban, 19-oct) la noche 1, el sobre se mira ANTES de abrirlo: primero por los dos lados, después con la
			# lupa (si hay algo que ver en él) y recién cuando se encontró, el abrecartas
			if m.get("_volteado"):
				_sobre_visto[id] = true
			if guiada and not _sobre_visto.get(id, false):
				return _p("voltear", func(): return _a_global(m, m._rect_sobre()),
					tr("Mira el sobre por los dos lados: haz clic en él para darlo vuelta"), true,
					{"lado": "abajo", "margen": 6.0, "radio": 2.0})
			if guiada and _hay_en_sobre(m, id) and not _encontro(id) and not _lupa_usada.get(id, false) and _lupa_lista(m):
				return _p("lupa_sobre", func(): return _g(m._btn_lupa),
					tr("Con la LUPA ves de cerca. Pásala por el sobre: lo que encuentres queda anotado"), true,
					{"lado": "arriba", "margen": 6.0, "objeto": m._btn_lupa})
			return _p("abrecartas", func(): return _a_global(m, Rect2(34, 182, 76, 14)), tr("Ahora ábrelo: toma el ABRECARTAS"), guiada, {"lado": "arriba", "margen": 8.0, "formas": _abrecartas.bind(m)})
		"solapa":
			var ag: Control = m.get("_agarre")
			return _p("sacar", _caja_de.bind(_carta_fuera.bind(m)), tr("Saca la carta: arrástrala hacia arriba"), guiada,
				{"lado": "izq", "margen": 6.0, "formas": _carta_fuera.bind(m), "gesto": _gesto_v.bind(ag, -46.0)})
		"ins_arrastre":
			var ag2: Control = m.get("_agarre")
			return _p("meter", _caja_de.bind(_carta_fuera.bind(m)), tr("Métela en el sobre nuevo: arrástrala hacia abajo"), guiada,
				{"lado": "izq", "margen": 6.0, "formas": _carta_fuera.bind(m), "gesto": _gesto_v.bind(ag2, 46.0)})
		"cerrar_solapa":
			var v: Control = m.get("_visual")
			return _p("solapa", _caja_de.bind(_solapa.bind(v)), tr("Baja la solapa (el triángulo) para cerrarlo"), guiada,
				{"lado": "izq", "margen": 6.0, "formas": _solapa.bind(v), "gesto": _gesto_solapa.bind(v)})
		"sellar":
			var b = m.get("_barra")
			var t_sello := tr("Elige el sello: pasa el mouse por cada uno para ver qué hace. Si dudas, REZAGO la guarda sin entregar")
			if guiada:
				t_sello = tr(str(EXPLICA.get(id, {}).get("sellar", t_sello)))
			return _p("sellar", _caja_de.bind(_sellos.bind(b)), t_sello, guiada, {"lado": "izq", "margen": 6.0, "formas": _sellos.bind(b)})
		"abierta":
			pass
		_:
			return {}
	# leyendo: primero se lee un rato
	_abierta_desde[id] = float(_abierta_desde.get(id, 0.0)) + delta
	if float(_abierta_desde[id]) < LEER and not Juego.carta(id).get("solo_telefono", false):
		return {}
	var e: Dictionary = Juego.estados.get(id, {})
	var atril = esc.get("_atril")
	var en_atril: String = atril.actual if atril != null and is_instance_valid(atril) else ""
	if en_atril == "libreta":
		_libreta_vista[id] = true
	var c: Dictionary = Juego.carta(id)
	var fund: Array = e.get("fundamento", [])
	var marcadas: Array = e.get("marcadas", [])
	var devolver := str(c["solucion"].get("sello", "")) == "devolver"
	var hilo_a: Dictionary = esc.get("_hilo_a")
	var con_alfiler := str(e.get("alfiler", "")) != ""
	if not con_alfiler and not (c.get("guia", []) as Array).is_empty() and (e.get("guia", []) as Array).is_empty() and en_atril == "":
		return _p("tel", func(): return _g(esc._tel), tr("Esta carta se aclara con la GUÍA del TELÉFONO: búscala ahí"), Juego.noche == 2,
			{"lado": "arriba", "margen": 6.0, "objeto": esc._tel})
	# (26-oct, Esteban: «que el tutorial aparezca desde el principio de la carta, así se cree que de verdad hace falta») antes que la lupa y sin esperar a leer. (20-oct, Esteban: «hace falta un tutorial de que esta carta requiere llamar») la carta que solo el teléfono aclara
	if c.get("solo_telefono", false) and (Juego.llamadas.get(id, []) as Array).is_empty() and en_atril == "":
		return _p("tel_llamar", func(): return _g(esc._tel), tr("A esta persona la libreta de Eliseo no la conoce: tendrás que LLAMAR. Abre el TELÉFONO y busca el número en la guía"), Juego.noche == 2,
			{"lado": "arriba", "margen": 6.0, "objeto": esc._tel})
	# (Esteban: «no tiene sentido que me señale la lupa si ya encontré la mancha antes de abrirlo»): solo si no hay nada
	if not con_alfiler and fund.is_empty() and en_atril == "" and not _encontro(id) and not _lupa_usada.get(id, false) and _lupa_lista(m):
		var t_lupa := tr("Cuando termines de leer, pasa la LUPA por la carta y el sobre: busca detalles de quién la espera")
		if devolver:
			t_lupa = tr("Cuando termines de leer, pasa la LUPA por la carta y el sobre: busca detalles de QUIÉN LA ESCRIBIÓ")
		return _p("lupa", func(): return _g(m._btn_lupa), t_lupa, guiada,
			{"lado": "arriba", "margen": 6.0, "objeto": m._btn_lupa})
	# con la casa clavada y el atril abierto: cerrarlo (si no, los SOBRES NUEVOS quedan tapados)
	if con_alfiler and en_atril != "" and hilo_a.is_empty() and not m.hilo_en_mano():
		var x := _equis(atril)
		if x != null:
			return _p("cerrar_atril", func(): return _g(x), tr("Listo: ciérralo para seguir"), guiada, {"lado": "izq", "margen": 4.0, "objeto": x})
	# la LIBRETA abierta: buscar la casa, y probarla con el hilo
	if en_atril == "libreta":
		var lib = atril.contenido_actual()
		if lib == null or not lib.has_method("pagina_actual"):
			return {}
		var pag: String = lib.pagina_actual()
		var calza := pag != "" and Juego.acepta_lugar(id, pag)
		var hoja: Control = lib.get("_texto")
		var atada := fund.any(func(x): return str(x).ends_with("|lib_" + pag))
		if calza and not atada and fund.is_empty():
			if not hilo_a.is_empty():
				return _p("lib_soltar", func(): return _g(hoja), tr("Suéltalo sobre esta página"), guiada, {"lado": "abajo", "margen": 4.0, "radio": 2.0})
			if m.hilo_en_mano():
				if _rojo(m) != Vector2.INF:   # la X roja de lo encontrado está a la vista
					return _p("lib_atar", func(): return _g(hoja), tr("Arrastra desde la X roja (lo que encontraste) hasta esta página: así pruebas que vive aquí"), guiada,
						{"lado": "abajo", "margen": 4.0, "radio": 2.0, "gesto": func(): return [_rojo(m), _g(hoja).get_center()]})
				# (Esteban: «me decía que arrastrara desde la X roja y no había X»): lo encontrado está en el sobre
				var cara := _hallado_en_sobre(m, id)
				if cara != "":
					var sobre: Control = m.get("_sobre_nodo")
					if not m.get("_sobre_grande"):
						return _p("lib_traer", func(): return _g(sobre), tr("Lo que encontraste está en el sobre: haz clic en él para traerlo"), guiada,
							{"lado": "abajo", "margen": 6.0, "radio": 2.0})
					return _p("lib_girar", func(): return _g(sobre), tr("Dale vuelta al sobre (clic en él): lo que encontraste está del otro lado"), guiada,
						{"lado": "abajo", "margen": 6.0, "radio": 2.0})
				if not marcadas.is_empty():
					return _p("lib_atar_sub", func(): return _g(hoja), tr("Arrastra desde lo SUBRAYADO hasta esta página"), guiada, {"lado": "abajo", "margen": 4.0, "radio": 2.0})
				return _p("lib_sin_rojo", func(): return _g(m._btn_lupa), tr("Primero encuentra algo: pasa la LUPA por la carta y el sobre (lo que encuentres queda con una X roja)"), guiada,
					{"lado": "arriba", "margen": 6.0, "objeto": m._btn_lupa})
			return _p("lib_hilo", func(): return _g(m._btn_hilo), tr("¡Es aquí! Toma el HILO rojo para probarlo"), guiada,
				{"lado": "arriba", "margen": 6.0, "objeto": m._btn_hilo})
		if calza or not fund.is_empty():
			# (19-oct) el SEGUNDO fundamento, con el marcador: no hace falta, pero paga más y da la estampilla
			if guiada and fund.size() == 1 and not _marcador_listo(id, delta):
				if marcadas.is_empty():
					return _p("marcador", func(): return _g(m._btn_marcar),
						tr("Con un hilo basta. Con DOS va FUNDAMENTADA: paga más y, si está perfecta, ganas su estampilla. Toma el MARCADOR y subraya otra pista"),
						true, {"lado": "arriba", "margen": 6.0, "objeto": m._btn_marcar})
				if not hilo_a.is_empty():
					return _p("hilo2_soltar", func(): return _g(lib.get("_btn_mapa")), tr("Suéltalo en su casa: «ver en el mapa» y clic en la casa (o en esta página)"), true,
						{"lado": "abajo", "margen": 4.0, "objeto": lib.get("_btn_mapa")})
				if m.hilo_en_mano():
					return _p("hilo2_atar", func(): return _g(hoja), tr("Ahora arrastra el hilo desde lo SUBRAYADO"), true, {"lado": "abajo", "margen": 4.0, "radio": 2.0})
				return _p("hilo2", func(): return _g(m._btn_hilo), tr("Toma el HILO otra vez: desde lo que subrayaste"), true,
					{"lado": "arriba", "margen": 6.0, "objeto": m._btn_hilo})
			if not con_alfiler:
				var chip: Control = lib.get("_btn_mapa")
				return _p("lib_a_mapa", func(): return _g(chip), tr("Ahora clava su casa: «ver en el mapa» y clic en ella"), guiada,
					{"lado": "abajo", "margen": 4.0, "objeto": chip})
		else:
			var sec := _seccion_de(lib, str(c["solucion"].get("lugar", "")))
			var pest: Control = null
			var pestanas: Array = (lib.get("_fila_secciones") as Control).get_children()
			for t in pestanas:
				if str(t.get_meta("id", "")) == sec:
					pest = t
			var bajo_hoja := _bajo_hoja.bind(lib)
			# (26-oct, Esteban: «que desaparezca al clickear otra pestaña, y si me quedo mucho rato sin hacer nada que aparezca de nuevo»)
			if not _calle_ini.has(id):
				_calle_ini[id] = str(lib.get("_seccion"))
			elif str(lib.get("_seccion")) != _calle_ini[id]:
				_hojeo[id] = true
			if pest != null and guiada and _quieto >= 12.0:
				return _p("lib_calle", func(): return _g(pest), tr("Prueba en esta calle: lee quién vive en cada casa"), true, {"lado": "arriba", "margen": 9.0, "brillo": 1.8, "objeto": pest, "tapar": bajo_hoja, "evitar": _hoja_libreta.bind(lib)})
			return _p("lib_hojear", func(): return _g(lib.get("_fila_secciones")), tr("Hojea las calles (pestañas); dentro de cada una van los números. Busca quién calza con lo que dice la carta"), guiada and not _hojeo.get(id, false),
				{"lado": "izq", "margen": 9.0, "brillo": 1.8, "objeto": pestanas, "tapar": bajo_hoja, "evitar": _hoja_libreta.bind(lib)})
	if m.get("_marcando") and guiada and marcadas.is_empty():
		return _p("marcar_frase", func(): return _g(m.get("_fondo_carta")), tr("Haz clic en la frase que dice dónde vive: queda subrayada"), true, {"lado": "izq", "sin_halo": true})
	if m.hilo_en_mano() and en_atril == "":
		return _p("hilo_suelta", _herr.bind("libreta"), tr("Ábrela en la página que lo confirma y suelta ahí el hilo"), guiada, {"lado": "izq", "objeto": _herr_nodo("libreta")})
	if con_alfiler:
		return _p("sobre_nuevo", func(): return _g(esc._btn_sobres), tr("Pasa la carta a un SOBRE NUEVO"), guiada,
			{"lado": "der", "sin_halo": esc._btn_sobres.invitar, "objeto": esc._btn_sobres})
	if en_atril == "mapa":
		return {}   # (el mapa ya lo dice al pie: «Haz clic en una casa para clavar el alfiler»)
	if not _libreta_vista.get(id, false) or fund.is_empty():
		var t := tr("¿Quién la espera y dónde vive? Busca en la LIBRETA de Eliseo a quien calce con la carta y lo que encontraste")
		if devolver:
			t = tr(str(EXPLICA.get(id, {}).get("libreta", tr("No se puede entregar: vuelve a QUIEN LA ESCRIBIÓ. Busca en la LIBRETA quién calza con lo que encontraste"))))
		return _p("libreta", _herr.bind("libreta"), t, guiada, {"lado": "izq", "margen": 6.0, "objeto": _herr_nodo("libreta")})
	return _p("mapa", _herr.bind("mapa"), tr("Ahora clava su casa en el MAPA"), guiada, {"lado": "izq", "margen": 6.0, "objeto": _herr_nodo("mapa")})


## El segundo fundamento se ofrece un rato; si no se toma, se sigue (no es obligatorio).
func _marcador_listo(id: String, delta: float) -> bool:
	_ofrecido[id] = float(_ofrecido.get(id, 0.0)) + delta
	return float(_ofrecido[id]) > 40.0


## (Esteban: «la pestaña abierta no se cierra con línea abajo: se funde con la hoja») De la orilla de arriba de la hoja
## hacia abajo, en global: ahí el halo de las pestañas no brilla (solo su contorno de afuera).
func _bajo_hoja(lib) -> Rect2:
	if lib == null or not is_instance_valid(lib):
		return Rect2()
	var libro: Control = lib.get("_libro")
	var h := _a_global(libro, libro.hoja())
	return Rect2(h.position.x - 60.0, h.position.y, h.size.x + 120.0, h.size.y + 60.0)


## Lo que el papelito no debe tapar en la mesa: la carta abierta (y el sobre en grande, si está traído).
func _carta_a_la_vista(m) -> Array:
	if m == null or not is_instance_valid(m) or m.get("_fase") != "abierta":
		return []
	var out := []
	var fc = m.get("_fondo_carta")
	if fc is Control and (fc as Control).is_visible_in_tree():
		out.append(_g(fc))
	return out


## La equis de cerrar del atril.
func _equis(atril) -> Control:
	for h in atril.get_children():
		if h.get("tipo") == "equis":
			return h
	return null


## Dónde hay algo ROJO en la carta (lo encontrado: de ahí sale el hilo), o INF.
func _rojo(m) -> Vector2:
	# (antes contaba lo «a simple vista» aunque todavía no se hubiera anotado: señalaba una X que no estaba)
	var marcas: Array = m.marcas_para_hilo()
	return marcas[0] if not marcas.is_empty() else Vector2.INF


## La lupa se puede tomar ahora (está en la bandeja y habilitada).
func _lupa_lista(m) -> bool:
	var b: Control = m.get("_btn_lupa")
	return b != null and b.is_visible_in_tree() and not b.get("disabled")


## Lo que ya se encontró de esta carta (con la lupa, la UV o a simple vista) y sirve de pista (no los recuerdos).
func _encontro(id: String) -> bool:
	return not _hallazgos(id).is_empty()


## Las zonas encontradas de esta carta que traen una pista.
func _hallazgos(id: String) -> Array:
	var e: Dictionary = Juego.estados.get(id, {})
	var out: Array = []
	for herr in ["lupa", "uv"]:
		for z in Juego.zonas(id, herr):
			var h := str(z.get("hecho", ""))
			if z["zona"] in e.get(herr, []) and h != "" and not h.begins_with("rec:"):
				out.append(str(z["zona"]))
	for z in Juego.carta(id).get("vista", []):
		if str(z.get("hecho", "")) != "" and Juego.hechos.has(str(z["hecho"])):
			out.append(str(z["zona"]))
	return out


## ¿Hay algo que mirar en el sobre mismo (no en la hoja), con la lupa o a simple vista?
func _hay_en_sobre(m, id: String) -> bool:
	for z in Juego.zonas(id, "lupa") + Juego.carta(id).get("vista", []):
		var zona := str(z["zona"])
		if zona in Juego.ZONAS_A_LA_VISTA or str(z.get("hecho", "")).begins_with("rec:"):
			continue
		if str((m.ZONAS_UI as Dictionary).get(zona, {"lado": "frente"})["lado"]) != "hoja":
			return true
	return false


## La cara del sobre ("frente"/"dorso") donde quedó algo encontrado; "" si todo lo encontrado está en la hoja.
func _hallado_en_sobre(m, id: String) -> String:
	for zona in _hallazgos(id):
		var lado := str((m.ZONAS_UI as Dictionary).get(zona, {"lado": "frente"})["lado"])
		if lado != "hoja":
			return lado
	return ""


## La sección (calle) de la libreta donde está esa casa.
func _seccion_de(lib, lugar: String) -> String:
	for sec in lib.get("_secciones"):
		for pg in sec.get("paginas", []):
			if Datos.mismo_lugar(str(pg), lugar):
				return str(sec["id"])
	return ""


# --- el teléfono: levantar, marcar (o tocar el número en la guía), preguntar
func _telefono(t) -> Dictionary:
	var siempre := Juego.noche <= 2 and not _tel_guiado
	var fase: String = t.get("_fase")
	var guia: Control = t.get("_guia")
	var con_guia := guia != null and is_instance_valid(guia) and guia.is_visible_in_tree()
	match fase:
		"colgado":
			if con_guia:   # (20-oct) con la guía a la vista no hace falta «levantar el auricular»: tocar un número lo levanta solo
				return _p("tel_guia", func(): return _g(guia), tr("Busca el apellido en la GUÍA y toca su número: se marca solo"), siempre, {"lado": "izq", "margen": 4.0})
			return _p("tel_auricular", func(): return _g(t.get("_aparato")), tr("Levanta el auricular"), siempre, {"lado": "der", "margen": 6.0, "objeto": t.get("_aparato")})
		"descolgado", "tono":
			if con_guia:
				return _p("tel_marcar_guia", func(): return _g(guia), tr("Toca un número de la GUÍA (o márcalo en el disco)"), siempre, {"lado": "izq", "margen": 4.0})
			return _p("tel_marcar", func(): return _g(t.get("_disco")), tr("Marca el número en el disco"), siempre, {"lado": "der", "margen": 6.0, "objeto": t.get("_disco")})
		"hablando":
			var nom: Control = t.get("_nombres")
			if nom != null and nom.is_visible_in_tree() and nom.get_child_count() > 0:
				_tel_guiado = true
				return _p("tel_preguntar", func(): return _g(nom), tr("Pregunta por alguien de la carta"), siempre, {"lado": "arriba", "margen": 4.0})
	return {}


# --- los rectángulos y gestos que se recalculan cada cuadro (la mesa se corre al abrir la libreta o el mapa)
func _pila(s) -> Rect2:
	var tam: Vector2 = s.SOBRE_TAM * s.PILA
	return _a_global(s, Rect2(s._pos_arriba(s._en_pila()), tam))


func _gesto_corte(m) -> Array:
	var c: Rect2 = _a_global(m, m.rect_corte())
	return [c.position + Vector2(4, 0), c.end - Vector2(4, 0)]


func _gesto_v(c: Control, dy: float) -> Array:
	var p := _g(c).get_center()
	return [p, p + Vector2(0, dy)]


## Las formas para el halo (globales, al cuadro) y el rectángulo que las encierra (para la flecha y el papelito).
func _abrecartas(m) -> Array:
	var u = m.get("_utiles")
	var tex: Texture2D = Estilo.objeto("abrecartas")
	if tex != null:   # (Esteban: «muchos espacios vacíos; la punta del mango queda fuera»): su misma pintura
		var pose = u.get("pose")
		var xf: Transform2D = (u as CanvasItem).get_global_transform() * Transform2D(pose.ang, pose.punta - u.BANDEJA.position)
		return [{"tex": tex, "en": u.ABRE_RECT, "xform": xf}]
	var a: Vector2 = u.REPOSO
	var largo: float = u.LARGO
	var pts := PackedVector2Array([a + Vector2(0, 0), a + Vector2(9, -2.8), a + Vector2(largo - 4, -3.8), a + Vector2(largo, -1.6),
		a + Vector2(largo, 1.6), a + Vector2(largo - 4, 3.8), a + Vector2(9, 2.8)])
	var t: Transform2D = m.get_global_transform()
	return [{"poli": t * pts}]


func _carta_fuera(m) -> Array:
	var v = m.get("_visual")
	if v == null or not v.has_method("carta_fuera_global"):
		return []
	var pts: PackedVector2Array = v.carta_fuera_global()
	return [{"poli": pts}] if pts.size() >= 3 else []


func _solapa(v) -> Array:
	if v == null or not v.has_method("solapa_global"):
		return []
	return [{"poli": v.solapa_global()}]


func _caja_de(formas: Callable) -> Rect2:
	var out := Rect2()
	var hay := false
	for f in formas.call():
		var pts: PackedVector2Array = f.get("poli", PackedVector2Array())
		if f.has("rect"):
			var rr: Rect2 = f["rect"]
			pts = PackedVector2Array([rr.position, rr.end])
		for q in pts:
			out = out.expand(q) if hay else Rect2(q, Vector2.ZERO)
			hay = true
	return out


func _gesto_solapa(v: Control) -> Array:   # de la punta de la solapa, hacia abajo, por encima del bolsillo
	var r := _g(v)
	var pts: PackedVector2Array = v.solapa_global() if v.has_method("solapa_global") else PackedVector2Array()
	var desde: Vector2 = pts[2] if pts.size() == 3 else r.position + Vector2(r.size.x / 2.0, 6)
	return [desde, r.position + Vector2(r.size.x / 2.0, r.size.y * 0.55)]


## La libreta o el mapa: su ícono en la repisa o, con el atril abierto, su pestaña.
func _herr_nodo(cual: String) -> Control:
	var atril = esc.get("_atril")
	if atril != null and is_instance_valid(atril) and (atril.get("_botones") as Dictionary).has(cual):
		return null   # (la pestaña del atril: basta su rectángulo)
	return esc._herramientas[0 if cual == "libreta" else 1]


func _herr(cual: String) -> Rect2:
	var atril = esc.get("_atril")
	if atril != null and is_instance_valid(atril) and (atril.get("_botones") as Dictionary).has(cual):
		return _g(atril.get("_botones")[cual])
	return _g(esc._herramientas[0 if cual == "libreta" else 1])


## Un nodo (o él mismo) con ese script, buscando hacia adentro hasta `hondo` niveles.
func _hallar(n: Node, sufijo: String, hondo: int):
	if n.get_script() and (n.get_script() as Script).resource_path.ends_with(sufijo):
		return n
	if hondo <= 0:
		return null
	for h in n.get_children():
		var x = _hallar(h, sufijo, hondo - 1)
		if x != null:
			return x
	return null


## Los tres sellos de la barra (sus tacos, como se dibujan), en global.
func _sellos(b) -> Array:
	if b == null or not is_instance_valid(b):
		return []
	var out: Array = []
	var t: Transform2D = b.get_global_transform()
	for i in b.SELLOS.size():
		var c := Vector2(b._cx(), b.Y_SELLO[i])
		var tam: Vector2 = b.CARA
		var r := Rect2(t * (c - tam * 0.5), t.basis_xform(tam).abs())
		out.append({"rect": r, "radio": 3.5})
	return out


## El separador de una calle en el archivador del saco (con su pestaña): su silueta.
func _separador(s, sector: String) -> Control:
	var caj = s.get("_cajon")
	if caj == null:
		return null
	for pz in (caj.get("piezas") as Control).get_children():
		if pz.get("tipo") == "separador" and str((pz.get("sector") as Dictionary).get("id", "")) == sector:
			return pz
	return null
