extends SceneTree
## PRUEBA DE HUMO de la lógica (sin escenas):
##
##   Godot --headless --path . -s res://tests/smoke.gd
##
## Carga los datos reales, juega la noche 1 con todas las respuestas correctas y
## con errores a propósito, y comprueba el resultado. Imprime "SMOKE: OK" o los fallos.

const DatosScript := preload("res://autoload/datos.gd")
const JuegoScript := preload("res://autoload/juego.gd")
const GuardadoScript := preload("res://autoload/guardado.gd")

var fallos: Array[String] = []


func _init() -> void:
	var datos: Node = DatosScript.new()
	datos.cargar_todo()

	_check(datos.cartas.size() >= 4, "hay al menos 4 cartas cargadas (hay %d)" % datos.cartas.size())
	_check(datos.mismo_lugar("pla_3", "pla_kiosco"), "kiosco y La Plaza 3 son el mismo lugar")
	_check(not datos.mismo_lugar("aro_6", "aro_7"), "Aromos 6 y 7 NO son el mismo lugar")
	_check(datos.direccion("aro_7") == "Pasaje Los Aromos 7", "dirección de aro_7 (%s)" % datos.direccion("aro_7"))
	_check(datos.lugares_visibles(1).size() == 17, "17 lugares en el mapa la noche 1 (hay %d)" % datos.lugares_visibles(1).size())
	_check(datos.destinos_visibles(1).size() == 16, "16 destinos la noche 1 (hay %d)" % datos.destinos_visibles(1).size())
	_check(datos.destinos_visibles(5).size() == 20, "20 destinos la noche 5 (hay %d)" % datos.destinos_visibles(5).size())

	# --- Escenario 1: todo correcto, sin fundamento
	var j: Node = JuegoScript.new()
	j.datos = datos
	j.iniciar_noche(1)
	var ids: Array = j.cartas_de_la_noche().map(func(c): return c["id"])
	_check(ids == ["n1_comico1", "n1_romantico1", "n1_caja1"], "orden de la noche 1 (3 cartas: la postal de Hortensia pasó a la 2): %s" % str(ids))
	_check(not j.todas_timbradas(), "al inicio no hay cartas timbradas")
	for c in j.cartas_de_la_noche():
		var s: Dictionary = c["solucion"]
		j.timbrar(c["id"], s["sello"], s["lugar"])
	_check(j.todas_timbradas(), "tras timbrar las 3, todas_timbradas()")
	var r: Dictionary = j.cerrar_noche()
	# 2000 base + 3×800 + 1 propina (la romántica) × 500 = 4900
	_check(r["pago"] == 4900, "pago con todo correcto = 4900 (fue %d)" % r["pago"])
	_check(j.entrego == 1 and j.retuvo == 0, "caja1 entregada suma 'entregó' (entregó=%d, retuvo=%d)" % [j.entrego, j.retuvo])
	var hay_washington := false
	for n in r["notas_manana"]:
		if "Washington" in n["texto"] or "W.M." in n["texto"]:
			hay_washington = true
	_check(hay_washington, "la nota de la mañana de la carta 1 es la de Washington")

	# --- Escenario 2: error en la carta 1, REZAGO en la caja (también válido) y fundamento
	var j2: Node = JuegoScript.new()
	j2.datos = datos
	j2.iniciar_noche(1)
	j2.timbrar("n1_comico1", "entregar", "aro_6")                                    # mal
	j2.timbrar("n1_romantico1", "entregar", "cas_47", ["f_gata_mistral", "lib_cas_47"])  # bien + fundamento
	j2.timbrar("n1_caja1", "rezago", "")                                             # válido (tambien)
	_check(j2.esta_bien_fundamentada("n1_romantico1"), "fundamento con 2 pistas útiles cuenta")
	_check(not j2.esta_bien_fundamentada("n1_caja1"), "sin fundamento no cuenta")
	var fund_antes: Array = j2.estados["n1_romantico1"]["fundamento"].duplicate()
	j2.estados["n1_romantico1"]["fundamento"] = ["f_gata_mistral"]
	_check(j2.puntos_fundamento("n1_romantico1") == 1 and not j2.esta_bien_fundamentada("n1_romantico1"), "una sola razón bien puesta: medio fundamento (no el entero)")
	j2.estados["n1_romantico1"]["fundamento"] = fund_antes
	# D1 (playtest 14-oct): cualquier hecho de la carta atado a la casa correcta vale, aunque no esté en sus pistas
	_check(not "f_pizca_sal" in j2.carta("n3_suelta3")["pistas"], "(la pizca de sal no está en la lista de pistas)")
	_check(j2.cruce_valido("n3_suelta3", "f_pizca_sal|lib_aro_8"), "un hecho de la carta + la casa correcta: vale")
	_check(not j2.cruce_valido("n3_suelta3", "f_pizca_sal|lib_aro_7"), "un hecho de la carta + otra casa: no vale")
	_check(not j2.cruce_valido("n3_suelta3", "f_gata_mistral|lib_aro_8"), "un hecho de OTRA carta fuera de sus pistas: no vale")
	var r2: Dictionary = j2.cerrar_noche()
	# 2000 + 0 (error: vuelve mañana, sin descuento) + (800+500+300) + 800 = 4400
	_check(r2["pago"] == 4400, "pago del escenario 2 = 4400 (fue %d)" % r2["pago"])
	_check(j2.retuvo == 1 and j2.entrego == 0, "caja1 en REZAGO suma 'retuvo' (entregó=%d, retuvo=%d)" % [j2.entrego, j2.retuvo])
	_check(not r2["lineas"][0]["correcta"], "la carta 1 mal contestada figura como incorrecta")

	# --- Escenario 3: cambiar de opinión
	var j3: Node = JuegoScript.new()
	j3.datos = datos
	j3.iniciar_noche(1)
	j3.timbrar("n1_comico1", "entregar", "aro_6")
	j3.retirar_timbre("n1_comico1")
	_check(j3.estados["n1_comico1"]["estado"] == "abierta", "retirar el timbre devuelve la carta a 'abierta'")

	# --- Hechos
	_check(j3.descubrir_hecho("f_pintura", "n1_comico1"), "primer descubrimiento de un hecho devuelve true")
	_check(not j3.descubrir_hecho("f_pintura", "n1_comico1"), "descubrir dos veces el mismo hecho devuelve false")
	_check(j3.notas_de_carta("n1_comico1").has("f_pintura"), "el hecho aparece en las notas de su carta")

	# --- Oraciones subrayables (M2)
	var j4: Node = JuegoScript.new()
	j4.datos = datos
	j4.iniciar_noche(1)
	var fr: Array = j4.frases_de("n1_comico1")
	_check(fr.size() >= 8, "la carta 1 se parte en oraciones (hay %d)" % fr.size())
	_check(not "[[" in "".join(fr.map(func(f): return f["texto"])), "las marcas [[…]] no llegan al jugador")
	var con_hecho: Array = []
	for i in fr.size():
		if not fr[i]["hechos"].is_empty():
			con_hecho.append(i)
	_check(con_hecho.size() == 2, "la carta 1 tiene 2 oraciones con hecho (hay %d)" % con_hecho.size())
	_check(fr[0]["antes"] == "" and fr[0]["texto"].begins_with("Villa Las Golondrinas"), "la primera oración abre el texto")
	var pd := -1
	for i in fr.size():
		if fr[i]["texto"].begins_with("P.D."):
			pd = i
	_check(pd != -1 and "f_pintura" in fr[pd]["hechos"], "P.D. no se corta en 'P.D.' y lleva f_pintura")
	var rr: Dictionary = j4.marcar_frase("n1_comico1", con_hecho[0])
	_check(rr["marcada"] and rr["relevante"] and rr["nuevos"].size() == 1, "subrayar una oración con hecho lo anota")
	_check(j4.hechos.has(rr["nuevos"][0]), "el hecho queda en Juego.hechos")
	var rr2: Dictionary = j4.marcar_frase("n1_comico1", con_hecho[0])
	_check(not rr2["marcada"] and j4.hechos.has(rr["nuevos"][0]), "quitar el subrayado no borra lo anotado")
	var libre := -1
	for i in fr.size():
		if fr[i]["hechos"].is_empty():
			libre = i
			break
	var rr3: Dictionary = j4.marcar_frase("n1_comico1", libre)
	_check(rr3["marcada"] and not rr3["relevante"] and rr3["nuevos"].is_empty(), "subrayar una oración sin hecho no anota nada")
	j4.poner_en_mesa("n1_comico1")
	j4.abrir_carta("n1_comico1")
	_check(j4.estados["n1_comico1"]["estado"] == "abierta", "abrir_carta pasa de en_mesa a abierta")
	# --- Alfiler y huecos de la libreta (M4)
	_check(j4.carta_activa() == "n1_comico1", "la carta en la mesa/abierta es la activa")
	_check(j4.alfiler_de("n1_comico1") == "", "al inicio no hay alfiler")
	_check(j4.clavar_alfiler("n1_comico1", "aro_7") == "aro_7", "clavar el alfiler en Aromos 7")
	_check(j4.clavar_alfiler("n1_comico1", "aro_6") == "aro_6", "clavarlo en otra casa lo mueve (uno a la vez)")
	_check(j4.clavar_alfiler("n1_comico1", "aro_6") == "", "clavarlo donde ya está lo quita")
	j4.clavar_alfiler("n1_comico1", "aro_7")
	j4.quitar_alfiler("n1_comico1")
	_check(j4.alfiler_de("n1_comico1") == "", "quitar_alfiler lo retira")
	_check(not j4.huecos.has("seudonimo_claudia"), "el hueco de Claudia empieza vacío")
	_check(not j.huecos.is_empty() and j.huecos.has("seudonimo_claudia"), "resolver bien la carta 2 llena el hueco seudonimo_claudia")
	_check(not j2.huecos.is_empty(), "el hueco también se llena en el escenario 2 (carta 2 correcta)")

	# --- Resumen por carta y atajo de F2 (M6)
	var rc: Dictionary = j4.resumen_de_carta("n1_comico1")
	_check(rc["frases_marcadas"] == 1 and rc["frases_relevantes"] == 0, "resumen: 1 frase marcada, 0 relevantes (la libre) (%s)" % str(rc))
	_check(rc["hechos"] == ["f_pasaje_sin_salida"], "resumen: el hecho encontrado en la carta 1 (%s)" % str(rc["hechos"]))
	_check(rc["segundos"] >= 0.0 and rc["fundamento"] == [], "resumen: tiempo y fundamento vacío")
	j4.resolver_con_solucion("n1_caja1")
	_check(j4.estados["n1_caja1"]["estado"] == "timbrada" and j4.estados["n1_caja1"]["lugar"] == "aro_6", "resolver_con_solucion timbra la respuesta correcta (aro_6)")
	_check(j4.evaluar("n1_caja1", j4.estados["n1_caja1"]["sello"], j4.estados["n1_caja1"]["lugar"])["correcta"], "…y es correcta")

	# --- Lupa (M3)
	_check(j4.zonas_de_lupa("n1_comico1") == ["sobre.solapa"], "la carta 1 tiene la solapa como zona de lupa")
	_check(j4.inspeccionar("n1_comico1", "sobre.matasellos").is_empty(), "una zona inexistente no devuelve nada")
	var lu: Dictionary = j4.inspeccionar("n1_comico1", "sobre.solapa")
	_check(lu["hecho"] == "f_pintura" and lu["nuevo"], "la solapa descubre f_pintura la primera vez")
	_check(not j4.inspeccionar("n1_comico1", "sobre.solapa")["nuevo"], "la segunda vez ya no es nuevo")
	_check(j4.hallazgos_de_lupa("n1_comico1").size() == 1, "el hallazgo queda guardado para repintar el visor")
	var lu2: Dictionary = j4.inspeccionar("n1_romantico1", "sobre.borde")
	_check(lu2["hecho"] == "" and not lu2["nuevo"], "una zona sin hecho solo se lee (sobre.borde)")
	var nn: Array = j4.notas_de_la_noche()
	_check(nn.size() == 1 and nn[0]["carta"] == "n1_comico1" and nn[0]["notas"].size() == 2, "notas_de_la_noche: carta 1 con 2 hechos (hay %s)" % str(nn))
	# Todas las cartas: ningún hecho declarado en el cuerpo se pierde al partir en oraciones
	for id in datos.cartas:
		var vistos := {}
		for f in datos.Parser.frases(datos.cartas[id]):
			for h in f["hechos"]:
				vistos[h] = true
		for h in datos.Parser.hechos_en_cuerpo(datos.cartas[id]):
			_check(vistos.has(h), "%s: el hecho %s sigue en alguna oración" % [id, h])

	# --- Noche 2: guía telefónica y paso de una noche a la otra
	_check(not j3.avanzar_noche(), "sin cerrar la noche no se avanza")
	_check(j.avanzar_noche(), "tras cerrar la noche 1 se pasa a la noche 2")
	_check(j.noche == 2 and not j.noche_cerrada_ya, "estamos en la noche 2, sin cerrar")
	_check(j.pesos == 1000 + 4900 - 2900, "los pesos pasan de una noche a la otra: adelanto + pago − pieza y micro (%d)" % j.pesos)
	var ids2: Array = j.cartas_de_la_noche().map(func(c): return c["id"])
	_check(ids2 == ["n2_romantico2", "n1_suelta1", "n2_suelta2", "n2_suelta9", "n2_tragico1", "n2_caja2"], "orden de la noche 2: %s" % str(ids2))
	_check(datos.guia.size() == 12, "la guía de 1979 tiene 12 entradas (hay %d)" % datos.guia.size())
	_check(range(1, 6).all(func(nr): return not datos.recados(nr).is_empty()) and "ENTRADA" in " ".join(datos.recados(1)), "Tito deja recados todas las noches; en la 1 explica qué hacer")
	_check(j2.avanzar_noche() and j2.noche == 2, "la noche 1 cerrada del escenario 2 también avanza")
	_check(j.consultar_guia("n2_caja2", "g_rojas_humberto").get("nuevo", false), "consultar a Rojas, Humberto descubre su hecho")
	_check(j.hechos.has("f_guia_rojas_41"), "…y queda anotado")
	_check(not j.consultar_guia("n2_caja2", "g_rojas_humberto")["nuevo"], "consultarla otra vez ya no es nuevo")
	_check(j.consultar_guia("n2_caja2", "g_araya").is_empty(), "una entrada sin relación con la carta no anota nada")
	_check(j.consultar_guia("", "g_araya").is_empty(), "sin carta delante la guía solo se lee")
	_check(j.resumen_de_carta("n2_caja2")["guia"] == ["g_rojas_humberto", "g_araya"], "el resumen guarda las consultas a la guía")
	for c in j.cartas_de_la_noche():
		var s: Dictionary = c["solucion"]
		j.timbrar(c["id"], s["sello"], s["lugar"])
	_check(j.falta("once"), "la noche 2, sin haber comprado lo de la casa, falta")
	_check(j.necesidades().size() == 1, "lo de la casa (la once y la parafina) es una sola compra (6-oct)")
	j.fiado = 1000
	var p_antes: int = j.pesos
	var r5: Dictionary = j.cerrar_noche()
	_check(j.fiado == 0 and r5["gastos"].any(func(g): return "fiado" in str(g["que"])), "la Madrugada de la noche 2 cobra el fiado de la Nena")
	j.fiado = 700
	var antes_fiado: int = j.pesos
	_check(j.pagar_fiado() and j.fiado == 0 and j.pesos == antes_fiado - 700, "el fiado se puede pagar antes, desde el cuaderno de la Nena")
	_check(not j.pagar_fiado(), "sin deuda no hay nada que pagar")
	j.pesos = antes_fiado   # (lo que sigue cuenta con la plata de antes)
	_check(j.pesos == p_antes + 8800 - 2900 - 1000, "…junto a la pieza y la micro (%d)" % j.pesos)
	# 2000 base + 5×800 + 3 propinas (romántica y las dos sueltas) × 500 = 7500
	_check(r5["pago"] == 8800, "pago de la noche 2 con todo correcto = 8800 (fue %d)" % r5["pago"])
	_check(j.entrego == 4 and j.retuvo == 0, "contador tras 2 noches: entregó=4, retuvo=0 (fue %d/%d)" % [j.entrego, j.retuvo])
	_check(j.huecos.has("seudonimo_hernan"), "acertar la carta de Tiza llena el hueco de Hernán")
	_check(j.evaluar("n2_tragico1", "devolver", "pla_kiosco")["correcta"], "devolver al kiosco también vale para la carta de Rosa")
	_check(not j.evaluar("n2_tragico1", "entregar", "pla_3")["correcta"], "entregar la carta de Rosa NO vale")
	_check(j.evaluar("n2_caja2", "rezago", "")["correcta"], "la caja 2 en REZAGO es válida (retuvo)")
	_check(not j.evaluar("n2_caja2", "entregar", "cas_41")["correcta"], "entregar la caja 2 al 41 actual NO vale")

	# --- Noche 3: lámpara UV, carta neutral y dilema
	_check(j.avanzar_noche() and j.noche == 3, "de la noche 2 cerrada se pasa a la noche 3")
	var ids3: Array = j.cartas_de_la_noche().map(func(c): return c["id"])
	_check(ids3 == ["n3_comico2", "n3_suelta3", "n3_tragico2", "n3_caja3"], "orden de la noche 3: %s" % str(ids3))
	var vieja: Dictionary = j.exportar()   # una partida guardada antes de que existiera una carta, o cuando Javier era de la noche 3
	vieja["estados"].erase("n3_suelta3")
	vieja["estados"]["n3_suelta9"] = j.estado_nuevo()
	j.importar(vieja)
	_check(j.estados.has("n3_suelta3") and j.estados["n3_suelta3"]["estado"] == "en_bandeja", "una partida vieja recibe en la bandeja la carta nueva de su noche al cargar")
	_check(not j.estados.has("n3_suelta9"), "y pierde la carta que ya no es de esa noche (Javier pasó a la noche 2)")
	j.recados_noche = ["Circular de hoy: *Los Castaños…*"]
	var con_recados: Dictionary = j.exportar()
	j.recados_noche = []
	j.importar(con_recados)
	_check(j.recados_noche == ["Circular de hoy: *Los Castaños…*"], "los recados de Tito de esta noche se guardan con la partida")
	j.sono_el_telefono = true
	var con_timbre: Dictionary = j.exportar()
	j.sono_el_telefono = false
	j.importar(con_timbre)
	_check(j.sono_el_telefono and not datos.secretos.get("entrante", {}).get("recado_tito", "").is_empty(), "que sonó el teléfono de las 3:33 se guarda, y Tito tiene qué comentar")
	j.sono_el_telefono = false
	j.recados_noche = []
	_check(j.zonas_de_lupa("n3_caja3", "uv") == ["sobre.dorso"] and j.zonas_de_lupa("n3_caja3") == ["sobre.direccion", "sobre.solapa"], "lupa y UV tienen zonas distintas")
	_check(j.inspeccionar("n3_caja3", "sobre.dorso").is_empty(), "la lupa no ve lo que solo muestra la UV")
	var uv: Dictionary = j.inspeccionar("n3_caja3", "sobre.dorso", "uv")
	_check(uv.get("hecho", "") == "f_nota_madre" and uv["nuevo"], "la UV en el dorso de la caja 3 revela la nota de Eliseo")
	_check(j.estados["n3_caja3"]["uv"] == ["sobre.dorso"] and j.estados["n3_caja3"]["lupa"].is_empty(), "la UV queda aparte de la lupa en el estado")
	var hall: Array = j.hallazgos_de_lupa("n3_caja3")
	_check(hall.size() == 1 and hall[0]["uv"], "los hallazgos distinguen los de la UV")
	_check(j.carta("n3_suelta3")["neutral"], "la carta de la Pincoya es neutral")
	_check(j.evaluar("n3_suelta3", "devolver", "aro_8")["correcta"] and not j.evaluar("n3_suelta3", "rezago", "")["correcta"], "la Pincoya: se devuelve; archivarla ya no vale (D3, 4-oct)")
	_check(not j.evaluar("n3_suelta3", "entregar", "aro_8")["correcta"], "la Pincoya NO se entrega")
	_check(j.evaluar("n3_tragico2", "entregar", "pla_kiosco")["correcta"], "la foto de Iris se entrega también al kiosco")
	_check(not j.evaluar("n3_tragico2", "entregar", "pla_15")["correcta"], "…pero no a la Sede vecinal")
	_check(j.consultar_guia("n3_tragico2", "g_leiva")["hecho"] == "f_guia_leiva_5", "la guía da a Leiva en La Plaza 5")
	_check(j.consultar_guia("n3_caja3", "g_soto")["hecho"] == "f_guia_soto_120", "la guía da a Gladys Soto en la Av. 120")
	for c in j.cartas_de_la_noche():
		var s3: Dictionary = c["solucion"]
		j.timbrar(c["id"], s3["sello"], s3["lugar"])
	var r6: Dictionary = j.cerrar_noche()
	# 2000 base + 800 (cómica) + 800+500 (suelta, con propina) + 800+500 (Javier, E6) + 800 + 800
	_check(r6["pago"] == 5700, "pago de la noche 3 con todo correcto = 5700 (fue %d)" % r6["pago"])
	_check(j.entrego == 7 and j.retuvo == 0, "contador tras 3 noches: entregó=7 (caja 3 vale ×2), retuvo=0 (fue %d/%d)" % [j.entrego, j.retuvo])
	var hay_pato := false
	for n in r6["notas_manana"]:
		if "quedé" in n["texto"]:
			hay_pato = true
	_check(hay_pato, "entregar la caja 3 deja la nota de Patricio para mañana")

	# --- Noche 4 (sin archivador; la letra se reconoce con la lupa si ya se leyó la otra carta)
	_check(j.avanzar_noche() and j.noche == 4, "de la noche 3 se pasa a la noche 4")
	var ids4: Array = j.cartas_de_la_noche().map(func(c): return c["id"])
	_check(ids4 == ["n4_romantico3", "n4_suelta4", "n4_suelta7", "n4_suelta5", "n4_caja4"], "orden de la noche 4: %s" % str(ids4))
	j.poner_en_mesa("n4_romantico3")
	j.abrir_carta("n4_romantico3")
	var ins: Dictionary = j.inspeccionar("n4_romantico3", "hoja.papelito")
	_check(ins.get("nuevo", false) and j.hechos.has("f_letra_washington") and "1979" in str(ins["texto"]), "leíste la carta del 79: la lupa en el papelito de Pincel reconoce la letra de Washington")
	_check(j.inspeccionar("n4_caja4", "sobre.remite").get("hecho", "") == "f_mismo_remite", "el remite de la caja 4 recuerda la carta de Iris (leída la noche 3)")
	_check(j.zonas_de_lupa("n4_caja4", "uv") == ["sobre.dorso"], "la caja 4 se lee con UV en el dorso")
	_check(j.evaluar("n4_suelta4", "entregar", "pla_26")["correcta"] and not j.evaluar("n4_suelta4", "entregar", "pla_kiosco")["correcta"], "la despedida se entrega en La Plaza 26, no en el kiosco")
	_check(j.evaluar("n4_suelta5", "entregar", "av_128")["correcta"] and not j.evaluar("n4_suelta5", "entregar", "pla_15")["correcta"], "el aviso de corte va a la Nena, no a la sede")
	for c in j.cartas_de_la_noche():
		var s4: Dictionary = c["solucion"]
		j.timbrar(c["id"], s4["sello"], s4["lugar"])
	var r7: Dictionary = j.cerrar_noche()
	# 2000 base + 1300 (romántica) + 1300 (suelta 4) + 1300 (suelta 5) + 800 (caja 4)
	_check(r7["pago"] == 8000, "pago de la noche 4 con todo correcto = 8000 (fue %d)" % r7["pago"])
	_check(j.entrego == 11 and j.retuvo == 0, "contador tras 4 noches: entregó=11 (fue %d/%d)" % [j.entrego, j.retuvo])
	_check(r7["final"] == "" and j.final == "", "la noche 4 no tiene final")

	# --- Noche 5: carta condicional y final
	_check(j.avanzar_noche() and j.noche == 5, "de la noche 4 se pasa a la noche 5")
	var ids5: Array = j.cartas_de_la_noche().map(func(c): return c["id"])
	_check(ids5 == ["n5_romantico4", "n5_suelta8", "n5_comico3", "n5_suelta6", "n5_caja5"], "entregaste la caja 4: la carta de Rosa a Arturo (fue %s)" % str(ids5))
	_check(j.evaluar("n5_suelta6", "entregar", "can_3")["correcta"] and not j.evaluar("n5_suelta6", "entregar", "can_5")["correcta"], "la carta a Arturo va a la casa 3 de Villa El Canal")
	_check(not j.cruce_valido("n5_suelta6", "f_destinatario_arturo|lib_can_3") and j.cruce_valido("n5_suelta6", "f_vive_solo_canal|lib_can_3") and j.cruce_valido("n5_suelta6", "f_volvio_95|casa:can_3"),
		"A-21: el nombre de Arturo no lo trae la ficha de la casa 3 (no prueba); «vive solo» y «volvió el 95» sí")
	_check(j.evaluar("n5_comico3", "devolver", "aro_7")["correcta"] and not j.evaluar("n5_comico3", "entregar", "aro_7")["correcta"], "Pincel a la radio: se devuelve a Aromos 7")
	_check(j.evaluar("n5_romantico4", "entregar", "av_112")["correcta"] and not j.evaluar("n5_romantico4", "entregar", "av_128")["correcta"], "la carta a «el panadero» va a la 112, no a la Nena")
	_check(j.zonas("n5_caja5").any(func(z): return z.get("recuerda", "") == "n4_caja4"), "la firma de la caja 5 recuerda las notas de la caja 4")
	for c in j.cartas_de_la_noche():
		var s5: Dictionary = c["solucion"]
		j.timbrar(c["id"], s5["sello"], s5["lugar"])
	var r8: Dictionary = j.cerrar_noche()
	# 2000 base + 1300 (romántica) + 800 (cómica) + 1300 (suelta 6) + 800 (caja 5)
	_check(r8["pago"] == 7500, "pago de la noche 5 con todo correcto = 7500 (fue %d)" % r8["pago"])
	_check(j.entrego == 15 and j.retuvo == 0, "contador final: entregó=15 (fue %d/%d)" % [j.entrego, j.retuvo])
	_check(j.final == "calido" and r8["final"] == "calido", "entregar la carta final con todo entregado: final cálido (fue %s)" % j.final)
	_check(not j.hay_siguiente_noche() and not j.avanzar_noche(), "no hay noche 6")
	_check(datos.finales.has("calido") and datos.finales.has("agridulce"), "los dos finales tienen texto")

	# La otra rama de la noche 5 y el final agridulce
	var j8: Node = JuegoScript.new()
	j8.datos = datos
	j8.iniciar_noche(4)
	for c in j8.cartas_de_la_noche():
		var s: Dictionary = c["solucion"]
		var sello: String = "rezago" if c["id"] == "n4_caja4" else s["sello"]
		j8.timbrar(c["id"], sello, "" if sello == "rezago" else s["lugar"])
	j8.cerrar_noche()
	_check(j8.avanzar_noche(), "se avanza a la noche 5 retuviendo la caja 4")
	var ids5b: Array = j8.cartas_de_la_noche().map(func(c): return c["id"])
	_check(ids5b == ["n5_romantico4", "n5_suelta8", "n5_comico3", "n5_suelta6b", "n5_caja5"], "retuviste la caja 4: en vez de la carta de Rosa, la de Gladys a Tito (fue %s)" % str(ids5b))
	_check(j8.retuvo == 2 and j8.entrego == 2, "tras la noche 4 con la caja 4 retenida: retuvo=2, entregó=2 (fue %d/%d)" % [j8.retuvo, j8.entrego])
	_check(j8.evaluar("n5_suelta6b", "entregar", "can_9")["correcta"] and not j8.evaluar("n5_suelta6b", "entregar", "av_120")["correcta"], "la carta de Gladys va al Tito (Canal 9), no a la mamá del Pato (Av. 120)")
	_check(j8.evaluar("n5_suelta6b", "entregar", "av_100")["correcta"] and j8.acepta_lugar("n5_suelta6b", "av_100") and not j8.acepta_lugar("n5_comico3", "av_100"),
		"18-oct: la carta al Tito también se entrega en la oficina (y solo esa)")
	_check(j8.cruce_valido("n5_suelta6b", "f_buzon_oficina|casa:av_100") and j8.cruce_valido("n5_suelta6b", "f_turno_noche|casa:av_100"), "…y se puede fundamentar con lo que dice la carta")
	for c in j8.cartas_de_la_noche():
		var s: Dictionary = c["solucion"]
		var sello: String = "rezago" if c["id"] == "n5_caja5" else s["sello"]
		j8.timbrar(c["id"], sello, "" if sello == "rezago" else s["lugar"])
	j8.cerrar_noche()
	_check(j8.final == "agridulce", "archivar la carta final: final agridulce (fue %s)" % j8.final)
	# Entregar la final pero retener más de lo entregado también es agridulce
	var j9: Node = JuegoScript.new()
	j9.datos = datos
	j9.iniciar_noche(5)
	j9.retuvo = 5
	for c in j9.cartas_de_la_noche():
		var s: Dictionary = c["solucion"]
		j9.timbrar(c["id"], s["sello"], s["lugar"])
	j9.cerrar_noche()
	_check(j9.final == "agridulce", "entregar la final pero con más retenido que entregado: agridulce (fue %s; entregó %d, retuvo %d)" % [j9.final, j9.entrego, j9.retuvo])
	for n in [j8, j9]:
		n.free()

	# El dilema en REZAGO: suma retuvo ×2
	var j7: Node = JuegoScript.new()
	j7.datos = datos
	j7.iniciar_noche(3)
	j7.timbrar("n3_comico2", "entregar", "aro_7")
	j7.timbrar("n3_suelta3", "rezago", "")
	j7.timbrar("n3_tragico2", "rezago", "")
	j7.timbrar("n3_caja3", "rezago", "")
	j7.cerrar_noche()
	_check(j7.retuvo == 3 and j7.entrego == 0, "REZAGO en la foto (1) y en la caja 3 (2): retuvo=3; la Pincoya es neutral (fue %d/%d)" % [j7.retuvo, j7.entrego])
	j7.free()

	# --- Teléfono público: una ficha, una pregunta
	var jt: Node = JuegoScript.new()
	jt.datos = datos
	jt.iniciar_noche(1)
	_check(jt.personas_que_calzan("washington") == ["washington"], "«washington» calza con Washington Muñoz")
	_check("elena" in jt.personas_que_calzan("Rojas"), "«Rojas» calza con Elena Rojas de Muñoz")
	_check(jt.personas_que_calzan("Muñoz").size() == 2, "«Muñoz» calza con Washington y con Elena")
	_check(jt.personas_que_calzan("ibarra").size() == 2, "«Ibarra» calza con Ramón y con Patricia")
	_check(jt.personas_que_calzan("el pato") == ["pato"], "«el pato» calza con Patricio (el artículo no cuenta)")
	_check(jt.personas_que_calzan("tiza") == ["claudia"], "el seudónimo «Tiza» calza con Claudia")
	_check(jt.personas_que_calzan("de la").is_empty(), "solo artículos no calzan con nadie")
	# (la PLANILLA de llamadas) se llama aunque no haya plata; se cobra en la Madrugada
	jt.pesos = 0
	var ll: Dictionary = jt.llamar("Teresa Quiroz", "aro_6")
	_check(ll["ok"] and jt.pesos == 0 and jt.planilla.size() == 1 and jt.fichas_usadas == 1, "sin plata igual se llama: va a la planilla (no se cobra al tiro)")
	_check("Sí, aquí vive" in ll["texto"], "Teresa vive en Aromos 6")
	jt.pesos = 1000
	ll = jt.llamar("Teresa", "aro_7")
	_check(ll["ok"] and "No, aquí no vive" in ll["texto"] and jt.pesos == 1000 and jt.planilla.size() == 2, "…y en Aromos 7 no vive")
	ll = jt.llamar("Eliseo", "pla_22")
	_check("desconectado" in ll["texto"], "la casa de Eliseo ya no tiene teléfono")
	jt.pesos = 900
	ll = jt.llamar("Nena", "pla_15")
	_check("Nadie contesta" in ll["texto"], "en la sede nadie contesta")
	var antes: int = jt.pesos
	ll = jt.llamar("ab", "aro_6")
	_check(not ll["ok"] and ll["costo"] == 0 and jt.pesos == antes, "preguntar por nadie no cobra")
	_check(not jt.llamar("Teresa", "")["ok"], "sin casa elegida no hay llamada")
	_check(jt.marcar("526707")["lugar"] == "aro_7" and jt.marcar("526707")["estado"] == "contesta", "el 52 67 07 es la casa de los Muñoz y contesta")
	_check(jt.marcar("527022")["estado"] == "desconectado", "el teléfono de Eliseo está desconectado")
	_check(jt.marcar("526707")["contestan"] and not jt.marcar("527022")["contestan"] and not jt.marcar("521000")["contestan"], "la ficha se cobra solo si alguien contesta (en la casa de Eliseo y en la oficina, no)")
	var p0: int = jt.pesos
	_check(jt.preguntar("Teresa", "aro_6")["ok"] and jt.pesos == p0, "preguntar con la ficha ya cobrada no cobra de nuevo")
	# Te reconocen si vuelves a llamar, y a la cuarta ya no contestan
	jt.planilla = []
	var primera: String = jt.marcar("526707")["texto"]
	jt.anotar_llamada("526707", "aro_7")
	var segunda: Dictionary = jt.marcar("526707")
	_check(segunda["estado"] == "contesta" and segunda["texto"] != primera, "a la segunda llamada te reconocen")
	jt.anotar_llamada("526707", "aro_7")
	jt.anotar_llamada("526707", "aro_7")
	_check(not jt.marcar("526707")["contestan"], "a la cuarta llamada a la misma casa ya no contestan")
	_check(jt.marcar("526706")["texto"] == str(jt.datos.lugar("aro_6")["contesta"]), "las otras casas no se enteran")
	# el número que no está en la guía
	jt.llamo_1979 = false
	var r79: Dictionary = jt.marcar("797979")
	_check(r79["estado"] == "rareza" and r79["contestan"] and r79["lineas"].size() >= 3, "el 79 79 79 contesta (quien hizo el juego)")
	_check(jt.recibir_recuerdo("gata") and not jt.recibir_recuerdo("gata"), "la llamada manda la foto de la gata a la lata, una sola vez")
	jt.recuerdos.erase("gata")
	jt.llamo_1979 = true
	_check(jt.marcar("797979")["estado"] == "equivocado", "…pero una sola vez")
	jt.llamo_1979 = false
	jt.planilla = []
	jt.iniciar_noche(1)
	var c_t := "n1_caja1"
	jt.estados[c_t]["fundamento"] = ["f_x_que_no_existe"]
	jt.preguntar("Teresa", "aro_6", c_t)
	var tel_ids: Array = jt.candidatos_fundamento(c_t).filter(func(c): return c["grupo"] == "telefono").map(func(c): return c["id"])
	_check(tel_ids.size() == 1, "un «sí, aquí vive» queda como prueba para el fundamento de la carta (%s)" % str(tel_ids))
	var pista0: String = jt.carta(c_t)["pistas"][0]
	jt.estados[c_t]["fundamento"] = [pista0, tel_ids[0]] if tel_ids.size() > 0 else [pista0]
	_check(jt.esta_bien_fundamentada(c_t), "una pista + la confirmación por teléfono en la casa correcta = bien fundamentada")
	jt.preguntar("Teresa", "aro_7", c_t)
	_check(jt.candidatos_fundamento(c_t).filter(func(c): return c["grupo"] == "telefono").size() == 1, "un «no vive» no se anota")
	# (E6, PROPUESTA_TELEFONO) «No, pero…», la Nena y la carta que solo se resuelve llamando
	var c_j := "n2_suelta9"
	jt.estados[c_j] = jt.estados[c_t].duplicate(true)   # (es de la noche 2: se le arma su estado aquí)
	jt.estados[c_j]["fundamento"] = []
	var r_n: Dictionary = jt.preguntar("Javier Cáceres", "av_128", c_j)
	_check(r_n.get("rumor", false) and "Teresa" in str(r_n["texto"]) and not jt.llamadas.has(c_j), "la Nena se equivoca con el estudiante nuevo, y lo suyo no se anota")
	_check("Aromos 7" in jt.rumor_de_la_nena(jt.personas_que_calzan("Elena Rojas")), "a la gente de siempre la Nena la ubica bien")
	var r_t: Dictionary = jt.preguntar("Javier Cáceres", "aro_6", c_j)
	var tel_j: Array = jt.candidatos_fundamento(c_j).filter(func(c): return c["grupo"] == "telefono")
	_check(r_t.get("anotado", false) and tel_j.size() == 1 and tel_j[0]["id"] == "tel:aro_8:Javier Cáceres", "«No, pero…»: Teresa dice dónde vive Javier y queda anotado para el fundamento (%s)" % str(tel_j))
	jt.agregar_cruce(c_j, "f_senora_sola", "lib_aro_8")
	_check(jt.puntos_fundamento(c_j) == 0, "a Javier no lo prueba la libreta de Eliseo (solo_telefono)")
	jt.estados[c_j]["fundamento"] = []
	var tel_id: String = tel_j[0]["id"] if tel_j.size() > 0 else ""
	jt.agregar_cruce(c_j, "f_senora_sola", tel_id)
	jt.agregar_cruce(c_j, "f_seis_u_ocho", tel_id)
	_check(jt.esta_bien_fundamentada(c_j), "la carta + el teléfono fundamentan la carta de Javier")
	# (auditoría 17-oct, A-7) un hilo de la carta a la casa vale si hay OTRO que pasa por la llamada que calza
	jt.estados[c_j]["fundamento"] = []
	jt.agregar_cruce(c_j, "f_seis_u_ocho", "casa:aro_8")
	_check(jt.puntos_fundamento(c_j) == 0, "sin llamada, el «¿6 u 8?» contra el mapa no prueba nada")
	jt.agregar_cruce(c_j, "f_senora_sola", tel_id)
	_check(jt.esta_bien_fundamentada(c_j), "con la llamada que calza, el «¿6 u 8?» contra el mapa acompaña y vale")
	_check(jt.cruce_valido(c_j, tel_id + "|casa:aro_8") and jt.cruce_valido(c_j, tel_id + "|lib_aro_8"), "el hilo también sale del papelito de la llamada hacia la casa que lo confirma")
	_check(not jt.cruce_valido(c_j, tel_id + "|casa:aro_6"), "…pero no hacia otra casa")
	_check(not jt.cruce_valido("n1_caja1", tel_id + "|casa:aro_8"), "…ni con la llamada de otra carta")
	_check(jt.preguntar("Javier", "aro_8", c_j)["vive"], "en el 8, Hortensia dice que sí vive")
	_check(jt.preguntar("Elena Rojas", "cas_41", "n2_caja2").get("anotado", false), "los Contreras saben dónde está la Elena Rojas de la guía")
	# (playtest 15-oct) en la botillería, el Pato reconoce a su mamá: la Gladys murió, pero ese es el hogar del hijo
	var r_g: Dictionary = jt.preguntar("Gladys Soto Cárcamo", "av_120", "n3_caja3")
	var tel_g: Array = jt.llamadas.get("n3_caja3", [])
	_check(r_g.get("anotado", false) and "mamá" in str(r_g["texto"]) and tel_g.size() == 1 and tel_g[0]["lugar"] == "av_120", "preguntar por la Gladys en el 120: el Pato dice que era su mamá y queda anotado (%s)" % str(tel_g))
	_check("murió" in jt.rumor_de_la_nena(jt.personas_que_calzan("Gladys Soto")), "la Nena sabe que la Gladys murió")
	_check(jt.preguntar("Gladys Soto", "av_120", "n3_caja3").get("anotado", false) and jt.preguntar("Patricio Soto Cárcamo", "av_120", "n3_caja3").get("anotado", false),
		"en el 120 vale preguntar por la Gladys (como la nombra la guía) o por el Pato")
	_check(jt.cruce_valido("n3_caja3", "f_gladys_destinataria|tel:av_120:Gladys Soto Cárcamo"), "lo que dijo el Pato fundamenta entregarle a él la carta de su mamá")
	_check("Tiza" in jt.nombres_de_carta("n1_romantico1") and "El Madrugador" in jt.nombres_de_carta("n1_romantico1"), "la carta de la radio deja conocer a Tiza y al Madrugador")
	_check(jt.marcar("521000")["estado"] == "propia", "el número de la oficina da ocupado")
	_check(jt.marcar("424242")["estado"] == "equivocado", "un número que no existe es equivocado")
	jt.ver_pagina("pla_kiosco")
	_check(jt.agenda().size() == 1 and jt.agenda()[0]["fono"] == "52 70 03", "la página del kiosco anota el fono de Rosa en la agenda")
	jt.reiniciar()
	_check(jt.fichas_usadas == 0 and jt.pesos == 1000, "reiniciar la partida borra las fichas usadas y vuelve al adelanto")
	# --- el almacén
	jt.pesos = 2000
	_check(jt.comprar("pan") and jt.pesos == 1500 and jt.comprado("pan") and not jt.activo("pan"), "comprar pan: se paga al tiro y se usa mañana")
	_check(not jt.comprar("pan"), "lo de mañana no se compra dos veces")
	var antes_dev: int = jt.pesos
	_check(jt.compras_de_hoy() == ["pan"] and jt.devolver_compra("pan") and jt.pesos == antes_dev + 500 and not jt.comprado("pan"), "lo comprado esta madrugada se puede devolver (vuelve la plata)")
	_check(not jt.devolver_compra("pan"), "lo que no se compró no se devuelve")
	_check(jt.comprar("pan"), "y se puede volver a comprar")
	_check(jt.fiado == 1000, "al empezar, el adelanto queda anotado como fiado")
	_check(not jt.comprar("lupa_joyero") and jt.pesos == 1500, "sin plata no se compra (y no cobra)")
	_check(jt.comprar("once") and "once" in jt.para_manana, "la once se compra para mañana")
	jt.noche = 3
	jt.esta_noche = []
	jt.sopaipilla_noche = 0
	_check(jt.falta("once") and jt.sin_once(), "sin la once, se nota (agua caliente en vez de té)")
	jt.sopaipilla_noche = 3
	_check(not jt.sin_once(), "la noche de la sopaipilla de Tito no se nota")
	jt.noche = 4
	_check(jt.sin_once(), "la sopaipilla es una sola vez: la noche siguiente sí se nota")
	jt.noche = 1
	jt.sopaipilla_noche = 0
	_check(jt.productos_en_venta(5).any(func(p): return p["id"] == "velas") and not jt.productos_en_venta(3).any(func(p): return p["id"] == "velas"),
		"las velas solo se venden antes del corte de luz (noche 5)")
	jt.pesos += 1500
	_check(jt.comprar("pilas") and jt.activo("pilas") and jt.emisoras().size() == 6, "las pilas son para siempre y la radio alcanza una emisora más")
	jt.noche_cerrada_ya = true
	jt.avanzar_noche()
	_check(jt.activo("pan") and not jt.comprado("pan"), "a la noche siguiente el pan está en uso")
	_check(jt.pan_disponible() and jt.pan_estado == "entero" and jt.pan_hasta == jt.noche + 1, "D4: un pan entero en el platillo, que dura esta noche y la siguiente")
	_check(not jt.productos_en_venta(jt.noche + 1).any(func(p): return p["id"] == "pan"), "mientras quede pan, la Nena no vende otro")
	jt.guardar_pan()
	_check(jt.pan_estado == "para_tito" and jt.pan_disponible(), "guardado para Tito, sigue ahí para él")
	var ex: Dictionary = jt.exportar()
	_check(ex["compras"].has("pilas") and "pan" in ex["esta_noche"] and ex["pan_estado"] == "para_tito", "las compras (y el pan de Tito) se guardan con la partida")
	jt.noche_cerrada_ya = true
	jt.avanzar_noche()
	_check(jt.pan_estado == "para_tito" and jt.pan_disponible() and not jt.activo("pan"), "a la segunda noche el pan sigue en su servilleta")
	jt.comer_pan()
	_check(jt.pan_estado == "comido" and not jt.pan_disponible(), "comérselo con el té: Tito ya no tiene pan")
	jt.noche_cerrada_ya = true
	jt.avanzar_noche()
	_check(jt.pan_estado == "" and jt.productos_en_venta(jt.noche + 1).any(func(p): return p["id"] == "pan"), "pasadas sus dos noches, no queda pan y se vende otra vez")
	jt.reiniciar()
	_check(not jt.activo("pilas") and jt.emisoras().size() == 5, "empezar de nuevo olvida las compras")
	# la radio: una emisora por canción, el nombre es el número del dial, y solo el noticiero habla
	var hablan := 0
	for em in jt.datos.radio["emisoras"]:
		var khz := 530.0 + float(em["dial"]) * 1070.0
		_check(em.has("debil") or absf(khz - float(str(em["nombre"]).get_slice(" ", 0))) < 6.0, "la emisora %s está donde dice su número (la estática que tararea no tiene nombre)" % em["nombre"])
		_check(ResourceLoader.exists("res://audio/music/%s.ogg" % em["programa"]), "la emisora %s tiene su audio" % em["nombre"])
		if em.has("dice"):
			hablan += 1
	_check(hablan == 1, "solo una emisora (el noticiero) tiene locutor")
	# --- E4: los números rayados contestan una vez; la estática que tararea
	var r_conn: Dictionary = jt.marcar("523333")
	_check(r_conn["estado"] == "rareza" and r_conn.get("id", "") == "connor" and r_conn["contestan"], "el rayado «SARITA C.» contesta")
	jt.secretos_llamados["connor"] = true
	_check(jt.marcar("523333")["estado"] == "equivocado", "una sola vez por partida: después, «no existe»")
	var con_tarareo: bool = jt.emisoras().any(func(e): return e["id"] == "tarareo")
	jt.llamo_1979 = true
	_check(not con_tarareo and jt.emisoras().any(func(e): return e["id"] == "tarareo"), "la estática que tararea aparece después de llamar al 79 79 79")
	jt.misterio["3"] = true
	jt.misterio["ruben"] = true
	jt.reiniciar()
	_check(jt.secretos_llamados.is_empty() and jt.misterio.is_empty(), "empezar de nuevo olvida los secretos")
	# --- el misterio del tren (18-oct): saber de Rubén por teléfono hace llegar la carta cifrada la última noche
	jt.noche = 5
	_check(not jt.cartas_de_la_noche().any(func(c): return c["id"] == "n5_cifrado"), "sin saber de Rubén, la noche 5 no trae la carta cifrada")
	var r_rub: Dictionary = jt.preguntar("Rubén Salazar", "aro_6", "")
	_check("carguero" in str(r_rub.get("texto", "")) and jt.misterio.has("ruben"), "Teresa cuenta lo del Rubén y queda anotado")
	_check(not jt.cartas_de_la_noche().any(func(c): return c["id"] == "n5_cifrado"), "solo lo del Rubén no alcanza: falta la llamada de las 3:33")
	jt.misterio["3"] = true
	_check(not jt.cartas_de_la_noche().any(func(c): return c["id"] == "n5_cifrado"), "Rubén y la llamada tampoco alcanzan: falta alumbrar la página del Aromos 5 con la luz negra")
	jt.uv_libreta["aro_5"] = true
	_check(jt.cartas_de_la_noche().any(func(c): return c["id"] == "n5_cifrado"), "con las tres cosas, la noche 5 trae la carta cifrada")
	jt.paginas_vistas["aro_5"] = true
	_check("Rubén Salazar" in jt.nombres_de_libreta(), "tras abrir la página del Aromos 5, se puede preguntar por el Rubén por teléfono")
	_check(jt.evaluar("n5_cifrado", "rezago", "")["correcta"] and not jt.evaluar("n5_cifrado", "entregar", "av_128")["correcta"], "la carta cifrada solo se resuelve con REZAGO")
	_check("Teresa" in str(jt.preguntar("Rubén Salazar", "av_128", "").get("texto", "")), "la Nena manda a preguntarle a la Teresa por el Rubén")
	jt.reiniciar()

	# --- Guardado: la partida vuelve idéntica, con la carta en la mesa y los tipos intactos
	var jg: Node = JuegoScript.new()
	jg.datos = datos
	jg.reiniciar()
	for c in jg.cartas_de_la_noche():
		jg.timbrar(c["id"], c["solucion"]["sello"], c["solucion"]["lugar"])
	jg.cerrar_noche()
	jg.avanzar_noche()
	var en_mesa: String = jg.cartas_de_la_noche()[0]["id"]
	jg.poner_en_mesa(en_mesa)
	jg.abrir_carta(en_mesa)
	jg.marcar_frase(en_mesa, 0)
	jg.clavar_alfiler(en_mesa, "aro_7")
	var g: Node = GuardadoScript.new()
	g.ruta = "user://prueba_smoke.save"
	_check(g.guardar(jg, {"pago": 1}), "se puede escribir la partida")
	var jc: Node = JuegoScript.new()
	jc.datos = datos
	jc.reiniciar()
	var res: Dictionary = g.cargar(jc)
	_check(res["ok"] and res["resumen"] == {"pago": 1}, "la partida se carga con el resumen de la Madrugada")
	_check(var_to_str(jc.exportar()) == var_to_str(jg.exportar()), "lo cargado es idéntico a lo guardado")
	_check(jc.carta_activa() == en_mesa and jc.alfiler_de(en_mesa) == "aro_7", "la carta que estaba en la mesa sigue ahí, con su alfiler")
	_check(typeof(jc.estados[en_mesa]["marcadas"][0]) == TYPE_INT and typeof(jc.pesos) == TYPE_INT, "los números siguen siendo enteros")
	var inf: Dictionary = g.info()
	_check(inf.get("noche") == 2 and inf.get("terminado") == false and inf.get("final") == "" and inf.get("ranura") == 1 and int(inf.get("cuando", 0)) > 0, "el título sabe en qué noche va la partida, en qué ranura y cuándo (%s)" % str(inf))
	# H04 (auditoría): guardar encima no deja un momento sin partida, y si se cortó entre medio queda la anterior
	_check(g.guardar(jg, {"pago": 1}) and not FileAccess.file_exists(g.ruta + ".bak"), "guardar encima no deja el .bak tirado")
	DirAccess.rename_absolute(ProjectSettings.globalize_path(g.ruta), ProjectSettings.globalize_path(g.ruta + ".bak"))
	_check(g.existe() and g.cargar(jc)["ok"], "si se cortó entre los dos cambios de nombre, se carga la partida anterior (.bak)")
	_check(g.guardar(jg, {"pago": 1}) and not FileAccess.file_exists(g.ruta + ".bak"), "el siguiente guardado deja todo en su lugar")
	var cojo := FileAccess.open(g.ruta, FileAccess.WRITE)
	var sin_campo: Dictionary = jg.exportar()
	sin_campo.erase("historial")
	cojo.store_string(var_to_str({"version": GuardadoScript.VERSION, "juego": sin_campo, "resumen": {}}))
	cojo.close()
	_check(not g.cargar(jc)["ok"], "una partida a la que le falta un campo se ignora (no rompe al cargar)")
	jc.llamo_1979 = true
	jc.reiniciar()
	_check(not jc.llamo_1979, "H08: empezar de nuevo olvida la llamada secreta de 1979")
	var roto := FileAccess.open(g.ruta, FileAccess.WRITE)
	roto.store_string("esto no es una partida")
	roto.close()
	_check(g.leer().is_empty() and not g.cargar(jc)["ok"], "una partida rota se ignora sin romper nada")
	g.borrar()
	_check(not g.existe(), "borrar la partida la quita del disco")

	# --- El saco (bloque 4): siempre el mismo por noche, con las cartas mezcladas; paga en la boleta
	var jsc: Node = JuegoScript.new()
	jsc.datos = datos
	jsc.reiniciar()
	var sc1: Array = jsc.sobres_del_saco()
	_check(var_to_str(sc1) == var_to_str(jsc.sobres_del_saco()), "el saco de una noche sale siempre igual")
	_check(sc1.filter(func(x): return x["tipo"] == "comun").size() == 8 and sc1.filter(func(x): return x["tipo"] == "carta").size() == 3, "noche 1: 8 comunes + 3 cartas")
	var sectores_ok := true
	for x in sc1:
		if x["tipo"] == "comun" and x["sector"] != str(datos.barrio["_calles"][datos.lugar(x["lugar"])["calle"]]["sector"]):
			sectores_ok = false
		if x["tipo"] == "comun" and "Eliseo Fuentes" in str(x["direccion"]):
			sectores_ok = false   # la calle se renombra recién la noche 3
	_check(sectores_ok, "cada sobre común trae el sector de su calle (y la noche 1 nadie dice «Eliseo Fuentes»)")
	_check(jsc.saco_pendiente(), "al empezar la noche el saco está pendiente")
	jsc.terminar_saco(8, 6)
	_check(not jsc.saco_pendiente(), "repartido, ya no")
	for c in jsc.cartas_de_la_noche():
		jsc.resolver_con_solucion(c["id"])
	var rsc: Dictionary = jsc.cerrar_noche()
	_check(rsc["saco"] == {"sobres": 8, "aciertos": 6, "pago": 6 * int(jsc.tuning["pago_saco"])}, "la boleta paga lo del saco (%s)" % str(rsc["saco"]))
	jsc.noche = 3
	var con_alias := false
	for k in 3:
		for x in jsc.sobres_del_saco():
			if x["tipo"] == "comun" and "Eliseo Fuentes" in str(x["direccion"]):
				con_alias = x["sector"] == "B"
		jsc.noche += 1
	_check(con_alias, "desde la noche 3 algunos sobres dicen «Calle Eliseo Fuentes», y van al sector B")
	jsc.free()

	# --- Los recuerdos (bloque 4): lo que el barrio deja por las cartas que llegaron, la noche siguiente
	var jrc: Node = JuegoScript.new()
	jrc.datos = datos
	jrc.reiniciar()
	for c in jrc.cartas_de_la_noche():
		if c["id"] == "n1_caja1":   # Teresa no recibe su carta esta noche: vuelve mañana
			jrc.poner_en_mesa(c["id"])
			jrc.timbrar(c["id"], "entregar", "aro_7")
		else:
			jrc.resolver_con_solucion(c["id"])
	jrc.cerrar_noche()
	_check(jrc.recuerdos.is_empty(), "nada llega a la lata antes de la noche siguiente")
	jrc.avanzar_noche()
	_check(jrc.recuerdos.has("nota_washington") and not jrc.recuerdos.has("huevos"),
		"la noche 2 llega la nota de Washington; los huevos no, porque la carta de Teresa no llegó (%s)" % str(jrc.recuerdos.keys()))
	_check(int(jrc.recuerdos["nota_washington"]["noche"]) == 2 and jrc.recuerdos_sin_ver() == 1, "llega sin ver, con la noche en que llegó")
	jrc.marcar_recuerdos_vistos()
	_check(jrc.recuerdos_sin_ver() == 0, "al abrir la lata quedan vistos")
	for c in jrc.cartas_de_la_noche():
		jrc.resolver_con_solucion(c["id"])   # la devuelta de Teresa, ahora bien
	jrc.cerrar_noche()
	jrc.avanzar_noche()
	_check(jrc.recuerdos.has("huevos") and int(jrc.recuerdos["huevos"]["noche"]) == 3, "corregida la devuelta, los huevos llegan después")
	_check(jrc.recuerdos.has("laurel") and int(jrc.recuerdos["laurel"]["noche"]) == 3, "el laurel de Hortensia (su postal es de la noche 2) llega la noche 3")
	jrc.free()
	for rv in datos.ventanilla:
		_check(bool(rv.get("de_tito", false)) or str(rv.get("de_llamada", "")) != "" or datos.cartas.has(str(rv["carta"])), "el recuerdo %s nombra una carta que existe (o viene de Tito o de una llamada)" % rv["id"])
		_check(str(rv.get("detalle_de", "")) != "" or ResourceLoader.exists("res://art/recuerdos/%s.png" % rv["id"]), "el recuerdo %s tiene su dibujo (art/recuerdos/%s.png)" % [rv["id"], rv["id"]])

	# --- La lupa de joyero (bloque 4): ve los detalles finos (`== fino`), que van a la lata
	var jj: Node = JuegoScript.new()
	jj.datos = datos
	jj.reiniciar()
	jj.noche = 4
	jj.iniciar_noche(4)
	_check(not ("fino.hoja.margen" in jj.zonas_de_lupa("n4_caja4")), "sin la lupa de joyero, el detalle fino no existe")
	jj.compras["lupa_joyero"] = true
	_check("fino.hoja.margen" in jj.zonas_de_lupa("n4_caja4"), "con la lupa de joyero, sí")
	var rf: Dictionary = jj.inspeccionar("n4_caja4", "fino.hoja.margen")
	_check(rf.get("nuevo", false) and jj.recuerdos.has("tachado") and int(jj.recuerdos["tachado"]["noche"]) == 4 and rf["hecho"] == "",
		"lo que encuentra va a la lata en el momento, y no es una pista (%s)" % str(rf))
	_check(not jj.inspeccionar("n4_caja4", "fino.hoja.margen")["nuevo"], "mirarlo otra vez no lo duplica")
	jj.free()
	for id in datos.cartas:
		for zf in datos.cartas[id].get("fino", []):
			var rid := str(zf["hecho"]).trim_prefix("rec:")
			var hay: bool = str(zf["hecho"]).begins_with("rec:") and datos.ventanilla.any(func(x): return x["id"] == rid and bool(x.get("fino", false)) and x["carta"] == id)
			_check(hay, "%s: el detalle fino %s apunta a un recuerdo fino de esa carta (%s)" % [id, zf["zona"], zf["hecho"]])
	# --- E3: los logros (datos/logros.json): 21, ids únicos, cada uno con su sección y su dibujo
	var lj = JSON.parse_string(FileAccess.get_file_as_string("res://datos/logros.json"))
	var ids_l := {}
	var secs_l: Array = lj["secciones"].map(func(x): return x["id"])
	for l in lj["logros"]:
		_check(not ids_l.has(l["id"]) and l["seccion"] in secs_l and str(l.get("icono", "")) != "", "logro %s: id único, sección y dibujo" % l["id"])
		ids_l[l["id"]] = true
	_check(ids_l.size() == 24, "son 24 logros (%d)" % ids_l.size())
	var con_fino := 0   # (D5) detalles finos de sobra en las noches 3 a 5, no uno por noche
	for id in datos.cartas:
		if int(datos.cartas[id]["noche"]) >= 3 and not datos.cartas[id].get("fino", []).is_empty():
			con_fino += 1
	_check(con_fino >= 9, "hay detalles finos en %d cartas de las noches 3 a 5" % con_fino)

	# --- La carta devuelta (bloque 4): vuelve la noche siguiente con su nota; paga la mitad; máx. 2 por noche
	var jd: Node = JuegoScript.new()
	jd.datos = datos
	jd.reiniciar()
	var malas := {"n1_comico1": "aro_6", "n1_romantico1": "aro_6", "n1_caja1": "aro_7"}
	for c in jd.cartas_de_la_noche():
		if malas.has(c["id"]):
			jd.poner_en_mesa(c["id"])
			jd.abrir_carta(c["id"])
			jd.timbrar(c["id"], c["solucion"]["sello"], malas[c["id"]])
		else:
			jd.resolver_con_solucion(c["id"])
	var rd: Dictionary = jd.cerrar_noche()
	var ld: Dictionary = rd["lineas"].filter(func(x): return x["carta"] == "n1_comico1")[0]
	_check(ld["vuelve"] and ld["pago"] == 0, "dejada en casa equivocada: «vuelve mañana», sin descuento (pago %d)" % ld["pago"])
	_check(jd.como_quedo("n1_comico1") == "devuelta" and not jd.llego("n1_comico1"), "mientras vuelve, no le llegó a nadie")
	_check(jd.devueltas == ["n1_comico1", "n1_romantico1", "n1_caja1"], "las tres esperan volver (%s)" % str(jd.devueltas))
	jd.avanzar_noche()
	var ids_d: Array = jd.cartas_de_la_noche().map(func(c): return c["id"])
	_check(ids_d.size() == 8 and ids_d[6] == "n1_comico1" and ids_d[7] == "n1_romantico1", "vuelven 2 al final de la noche 2 (%s)" % str(ids_d))
	_check(jd.devueltas == ["n1_caja1"], "la tercera espera a la noche 3")
	jd.poner_en_mesa("n1_comico1")
	_check(jd.estados["n1_comico1"]["estado"] == "abierta", "la devuelta llega abierta (ya la abrieron)")
	jd.leer_sobre("n1_comico1")
	var nd: Dictionary = jd.notas_de_carta("n1_comico1")
	_check(nd.has("f_devuelta_n1_comico1") and "Teresa" in str(nd["f_devuelta_n1_comico1"]) and "Aromos 6" in str(nd["f_devuelta_n1_comico1"]),
		"la nota de la devuelta queda anotada: de dónde volvió y qué decía (%s)" % str(nd.get("f_devuelta_n1_comico1", "")))
	for c in jd.cartas_de_la_noche():
		if c["id"] == "n1_romantico1":   # otra vez mal: ahora sí queda en rezago
			jd.poner_en_mesa(c["id"])
			jd.timbrar(c["id"], "entregar", "aro_8")
		else:
			jd.resolver_con_solucion(c["id"])
	var rd2: Dictionary = jd.cerrar_noche()
	var l_bien: Dictionary = rd2["lineas"].filter(func(x): return x["carta"] == "n1_comico1")[0]
	var l_mal: Dictionary = rd2["lineas"].filter(func(x): return x["carta"] == "n1_romantico1")[0]
	_check(l_bien["devuelta"] and l_bien["correcta"] and l_bien["pago"] == int(jd.tuning["pago_carta"]) / 2, "la devuelta resuelta paga la mitad (%d)" % l_bien["pago"])
	_check(jd.como_quedo("n1_comico1") == "entregada", "…y queda como entregada")
	_check(not l_mal["vuelve"] and l_mal["pago"] == -int(jd.tuning["descuento_error"]) and jd.como_quedo("n1_romantico1") == "fallada",
		"segundo error: no vuelve más, descuenta y queda fallada")
	var nota_mal: Array = rd2["notas_manana"].filter(func(x): return x["carta"] == "n1_romantico1")
	_check(not nota_mal.is_empty() and nota_mal[0]["texto"] == str(datos.cartas["n1_romantico1"]["resultados"]["fallo2"]), "…con la nota de rezago (fallo2)")
	jd.avanzar_noche()
	_check("n1_caja1" in jd.cartas_de_la_noche().map(func(c): return c["id"]), "la que esperaba vuelve en la noche 3")
	jd.free()
	# En la última noche no hay mañana: el error es definitivo
	var jd5: Node = JuegoScript.new()
	jd5.datos = datos
	jd5.reiniciar()
	for n in 4:
		for c in jd5.cartas_de_la_noche():
			jd5.resolver_con_solucion(c["id"])
		jd5.cerrar_noche()
		jd5.avanzar_noche()
	for c in jd5.cartas_de_la_noche():
		if c["id"] == "n5_romantico4":
			jd5.poner_en_mesa(c["id"])
			jd5.timbrar(c["id"], "entregar", "av_120")
		else:
			jd5.resolver_con_solucion(c["id"])
	var rd5: Dictionary = jd5.cerrar_noche()
	var ld5: Dictionary = rd5["lineas"].filter(func(x): return x["carta"] == "n5_romantico4")[0]
	_check(not ld5["vuelve"] and jd5.devueltas.is_empty() and jd5.como_quedo("n5_romantico4") == "fallada", "en la noche 5 el error es definitivo")
	_check(jd5.final == "calido", "el final sigue mirando la carta de Eliseo (%s)" % jd5.final)
	jd5.free()

	# --- Notas de error por casa (bloque 4): la de quien vive ahí, o la genérica sin firma
	# (la genérica puede ser de «quien la recibió», de «una vecina» o de Tito, que la recoge en la oficina)
	var jnf: Node = JuegoScript.new()
	jnf.datos = datos
	_check("Teresa" in jnf.nota_de_fallo("n1_comico1", "aro_6"), "la carta dejada en casa de Teresa vuelve con la nota de Teresa")
	_check(jnf.nota_de_fallo("n1_comico1", "pla_26") == str(datos.cartas["n1_comico1"]["resultados"]["fallo1"]), "en una casa sin nota escrita vuelve con la genérica")
	_check("Rosa" in jnf.nota_de_fallo("n4_suelta4", "pla_kiosco"), "el kiosco y La Plaza 3 son la misma casa también para las notas")
	for id in datos.cartas:
		var f1 := str(datos.cartas[id]["resultados"].get("fallo1", ""))
		_check(not f1.begins_with("Nota de") or f1.begins_with("Nota de quien") or f1.begins_with("Nota de una") or f1.begins_with("Nota de Tito"), "%s: la nota genérica no va firmada por alguien fijo («%s…»)" % [id, f1.left(30)])
	jnf.free()

	# --- H02 (auditoría): archivar vale como respuesta, pero la carta no le llegó a nadie
	var ja: Node = JuegoScript.new()
	ja.datos = datos
	ja.reiniciar()
	for n in 4:
		for c in ja.cartas_de_la_noche():
			match c["id"]:
				"n3_caja3":   # archivada: Tito no puede decir que Pato fue al cementerio
					ja.poner_en_mesa(c["id"])
					ja.abrir_carta(c["id"])
					ja.timbrar(c["id"], "rezago", "")
				"n4_caja4":   # casi: la casa de Rosa, pero timbrada DEVUELTA
					ja.poner_en_mesa(c["id"])
					ja.abrir_carta(c["id"])
					ja.timbrar(c["id"], "devolver", "pla_3")
				_:
					ja.resolver_con_solucion(c["id"])
		ja.cerrar_noche()
		ja.avanzar_noche()
	_check(ja.historial["n3_caja3"]["correcta"] and ja.como_quedo("n3_caja3") == "archivada" and not ja.llego("n3_caja3"),
		"archivar un dilema es válido, pero queda como «archivada» y no como «le llegó»")
	_check(ja.llego("n2_caja2") and ja.como_quedo("n2_caja2") == "entregada", "una entregada sí le llegó")
	_check(ja.como_quedo("n4_caja4") == "casi" and ja.llego("n4_caja4"), "casa bien y timbre mal: igual la abrieron (casi)")
	var ids_ja: Array = ja.cartas_de_la_noche().map(func(c): return c["id"])
	_check("n5_suelta6" in ids_ja and not ("n5_suelta6b" in ids_ja), "P-E: Rosa leyó la carta (casi) y contesta en la noche 5 (%s)" % str(ids_ja))
	# H03: los textos dicen solo lo que pasó. Aquí Elena (n2_caja2) recibió su carta de 1979.
	var hechos_w: Array = []
	for fw in ja.frases_de("n5_comico3"):
		hechos_w.append_array(fw["hechos"])
	_check("f_carta_79" in hechos_w and not ("f_nunca_cartas" in hechos_w), "Washington cuenta que Elena recibió la carta del 79 (sí le llegó)")
	ja.historial["n2_caja2"] = {"sello": "rezago", "correcta": true, "como": "archivada"}
	hechos_w = []
	for fw in ja.frases_de("n5_comico3"):
		hechos_w.append_array(fw["hechos"])
	_check("f_nunca_cartas" in hechos_w and not ("f_carta_79" in hechos_w), "…y si se archivó, Washington no puede contar que la recibió")
	var calido: String = ja.texto_final("calido")
	_check("la de Arturo, la que esperó" in calido and "las pocas que tú no entregaste" in calido and not ("vacía" in calido),
		"el final cálido nombra la carta de Rosa (le llegó) y las cartas que guardaste (archivaste la del Pato)")
	var jf: Node = JuegoScript.new()   # el caso de la auditoría: todo mal salvo la última carta
	jf.datos = datos
	jf.historial = {"n5_caja5": {"sello": "entregar", "correcta": true, "como": "entregada"}}
	var cal_f: String = jf.texto_final("calido")
	_check(not ("la de Arturo, la que esperó" in cal_f) and "nunca se atrevió" in cal_f and not ("en la mano" in cal_f) and not ("banco frente" in cal_f) and "vacía" in cal_f,
		"un final cálido sin la carta de Rosa ni el pan no dice que llegaron")
	var agr_f: String = jf.texto_final("agridulce")
	_check("algo del norte" in agr_f and not ("decidiste guardar" in agr_f), "el agridulce sin cartas guardadas no dice que guardaste algo")
	jf.historial = {"n5_caja5": {"sello": "entregar", "correcta": false, "como": "fallada"}}
	var agr_p: String = jf.texto_final("agridulce")
	_check("se perdió en el camino" in agr_p and not ("timbre equivocado" in agr_p), "si la carta de Eliseo no llegó, se perdió en el camino")
	jf.historial = {"n5_caja5": {"sello": "devolver", "correcta": false, "como": "casi"}}
	var agr_c: String = jf.texto_final("agridulce")
	_check("timbre equivocado" in agr_c and not ("se perdió en el camino" in agr_c), "si llegó a Rosa con el timbre equivocado, la tiene ella (no se perdió)")
	# ---- El tercer final: malo si la última no llegó y llegó a lo más 1 de cada 5
	var jm: Node = JuegoScript.new()
	jm.datos = datos
	jm.noche = 5
	jm.historial = {}
	for c in datos.cartas.values():
		jm.historial[c["id"]] = {"sello": "rezago", "correcta": false, "como": "fallada"}
	_check(jm.calcular_final() == "malo", "todo mal (o todo guardado): el final malo")
	var n_ok := 0
	for id in jm.historial.keys():
		if id != "n5_caja5" and float(n_ok + 1) / jm.historial.size() <= 0.5:
			jm.historial[id] = {"sello": "entregar", "correcta": true, "como": "entregada"}
			n_ok += 1
	_check(jm.calcular_final() == "agridulce", "si llegó la mitad (aunque no la última), agridulce y no malo")
	jm.historial["n5_caja5"] = {"sello": "entregar", "correcta": true, "como": "entregada"}
	jm.entrego = 5
	jm.retuvo = 1
	_check(jm.calcular_final() == "calido", "la última entregada y más entregadas que guardadas: cálido")
	jm.free()
	_check(datos.finales.has("malo") and str(datos.manana.get("planilla", {}).get("nota_tito_malo", "")) != "", "el final malo tiene su epílogo y su nota de Tito")
	for k in datos.finales:
		for parte in datos.finales[k]["partes"]:
			for una in str(parte.get("si", "")).split(" ", false):
				var c_ref := una.get_slice(":", 1) if ":" in una else ""
				if una.trim_prefix("!").begins_with("compro:"):   # (D-9) un regalo de la tienda de la Nena
					_check(not _producto_de(datos, c_ref).is_empty(), "el final %s nombra un regalo que existe en la tienda (%s)" % [k, una])
					continue
				_check(c_ref == "" or datos.cartas.has(c_ref), "el final %s nombra una carta que existe (%s)" % [k, una])
	# (D-9, «la plata sobra») los regalos: cada uno a la venta solo en sus noches, comprables una vez, y cuentan para el final
	var jreg: Node = JuegoScript.new()
	jreg.datos = datos
	jreg.iniciar_noche(1)
	_check(not jreg.productos_en_venta(2).filter(func(p): return p["id"] == "bufanda").is_empty() and jreg.productos_en_venta(4).filter(func(p): return p["id"] == "bufanda").is_empty(), "la bufanda se vende solo las madrugadas 2 y 3")
	_check(jreg.productos_en_venta(5).any(func(p): return p["id"] == "geranios") and not jreg.productos_en_venta(2).any(func(p): return p["id"] == "geranios"), "los geranios, solo antes de las noches 4 y 5")
	jreg.pesos = 20000
	_check(not jreg.cumple("compro:bufanda"), "sin comprarla, no cuenta")
	_check(jreg.comprar("bufanda") and jreg.pesos == 20000 - 3500 and jreg.cumple("compro:bufanda") and jreg.cumple("!compro:geranios"), "comprar la bufanda: se paga y cuenta para el final")
	_check(not jreg.comprar("bufanda"), "un regalo se compra una sola vez")
	jreg.free()
	jf.free()
	ja.historial["n1_caja1"] = {"sello": "rezago", "correcta": true}   # una partida guardada antes del
	_check(ja.como_quedo("n1_caja1") == "archivada" and not ja.llego("n1_caja1"), "las partidas viejas (sin «como») se leen igual")
	ja.free()

	# --- REZAGO no puede ser la jugada segura para no leer (HOJA_DE_RUTA.md §2.3)
	var ganado := {}
	var archivadas := 0
	for modo in ["rezago", "perfecto"]:
		var jr: Node = JuegoScript.new()
		jr.datos = datos
		jr.reiniciar()
		var por_cartas := 0
		for noche_n in range(1, 6):
			for c in jr.cartas_de_la_noche():
				if modo == "rezago":
					jr.timbrar(c["id"], "rezago", "")
				else:
					jr.timbrar(c["id"], c["solucion"]["sello"], c["solucion"]["lugar"])
			var cierre: Dictionary = jr.cerrar_noche()
			por_cartas += int(cierre["pago"]) - int(cierre["sueldo_base"])
			if modo == "rezago":
				archivadas += cierre["lineas"].filter(func(x): return x["archivada"]).size()
			if noche_n < 5:
				jr.avanzar_noche()
		ganado[modo] = por_cartas
		jr.free()
	_check(ganado["rezago"] < 0.25 * ganado["perfecto"], "sellar todo REZAGO gana < 25 %% de lo que pagan las cartas bien resueltas (%d contra %d)" % [ganado["rezago"], ganado["perfecto"]])
	_check(archivadas > 0, "los aciertos por REZAGO salen como ARCHIVADA, no como CORRECTA")
	var con_rezago: Array = datos.cartas.keys().filter(func(id): return datos.cartas[id]["tambien"].any(func(o): return o["sello"] == "rezago"))
	con_rezago.sort()
	_check(con_rezago.size() == 7, "REZAGO vale solo en las 5 cajas, la despedida de Raúl y la carta de Rosa (D3): %s" % str(con_rezago))

	# --- Casa correcta, sello equivocado: SELLO EQUIVOCADO, sin descuento y con la explicación
	var js: Node = JuegoScript.new()
	js.datos = datos
	js.iniciar_noche(1)
	for c in js.cartas_de_la_noche():
		if c["id"] == "n1_comico1":
			js.timbrar(c["id"], "entregar", "aro_7")
		else:
			js.timbrar(c["id"], c["solucion"]["sello"], c["solucion"]["lugar"])
	var cs: Dictionary = js.cerrar_noche()
	var l1: Dictionary = cs["lineas"][0]
	_check(not l1["correcta"] and l1["casi"] and l1["pago"] == js.tuning["pago_carta"], "ENTREGAR en la casa de Washington: casa correcta, timbre equivocado: el pago base, sin propina ni extra")
	_check(cs["notas_manana"].any(func(n): return "Llegó a la casa que era" in n["texto"] and "DEVOLVER" in n["texto"]), "…y la nota cuenta lo que pasó en esa puerta")
	js.free()

	# --- REZAGO donde no vale: error, pero con su propia nota y suma a "retuvo"
	var jn: Node = JuegoScript.new()
	jn.datos = datos
	jn.iniciar_noche(2)
	for c in jn.cartas_de_la_noche():
		if c["id"] == "n2_tragico1":
			jn.timbrar(c["id"], "rezago", "")
		else:
			jn.timbrar(c["id"], c["solucion"]["sello"], c["solucion"]["lugar"])
	var cn: Dictionary = jn.cerrar_noche()
	var linea_t: Dictionary = cn["lineas"].filter(func(x): return x["carta"] == "n2_tragico1")[0]
	_check(not linea_t["correcta"] and linea_t["retenida"] and linea_t["pago"] < 0, "archivar la carta de Rosa (noche 2) es NO ENTREGADA y descuenta")
	_check(cn["notas_manana"].any(func(n): return "Tú sabes que está en el cajón" in n["texto"]), "…y se lee su nota propia, no la de una casa equivocada")
	_check(jn.retuvo == 1, "…y suma a 'retuvo' (fue %d)" % jn.retuvo)
	jn.free()

	# --- La escalera de pistas de Tito: cómo mirar · dónde mirar · casi la respuesta (sin propina)
	var jp: Node = JuegoScript.new()
	jp.datos = datos
	jp.reiniciar()
	for c in datos.cartas.values():
		_check(jp.peldanos_de_tito(c["id"]).size() == 3, "%s: Tito tiene sus tres peldaños de pista" % c["id"])
	var p1: Dictionary = jp.pista_de_tito("n1_romantico1")
	_check(p1["peldano"] == 1 and p1["hay_mas"] and not p1["el_siguiente_cuesta"], "la primera vez Tito da el primer peldaño")
	_check(jp.pista_de_tito("n1_romantico1")["peldano"] == 1, "volver a llamarlo repite el peldaño en que va")
	var p2: Dictionary = jp.pista_de_tito("n1_romantico1", true)
	_check(p2["peldano"] == 2 and p2["el_siguiente_cuesta"], "pedir más da el segundo, y avisa que el tercero cuesta")
	_check(not jp.ayudada("n1_romantico1"), "…hasta ahí, sin costo")
	var p3: Dictionary = jp.pista_de_tito("n1_romantico1", true)
	_check(p3["peldano"] == 3 and not p3["hay_mas"] and jp.ayudada("n1_romantico1"), "el tercero casi dice la respuesta")
	for c in jp.cartas_de_la_noche():
		jp.resolver_con_solucion(c["id"])
	var rp: Dictionary = jp.cerrar_noche()
	var lp: Dictionary = rp["lineas"].filter(func(x): return x["carta"] == "n1_romantico1")[0]
	_check(lp["correcta"] and lp["pago"] == int(jp.tuning["pago_carta"]) and lp["ayudada"], "con el tercer peldaño la carta cobra sin propina ni bono (%d)" % lp["pago"])
	_check(datos.recuerdos(2).size() >= 1 and not datos.recados_larga(1).is_empty() and datos.con_carnet(1), "Tito recuerda la noche anterior; la noche 1 trae su carnet y la explicación larga, a pedido")
	for nr in range(1, 6):   # (PROPUESTA_TITO.md T-C) recados cortos: una idea por papelito
		for rcd in datos.recados(nr):
			_check(str(rcd).split(" ").size() <= 30, "noche %d: recado corto (%s…)" % [nr, str(rcd).left(30)])
	jp.free()

	for n in [datos, j, j2, j3, j4, jt, jg, jc, g]:
		n.free()
	if fallos.is_empty():
		print("SMOKE: OK")
		quit(0)
	else:
		for f in fallos:
			print("  FALLO: ", f)
		print("SMOKE: FALLO (%d)" % fallos.size())
		quit(1)


func _check(cond: bool, mensaje: String) -> void:
	if not cond:
		fallos.append(mensaje)


func _producto_de(datos: Node, id: String) -> Dictionary:
	for p in datos.almacen.get("productos", []):
		if p["id"] == id:
			return p
	return {}
