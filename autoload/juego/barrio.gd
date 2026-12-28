extends "res://autoload/juego/fundamento.gd"
## JUEGO, capa 4: el barrio fuera de la mesa: el teléfono y la guía, el almacén de la Nena, Tito y la radio.

## Las personas del barrio que calzan con lo que escribió el jugador: todas sus palabras (de 3 letras o
## más) tienen que ser el comienzo de alguna palabra del nombre, el apodo o el seudónimo de la persona.
func personas_que_calzan(consulta: String) -> Array:
	var palabras: Array = []
	for w in _sin_acentos(consulta).replace(".", " ").replace(",", " ").replace("·", " ").replace("・", " ").split(" ", false):
		# (en chino, japonés y coreano una palabra de 2 caracteres ya es un nombre: «蒂托»)
		var minimo := 2 if w.unicode_at(0) >= 0x2E80 else 3
		if w.length() >= minimo and not (w in _PALABRAS_VACIAS):
			palabras.append(w)
	var out: Array = []
	if palabras.is_empty():
		return out
	for id in datos.barrio.get("_personas", {}):
		var p: Dictionary = datos.barrio["_personas"][id]
		var suyas: Array = []
		for campo in ["nombre", "apodo", "seudonimo"]:
			for w in _sin_acentos(str(p.get(campo, ""))).replace("(", " ").replace(")", " ").replace("·", " ").replace("・", " ").split(" ", false):
				suyas.append(w)
		var todas := true
		for w in palabras:
			var esta := false
			for s in suyas:
				if s.begins_with(w):
					esta = true
					break
			if not esta:
				todas = false
				break
		if todas:
			out.append(id)
	return out


## El teléfono de una página de la libreta (el kiosco usa el de la casa de Rosa), o "".
func fono_de(lugar_id: String) -> String:
	var l: Dictionary = datos.lugar(lugar_id)
	if l.has("fono"):
		return str(l["fono"])
	if l.has("equivale"):
		return str(datos.lugar(l["equivale"]).get("fono", ""))
	return ""


## Los números que el jugador ya vio en la libreta: [{ lugar, fono, nombre }] (para la agenda).
func agenda() -> Array:
	var out: Array = []
	for id in paginas_vistas:
		var f := fono_de(id)
		if f != "" and int(datos.lugar(id).get("noche_desde", 1)) <= noche:
			out.append({"lugar": id, "fono": f, "nombre": datos.nombre_libreta(id)})
	out.sort_custom(func(a, b): return a["fono"] < b["fono"])
	return out


## La casa (visible esta noche) que tiene ese número, o "". `digitos`: solo números ("526707").
func lugar_por_fono(digitos: String) -> String:
	for l in datos.lugares_visibles(noche):
		if str(l.get("fono", "")).replace(" ", "") == digitos:
			return l["id"]
	return ""


## Un número equivocado: una de las grabaciones; `alguien` si contesta una persona (el original empieza con «—¿Aló?»:
## se mira en el original, que el texto va traducido).
func _equivocado(digitos: String) -> Dictionary:
	var eq: String = _EQUIVOCADO[absi(digitos.hash()) % _EQUIVOCADO.size()]
	return {"estado": "equivocado", "lugar": "", "texto": tr(eq), "alguien": eq.begins_with("—¿Aló?")}


## Qué pasa al marcar un número completo. No cobra nada: como en los teléfonos públicos de verdad, la
## ficha se la traga el aparato solo si alguien contesta (`cobrar_ficha`), y si no, la devuelve.
## { estado: "contesta"|"nadie"|"desconectado"|"propia"|"equivocado", lugar, texto, contestan: bool }
func marcar(digitos: String) -> Dictionary:
	var r := _marcar(digitos)
	r["contestan"] = r["estado"] in ["contesta", "rareza"] or r.get("alguien", false)
	return r


