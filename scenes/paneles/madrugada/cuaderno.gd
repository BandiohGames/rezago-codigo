extends Button
## El cuaderno del fiado de la Nena: lo que se le debe (el adelanto). Un clic se lo paga ahora; si no, se
## cobra solo en la Madrugada siguiente. Pagado, queda tarjado con su timbre.

const Estilo := preload("res://scenes/componentes/estilo.gd")
const Hud := preload("res://scenes/componentes/hud.gd")


var monto := 0
var pagado := false
var _sacudida := 0.0

func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for e in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(e, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)

func sacudir() -> void:
	_sacudida = 1.0

func _process(delta: float) -> void:
	if _sacudida > 0.0:
		_sacudida = maxf(_sacudida - delta * 3.0, 0.0)
		queue_redraw()

func _draw() -> void:
	var alza := -2.0 if is_hovered() and not pagado else 0.0
	draw_set_transform(Vector2(sin(_sacudida * 40.0) * 2.5 * _sacudida, alza), 0.0, Vector2.ONE)
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(Rect2(r.position + Vector2(2, 3 - alza), r.size), Color(0, 0, 0, 0.35))
	draw_rect(r, Color("f3ecd6"))
	var g := Estilo.grano_papel()
	if g:
		draw_texture_rect(g, r, true)
	for i in range(1, 4):
		draw_line(Vector2(3, i * 11.0 + 4), Vector2(size.x - 3, i * 11.0 + 4), Color(0.45, 0.6, 0.8, 0.3), 1.0)
	draw_rect(Rect2(Vector2(0, 0), Vector2(size.x, 5)), Color("7a2a20"))   # el lomo
	var fm := Estilo.fuente(Estilo.F_MANO)
	var f := Estilo.fuente(Estilo.F_MAQUINA)
	draw_string(fm, Vector2(6, 17), tr("El joven del correo"), HORIZONTAL_ALIGNMENT_LEFT, size.x - 8, 9, Color(0.16, 0.22, 0.4, 0.75))
	draw_string(fm, Vector2(6, 30), tr("debe: %s") % Hud.formato_pesos(monto), HORIZONTAL_ALIGNMENT_LEFT, size.x - 8, 12, Color("2a3a6a"))
	if pagado:
		draw_line(Vector2(5, 26), Vector2(size.x - 10, 25), Color("2a3a6a"), 1.2)   # tarjado
		draw_set_transform(Vector2(size.x / 2.0 + 6, 38), -0.18, Vector2.ONE)
		draw_rect(Rect2(-24, -7, 48, 12), Color(0.18, 0.42, 0.18, 0.7), false, 1.2)
		draw_string(f, Vector2(-24, 2), tr("PAGADO"), HORIZONTAL_ALIGNMENT_CENTER, 48, 7, Color(0.18, 0.42, 0.18, 0.8))
	else:
		draw_string(f, Vector2(6, 41), tr("clic: pagarle ahora") if is_hovered() else tr("se cobra a la vuelta"), HORIZONTAL_ALIGNMENT_LEFT, size.x - 8, 6,
			Color(0.45, 0.16, 0.1, 0.85 if is_hovered() else 0.55))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
