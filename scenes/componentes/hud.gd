extends Control
## HUD: la barra de arriba, dibujada. Madera oscura con un filo de latón; a la izquierda el fechador
## de goma y la tarjeta del turno; a la derecha la billetera con la plata (verde billete, como en el
## almacén). `lacres`/`actual` quedan por compatibilidad (los sobrecitos de progreso se sacaron el).
## Los textos (fecha, "carta 1/4", pesos) son Labels del escritorio puestos encima.

const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const Estilo := preload("res://scenes/componentes/estilo.gd")

var dia := 4:
	set(v):
		dia = v
		queue_redraw()
var anio := 1996:
	set(v):
		anio = v
		queue_redraw()
var mes_corto := "JUL":   # i18n
	set(v):
		mes_corto = v
		queue_redraw()
## Un color por carta de la noche: sin timbrar = transparente. Se pone con `poner_cartas`.
var lacres: Array = []:
	set(v):
		lacres = v
		queue_redraw()
var actual := -1:
	set(v):
		actual = v
		queue_redraw()
## Dónde va el papelito de la plata (del largo justo del número, junto a Menú).
var plata := Rect2(520, 3.5, 70, 15):
	set(v):
		plata = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(640, 22)


func _draw() -> void:
	Dibujo.degradado_v(self, Rect2(0, 0, 640, 22), Color("4a3220"), Color("2a1b10"))
	for i in 5:   # vetas
		draw_line(Vector2(0, 4.0 + i * 4.0), Vector2(640, 4.5 + i * 4.0), Color(0, 0, 0, 0.10), 1.0)
	draw_line(Vector2(0, 0.5), Vector2(640, 0.5), Color(1, 0.85, 0.6, 0.18), 1.0)
	draw_rect(Rect2(0, 21, 640, 2), Dibujo.LATON_OSCURO)
	draw_rect(Rect2(0, 21, 640, 1), Dibujo.LATON)
	draw_rect(Rect2(0, 20, 640, 1), Color(0, 0, 0, 0.35))

	# el fechador de goma de la oficina: tres ruedas (día, mes, año) en un marco de latón
	var f := Estilo.fuente(Estilo.F_MAQUINA)
	var marco := Rect2(5, 2.5, 74, 16)
	Dibujo.caja(self, Rect2(marco.position + Vector2(1.5, 1.5), marco.size), Color(0, 0, 0, 0.45), 2.0)
	Dibujo.laton(self, marco, 2.0)
	var x := marco.position.x + 3.0
	for banda in [["%02d" % dia, 18.0], [mes_corto, 26.0], ["%02d" % (anio % 100), 18.0]]:
		var r := Rect2(x, marco.position.y + 2.0, banda[1], marco.size.y - 4.0)
		# la rueda de goma: oscura arriba y abajo, más clara al medio (es un cilindro)
		var alto := r.size.y
		draw_rect(r, Color("141210"))
		Dibujo.degradado_v(self, Rect2(r.position, Vector2(r.size.x, alto * 0.5)), Color("0a0908"), Color("34302a"))
		Dibujo.degradado_v(self, Rect2(r.position + Vector2(0, alto * 0.5), Vector2(r.size.x, alto * 0.5)), Color("34302a"), Color("0a0908"))
		for k in [0.12, 0.88]:   # las ranuras entre caracteres, arriba y abajo
			draw_line(Vector2(r.position.x, r.position.y + alto * k), Vector2(r.end.x, r.position.y + alto * k), Color(1, 1, 1, 0.06), 1.0)
		if f:
			draw_string(f, Vector2(r.position.x, r.position.y + alto * 0.5 + 3.4), banda[0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 9, Color(0.93, 0.88, 0.76, 0.95))
		x += r.size.x + 2.0

	# la tarjeta del turno (como las de reloj control): "jueves · turno de noche" escrito a máquina encima
	# (antes el texto iba suelto sobre la madera). Los sobrecitos de progreso que iban al medio se
	# sacaron: las bandejas de entrada y salida ya dicen cuántas cartas van y cuántas faltan.
	Dibujo.papel(self, Rect2(84, 3.5, 150, 15), Color("ede4c8"), 4, "lisa", 0.1)
	draw_line(Vector2(89.5, 5), Vector2(89.5, 17), Color(0.75, 0.2, 0.15, 0.55), 1.0)            # el margen rojo
	for i in 3:
		draw_line(Vector2(92, 7.5 + i * 4.0), Vector2(231, 7.5 + i * 4.0), Color(0.4, 0.5, 0.7, 0.10), 0.6)   # los renglones

	# la plata (como en el almacén): la billetera y, metido debajo, un papelito con la cuenta en verde billete
	var p := plata   # del largo del número (lo mide el escritorio), pegado al botón Menú
	Dibujo.papel(self, p, Color("eee6d0"), 6, "lisa", 0.1)
	var bil := Estilo.objeto("billetera")
	if bil:
		var t := bil.get_size() * 0.5 * 0.62
		draw_texture_rect(bil, Rect2(Vector2(p.position.x - t.x * 0.7, 11.0 - t.y * 0.5), t), false)


## "$ 6.400": pesos chilenos (el juego pasa en Chile, en todos los idiomas), con el separador de miles del idioma
## (punto en español, coma en inglés, espacio en ruso…) y el formato que cada idioma traduzca.
const MILES := {"en": ",", "zh_CN": ",", "ja": ",", "ko": ",", "ru": " "}

static func formato_pesos(n: int) -> String:
	var sep: String = MILES.get(TranslationServer.get_locale(), ".")
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = sep + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	# TL: Chilean pesos (the game is set in Chile). {n} = the amount, already with its thousands separator. Keep the $ sign
	return ("−" if n < 0 else "") + TranslationServer.translate("$ {n}").format({"n": s + out})
