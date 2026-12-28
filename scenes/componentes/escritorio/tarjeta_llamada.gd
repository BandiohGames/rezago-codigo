extends Control
## Los papelitos de la planilla (D2, playtest 14-oct): cada llamada que confirmó «sí, aquí vive» para la carta en la
## mesa deja un papelito a lápiz con su ojal (solo el de la última: dos no caben), a la derecha de la ficha del destino (después de la ✕). El hilo del
## fundamento se ata ahí, como a la página de la libreta. Hijo de la etiqueta del destino: se corre con ella.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Dibujo := preload("res://scenes/componentes/dibujo.gd")

const ANCHO_MIN := 60.0
const ALTO := 17.0
const SEPARACION := 4.0
const LAPIZ := Color("2a2e48")

## [{ lugar, consulta }] de la carta en la mesa: la última llamada que confirmó (0 o 1).
var llamadas: Array = []:
	set(v):
		if v.size() > llamadas.size():
			_entra = 0.0   # el nuevo cae a su lugar
			create_tween().tween_property(self, "_entra", 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		llamadas = v
		queue_redraw()
var _entra := 1.0:
	set(v):
		_entra = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Dónde empieza el primero (local de la etiqueta): lo pone el escritorio, después de los ojales y la ✕.
var x0 := 150.0


## Pone la de esta carta: la última que confirmó.
func poner(todas: Array) -> void:
	var v: Array = todas.slice(maxi(todas.size() - 1, 0))
	if v != llamadas:
		llamadas = v


## Cuánto ocupan todos (para que el timbre COINCIDE de la ficha se corra después de ellos).
func ancho_total() -> float:
	return 0.0 if llamadas.is_empty() else _rect(0).size.x + SEPARACION


## El rectángulo del papelito k (local de la etiqueta), a la altura de la ficha.
func _rect(k: int) -> Rect2:
	var lap := Estilo.fuente(Estilo.F_ELISEO)
	var w := lap.get_string_size(_texto(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 17.0 if lap else 90.0
	return Rect2(x0, -2.0, maxf(w, ANCHO_MIN), ALTO)


func _texto(k: int) -> String:
	if llamadas[k].has("nota"):   # lo que dijeron, en corto
		return "%s: %s" % [_corta(str(llamadas[k]["desde"])), str(llamadas[k]["nota"])]
	if llamadas[k].has("desde"):   # (E6) «No, pero…»: otra casa dijo dónde vive
		return tr("%s: vive en %s") % [_corta(str(llamadas[k]["desde"])), _corta(str(llamadas[k]["lugar"]))]
	return tr("Fono %s: sí, vive") % _corta(str(llamadas[k]["lugar"]))


func _giro(k: int) -> float:
	return -0.035 if k % 2 == 0 else 0.03


## El ojal de la tarjeta k, local.
func _ojal(k: int) -> Vector2:
	var r := _rect(k)
	return r.position + Vector2(6.0, r.size.y / 2.0)


## La confirmación bajo el punto global `g` ("tel:<lugar>:<consulta>"), o "".
func confirmacion_en(g: Vector2) -> String:
	if not is_visible_in_tree():
		return ""
	var p := get_global_transform().affine_inverse() * g
	for k in range(llamadas.size() - 1, -1, -1):
		if _rect(k).grow(2.0).has_point(p):
			return "tel:%s:%s" % [llamadas[k]["lugar"], llamadas[k]["consulta"]]
	return ""


## El ojal (global) del papelito de esa confirmación: de ahí sale el hilo cuando se toma desde el papelito.
func punto_de(tel: String) -> Vector2:
	for k in llamadas.size():
		if "tel:%s:%s" % [llamadas[k]["lugar"], llamadas[k]["consulta"]] == tel:
			return get_global_transform() * _ojal(k)
	return Vector2.INF


func _draw() -> void:
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(-4000, -4000, 8000, 8000))   # visible bajo la lupa
	var lap := Estilo.fuente(Estilo.F_ELISEO)
	for k in llamadas.size():
		var r := _rect(k)
		var baja := (1.0 - _entra) * -8.0 if k == llamadas.size() - 1 else 0.0   # el nuevo baja a su lugar
		var c := r.get_center() + Vector2(0, baja)
		draw_set_transform(c, _giro(k), Vector2.ONE)
		var rl := Rect2(r.position - r.get_center(), r.size)
		draw_rect(Rect2(rl.position + Vector2(0.8, 1.2), rl.size), Color(0, 0, 0, 0.25))
		Dibujo.papel(self, rl, Color("ece4cc"), 31 + k, "lisa", 0.1)
		draw_line(rl.position + Vector2(2, 3.5), rl.position + Vector2(rl.size.x - 2, 3.5), Color(0.75, 0.3, 0.3, 0.35), 0.6)   # el renglón rojo de la planilla
		var o := _ojal(k) - r.get_center()   # el ojal de metal, como en la ficha
		draw_circle(o + Vector2(0.3, 0.4), 2.2, Color(0, 0, 0, 0.3))
		draw_circle(o, 2.0, Dibujo.LATON_OSCURO)
		draw_circle(o, 1.3, Dibujo.LATON.lightened(0.1))
		draw_circle(o, 0.8, Color("26302a"))
		if lap:
			draw_string(lap, rl.position + Vector2(11.0, 12.5), _texto(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, LAPIZ)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## «Pasaje Los Aromos 7» → «Aromos 7» (como en la planilla).
func _corta(lugar: String) -> String:
	var d := Datos.direccion(lugar)
	for pre in ["Pasaje ", "Calle ", "Av. ", "Los ", "Las ", "La "]:
		d = d.trim_prefix(pre)
	return d
