extends Control
## SELLO_ANIM: lo que se ve cuando una carta se timbra y se despacha. Tiene dos usos:
##  · "vuelo": el jugador ya hizo todo con sus manos en la mesa (ver `mesa_lectura.gd`): el sobre nuevo,
##    cerrado y con la marca del sello, solo viaja a la bandeja de salida.
##  · "completo" (atajo, pruebas, F2): todo el gesto de golpe: la carta se dobla, llega el sobre nuevo
##    de espaldas, la carta entra por la boca, baja la solapa, el sobre se da vuelta, cae el sello (la
##    marca aparece con el golpe) y vuela a la bandeja.
##
## Es solo apariencia: cuando esto empieza, `Juego` ya tiene el sello puesto y la mesa ya está vacía.
## Si el jugador toma otro sobre antes de que acabe, `terminar()` lo corta de golpe.
## Ocupa toda la pantalla (coordenadas globales) y mueve dentro el sobre y la hoja.

const Dibujo := preload("res://scenes/componentes/dibujo.gd")
const SobreVisual := preload("res://scenes/componentes/sobre_visual.gd")
const Estilo := preload("res://scenes/componentes/estilo.gd")

signal terminado

var _sobre: Control             # SobreVisual (el sobre nuevo)
var _hoja: Control              # la carta que se pliega y entra al sobre (solo en "completo")
var _tween: Tween
var _sello := ""
var _abierta := false
var _escenario := Rect2()
var _destino := Vector2.ZERO
var _modo := "completo"
var _fin_escala := 0.2
var _marca := {}


## La carta vista como hoja plegada: papel, renglones y una sombra.
class Hoja extends Control:
	var papel := Color("ece3c6")

	func _draw() -> void:
		draw_rect(Rect2(Vector2(1.5, 2.0), size), Color(0, 0, 0, 0.22))
		Dibujo.degradado_v(self, Rect2(Vector2.ZERO, size), papel.lightened(0.05), papel.darkened(0.05))
		draw_rect(Rect2(Vector2.ZERO, size), papel.darkened(0.3), false, 1.0)
		var n := int(size.y / 9.0)
		for i in n:
			var y := 7.0 + i * 8.0
			draw_line(Vector2(size.x * 0.08, y), Vector2(size.x * (0.92 - 0.2 * float(i % 3 == 2)), y), Color(0.2, 0.2, 0.25, 0.25), 1.0)


func _init(carta: Dictionary, sello: String, desde: Rect2, abierta: bool, rect_carta: Rect2,
		escenario: Rect2, destino: Vector2, modo: String = "completo", fin_escala: float = 0.2,
		textos: Dictionary = {}, marcas: Array = []) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
	size = Vector2(640, 360)
	_sello = sello
	_abierta = abierta
	_escenario = escenario
	_destino = destino
	_modo = modo
	_fin_escala = fin_escala

	_sobre = SobreVisual.new()
	_sobre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sobre.size = escenario.size
	_sobre.pivot_offset = escenario.size / 2.0
	_sobre.aplicar(carta)
	_sobre.nuevo = true
	_sobre.papel = Color("ebe4d0")
	_sobre.fuente = Estilo.F_MAQUINA      # a máquina, como en la mesa
	_sobre.tinta = Color("2b2b33")
	_sobre.principal = str(textos.get("principal", ""))
	_sobre.secundario = str(textos.get("secundario", ""))
	add_child(_sobre)
	var marca_pos := Vector2(0.86, 0.5)
	for m in marcas:
		if m["sello"] == sello:
			marca_pos = m["pos"]
	_marca = {"sello": sello, "pos": marca_pos, "rot": -0.07 + 0.05 * float(absi(str(carta.get("id", "")).hash()) % 4)}
	if modo == "vuelo":
		_sobre.position = desde.position
		_sobre.dorso = false
		_sobre.flip = 1.0
		_sobre.marcas_tinta = marcas if not marcas.is_empty() else [_marca]
	else:
		_sobre.position = escenario.position + Vector2(260, -40)
		_sobre.rotation = 0.28
		_sobre.dorso = true
		_sobre.flip = 1.0
		_sobre.flap = 1.0
		_sobre.con_carta = false
		if abierta and rect_carta.size.x > 0.0:
			_hoja = Hoja.new()
			_hoja.papel = _sobre.papel_carta
			_hoja.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_hoja.position = rect_carta.position
			_hoja.size = rect_carta.size
			add_child(_hoja)


func _ready() -> void:
	_tween = create_tween()
	if _modo == "completo":
		var boca := Rect2(_escenario.position + Vector2(_escenario.size.x * 0.1, -_escenario.size.y * 0.42), Vector2(_escenario.size.x * 0.8, _escenario.size.y * 0.42))
		# 1. llega el sobre nuevo y la hoja se dobla sobre su boca
		_tween.tween_property(_sobre, "position", _escenario.position, 0.36).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		_tween.parallel().tween_property(_sobre, "rotation", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if _hoja:
			_tween.parallel().tween_property(_hoja, "position", boca.position, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			_tween.parallel().tween_property(_hoja, "size", boca.size, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			# 2. la carta baja por la boca (la dibuja el sobre, entre su interior y el bolsillo)
			_tween.tween_callback(func():
				_hoja.visible = false
				_sobre.con_carta = true
				_sobre.asoma = 1.0
				Audio.play("papel"))
			_tween.tween_property(_sobre, "asoma", 0.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		# 3. baja la solapa, el sobre se da vuelta
		_tween.tween_property(_sobre, "flap", 0.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_callback(func():
			_sobre.con_carta = false
			_sobre.dorso = false
			_sobre.flip = 0.0
			Audio.play("papel_tap", -4.0))
		_tween.tween_property(_sobre, "flip", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		# 4. el golpe del sello: la marca aparece con el ruido
		_tween.tween_interval(0.1)
		_tween.tween_callback(func():
			_sobre.marcas_tinta = [_marca]
			Audio.play("sello"))
		_tween.tween_property(_sobre, "scale", Vector2(0.985, 0.985), 0.04)
		_tween.tween_property(_sobre, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_interval(0.25)
	else:
		_tween.tween_interval(0.12)
	# 5. vuela a la bandeja de salida y se queda ahí (la bandeja dibuja el sobre cuando termina):
	# se levanta un poco, gira en el aire y aterriza derecho y del mismo tamaño que el de la bandeja
	_tween.tween_callback(func(): Audio.play("papel", -3.0))
	var llegada := _destino - _sobre.size * 0.5
	_tween.tween_property(_sobre, "position", llegada, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_property(_sobre, "scale", Vector2(_fin_escala, _fin_escala), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_property(_sobre, "rotation", -0.12, 0.25).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(_sobre, "rotation", 0.0, 0.3).set_delay(0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(terminar)


func terminar() -> void:
	if _tween:
		_tween.kill()
	terminado.emit()
	queue_free()