func _marcar(digitos: String) -> Dictionary:
	if digitos == FONO_1979:
		return _marcar_1979()
	for n in datos.secretos.get("numeros", []):   # (E4) los rayados en la baquelita: una sola vez cada uno
		if str(n["numero"]) == digitos:
			if secretos_llamados.has(str(n["id"])):
				return {"estado": "equivocado", "lugar": "", "texto": tr("Tres pitidos y una grabación: «El número que usted marcó no existe»."), "quien": ""}
			return {"estado": "rareza", "lugar": "", "id": str(n["id"]), "quien": str(n["quien"]), "lineas": n["lineas"], "texto": ""}
	var lugar := lugar_por_fono(digitos)
	if lugar == "":
		return _equivocado(digitos)
	var l: Dictionary = datos.lugar(lugar)
	if not l.get("destino", true):
		return {"estado": "propia", "lugar": lugar, "texto": tr("Suena ocupado: es el número de esta misma oficina.")}
	if lugar == "pla_22":
		return {"estado": "desconectado", "lugar": lugar, "texto": tr("Un tono largo y nada más. El teléfono de la casa de Eliseo ya está desconectado.")}
	if l.get("residentes", []).is_empty() or not l.has("contesta"):
		return {"estado": "nadie", "lugar": lugar, "texto": tr("Suena y suena. A esta hora ahí no hay nadie.")}
	# ("que si llamo de nuevo a la misma persona, me reconozca, con un límite") cuántas veces
	# contestaron ya esta noche en esa casa: la segunda te reconocen, la tercera se enojan, después no contestan
	var veces := planilla.filter(func(x): return x.get("lugar", "") == lugar).size()
	var h := absi(lugar.hash())
	if veces >= 3:
		return {"estado": "nadie", "lugar": lugar, "texto": tr(_CANSADOS[h % _CANSADOS.size()])}
	if veces == 2:
		return {"estado": "contesta", "lugar": lugar, "texto": tr(_OTRA_VEZ_2[h % _OTRA_VEZ_2.size()])}
	if veces == 1:
		return {"estado": "contesta", "lugar": lugar, "texto": tr(_OTRA_VEZ[h % _OTRA_VEZ.size()])}
	return {"estado": "contesta", "lugar": lugar, "texto": str(l["contesta"])}


## 79 79 79: el número que no está en la guía. (21-oct) Contesta quien hizo el juego, muy cortito: da las gracias por jugar y manda,
## para la lata, una foto de su gata (el recuerdo `gata`). Una sola vez; después, la grabación de "no existe".
func _marcar_1979() -> Dictionary:
	if llamo_1979:
		return {"estado": "equivocado", "lugar": "", "texto": tr("Tres pitidos y una grabación: «El número que usted marcó no existe»."), "quien": ""}
	return {"estado": "rareza", "lugar": "", "quien": tr("UNA VOZ DE OTRO AÑO"), "lineas": [
		tr("—¿Aló? Uy, llamaste al número que no está en la guía. (Se oye un teclado y, bajito, un ronroneo.)"),
		tr("TÚ: ¿Quién habla?"),
		tr("—El que hizo este correo y escribió todas estas cartas. Dejé este número escondido por si a alguien le daba por probar."),
		tr("—Gracias por quedarte hasta acá y leer con tanto cariño. Te mando algo para la lata: mi gata Kira, que supervisó todo desde el sofá. (Un maullido, muy cerca.)"),
		tr("(Se corta. Después, el tono de marcar.)"),
	], "texto": ""}


## Alguien contestó: la llamada se anota en la planilla (se cobra en la Madrugada). Siempre se puede.
func anotar_llamada(numero: String = "", lugar: String = "") -> bool:
	planilla.append({"numero": numero, "lugar": lugar})
	fichas_usadas += 1
	return true


func cobrar_ficha() -> bool:   # (nombre viejo, de cuando había fichas)
	return anotar_llamada()


## Los nombres que esta carta le dio a conocer al jugador (destinatario, firma, gente que menciona):
## el teléfono los ofrece como tarjetitas para preguntar. Algunos son pistas falsas, a propósito.
func nombres_de_carta(carta_id: String) -> Array:
	if carta_id == "" or not estados.has(carta_id):
		return []
	return carta(carta_id).get("nombres", []).duplicate()


## Las personas que la libreta nombra en páginas que ya se abrieron (`libreta` en barrio.json): se puede preguntar por ellas
## por teléfono aunque ninguna carta las traiga. Ej.: el Rubén, de la página del Aromos 5.
func nombres_de_libreta() -> Array:
	var out: Array = []
	for id in datos.barrio.get("_personas", {}):
		var p: Dictionary = datos.barrio["_personas"][id]
		var pag := str(p.get("libreta", ""))
		if pag != "" and paginas_vistas.has(pag) and datos.libreta.has(pag) and int(datos.libreta[pag]["noche_desde"]) <= noche:
			out.append(str(p["nombre"]))
	return out


## Llamar desde el teléfono público a una casa y preguntar por alguien: cobra la ficha y pregunta.
## Devuelve { ok, costo, texto }: `ok` es si la llamada llegó a hacerse (y se cobró).
func llamar(consulta: String, lugar_id: String) -> Dictionary:
	var costo: int = int(tuning["ficha"])
	if consulta.strip_edges().length() < 3:
		return {"ok": false, "costo": 0, "texto": tr("Primero escribe por quién preguntas.")}
	if lugar_id == "":
		return {"ok": false, "costo": 0, "texto": tr("Elige a qué casa llamar.")}
	anotar_llamada(fono_de(lugar_id), lugar_id)
	return preguntar(consulta, lugar_id).merged({"costo": costo})


## La pregunta, con la ficha ya pagada: «¿Vive ahí…?». { ok, costo, texto, vive, anotado, rumor }. Si `carta_id`
## no está vacío y la respuesta confirma una casa, queda anotada como prueba para el fundamento de esa carta.
## (E6, PROPUESTA_TELEFONO) La libreta es de un muerto; el teléfono es el barrio de HOY:
##   - «No, pero…» (T-A): si quien contesta conoce a esa persona (`sabe` en la casa), dice dónde vive ahora; eso
##     también se anota (con `desde`: la casa que lo dijo). `sabe` puede ser el texto, o { texto, lugar, nota }
##     cuando la persona no vive en ninguna casa (la Gladys murió: el Pato, su hijo, dice que vivían ahí) y el
##     papelito lleva su propia nota.
##   - La Nena (T-B, `rumores` en el almacén): dice dónde vive cualquiera. A la gente de siempre la ubica bien; a la
##     nueva (`nuevo`), la inventa (`nena_dice`). Es un rumor: NO se anota.
func preguntar(consulta: String, lugar_id: String, carta_id: String = "") -> Dictionary:
	var l: Dictionary = datos.lugar(lugar_id)
	var residentes: Array = l.get("residentes", [])
	var texto := ""
	if lugar_id == "pla_22":
		texto = tr("Se corta. El teléfono de la casa de Eliseo ya está desconectado.")
	elif residentes.is_empty():
		texto = tr("Suena y suena. Nadie contesta.")
	else:
		var quienes := personas_que_calzan(consulta)
		for id in quienes:
			if id in residentes:
				_anotar_tel(carta_id, {"lugar": lugar_id, "consulta": consulta})
				texto = str(l.get("si", {}).get(id, tr("«Sí, aquí vive. ¿De parte de quién?»  (Cuelgas antes de contestar.)")))
				return {"ok": true, "costo": 0, "texto": texto, "vive": true, "anotado": carta_id != ""}
		var sabe: Dictionary = l.get("sabe", {})
		for id in quienes:
			if sabe.has(id):
				var s: Variant = sabe[id]
				var dato: Dictionary = s if s is Dictionary else {"texto": str(s)}
				if dato.has("misterio"):   # (18-oct) lo que se supo por teléfono de un misterio de fondo
					misterio[str(dato["misterio"])] = true
				var donde := str(dato.get("lugar", donde_vive(id)))
				if donde != "":
					var entrada := {"lugar": donde, "consulta": consulta, "desde": lugar_id}
					if dato.has("nota"):
						entrada["nota"] = str(dato["nota"])
					_anotar_tel(carta_id, entrada)
				return {"ok": true, "costo": 0, "texto": str(dato.get("texto", "")), "vive": false, "anotado": donde != "" and carta_id != ""}
		if l.get("rumores", false):
			return {"ok": true, "costo": 0, "texto": rumor_de_la_nena(quienes), "vive": false, "rumor": true}
		return {"ok": true, "costo": 0, "texto": tr("«No, aquí no vive nadie con ese nombre.»"), "vive": false}
	return {"ok": true, "costo": 0, "texto": texto, "vive": false}


## Una confirmación por teléfono para el fundamento de la carta (una sola vez por casa y nombre).
func _anotar_tel(carta_id: String, entrada: Dictionary) -> void:
	if carta_id == "":
		return
	var lista: Array = llamadas.get(carta_id, [])
	if not lista.any(func(x): return x["lugar"] == entrada["lugar"] and x["consulta"] == entrada["consulta"]):
		lista.append(entrada)
	llamadas[carta_id] = lista


## Dónde vive hoy esa persona (una casa visible esta noche), o "".
func donde_vive(persona_id: String) -> String:
	for l in datos.lugares_visibles(noche):
		if persona_id in l.get("residentes", []):
			return str(l["id"])
	return ""


## Lo que dice la Nena del almacén (regla 3 de la libreta: «Si no sabes, pregunta en el almacén. La Nena sabe»;
## y en su página: «lo que no sabe lo inventa bien»).
func rumor_de_la_nena(quienes: Array) -> String:
	if quienes.is_empty():
		return tr("—¿Quién? No me suena de la villa, mijo. Y mire que yo conozco a todos, ¿ah?")
	var p: Dictionary = datos.persona(str(quienes[0]))
	if p.has("nena_dice"):
		return str(p["nena_dice"])
	var corto := str(p.get("apodo", str(p.get("nombre", "")).get_slice(" ", 0)))
	var donde := donde_vive(str(quienes[0]))
	if donde == "":
		return tr("—¿%s? Ese ya no es de acá, mijo.") % corto
	if donde.begins_with("can_"):
		return tr("—¿%s? Pa'l otro lado del canal, creo. Allá no hay teléfono, mijo.") % corto
	return tr("—¿%s? En %s, pues. ¿Y para qué lo busca a esta hora?") % [corto, datos.direccion(donde)]


## Lo que la Nena tiene para la noche `n` (algunas cosas solo antes de una noche: `solo_noche`).
func productos_en_venta(n: int) -> Array:
	# (D4) mientras quede pan para esa noche, la Nena no ofrece otro
	var queda_pan := pan_disponible() and pan_hasta >= n
	return productos().filter(func(p): return (not p.has("solo_noche") or int(p["solo_noche"]) == n) and (not p.has("noches") or p["noches"].any(func(x): return int(x) == n)) and not (p["id"] == "pan" and queda_pan))


## Comprar: descuenta la plata. Devuelve false si no alcanza o ya está.
func comprar(id: String) -> bool:
	var p := producto(id)
	if p.is_empty() or comprado(id) or pesos < int(p["precio"]):
		return false
	pesos -= int(p["precio"])
	if p["tipo"] == "siempre":
		compras[id] = noche   # la noche en que se compró (para poder devolverlo esa madrugada; cuenta como true)
	else:
		para_manana.append(id)
	return true


## Lo comprado en esta madrugada (para la noche que viene, o para siempre si se compró hoy). Se puede devolver.
func compras_de_hoy() -> Array:
	var out: Array = para_manana.duplicate()
	for id in compras:
		if compras[id] is int and int(compras[id]) == noche:
			out.append(id)
	return out


## Devolverle algo a la Nena (en la misma madrugada en que se compró): vuelve la plata. false si no se puede.
func devolver_compra(id: String) -> bool:
	var p := producto(id)
	if p.is_empty():
		return false
	if id in para_manana:
		para_manana.erase(id)
	elif compras.get(id) is int and int(compras[id]) == noche:
		compras.erase(id)
	else:
		return false
	pesos += int(p["precio"])
	return true

## Pagarle a la Nena lo del cuaderno antes de que lo cobre sola (el fiado se veía y no se podía
## pagar). Devuelve false si no alcanza o no hay deuda.
func pagar_fiado() -> bool:
	if fiado <= 0 or pesos < fiado:
		return false
	pesos -= fiado
	fiado = 0
	return true


func peldanos_de_tito(carta_id: String) -> Array:
	var a: Dictionary = carta(carta_id).get("ayuda", {})
	var out: Array = []
	for k in ["tito", "relajado", "tito3"]:
		if str(a.get(k, "")) != "":
			out.append(str(a[k]))
	return out


## Lo que dice Tito de esa carta: el peldaño en que va (el primero, si es la primera vez), o el siguiente
## si `avanzar`. { texto, peldano, hay_mas, el_siguiente_cuesta }.
func pista_de_tito(carta_id: String, avanzar: bool = false) -> Dictionary:
	var niveles := peldanos_de_tito(carta_id)
	if niveles.is_empty() or not estados.has(carta_id):
		return {}
	var e: Dictionary = estados[carta_id]
	var n := int(e.get("pistas", 0))
	var con_pan := false
	if n == 0 or avanzar:
		n = mini(n + 1, niveles.size())
		e["pistas"] = n
		# el tercer peldaño, con pan amasado en el platillo: Tito se lo come y no cuesta nada (una vez por noche)
		if n >= 3 and niveles.size() >= 3 and pan_disponible():
			pan_para = carta_id
			pan_estado = "convidado"
			con_pan = true
	var siguiente := n + 1 == niveles.size() and niveles.size() >= 3
	return {"texto": niveles[n - 1], "peldano": n, "hay_mas": n < niveles.size(), "con_pan": con_pan,
		"el_siguiente_cuesta": siguiente and not pan_disponible(), "el_siguiente_con_pan": siguiente and pan_disponible()}


## ¿Hay pan amasado para convidarle a Tito? (en el platillo o guardado para él, y nadie se lo ha comido)
func pan_disponible() -> bool:
	return pan_estado in ["entero", "para_tito"]


## (D4) Comerse el pan con el té: esta noche cada sorbo caliente despeja más rato. Tito ya no tiene pan.
func comer_pan() -> void:
	if pan_estado in ["entero", "para_tito"]:
		pan_estado = "comido"


## (D4) Guardárselo a Tito: queda en su servilleta, a un lado; cuando se le pide la tercera pista, se lo come.
func guardar_pan() -> void:
	if pan_estado == "entero":
		pan_estado = "para_tito"


## Las emisoras que alcanza la radio (algunas piden pilas: `requiere` en radio.json).
func emisoras() -> Array:
	var out: Array = []
	for e in datos.radio.get("emisoras", []):
		# (E4) la estática que tararea el bolero aparece después de haber llamado al 79 79 79
		var req := str(e.get("requiere", ""))
		if req == "" or (llamo_1979 if req == "llamo_1979" else activo(req)):
			out.append(e)
	return out
