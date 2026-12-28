extends Control
## EL VAPOR DEL TÉ, estilizado (no hiperreal): tres hebras finas que nacen de la boca de la taza, suben
## meciéndose en una S que se abre, se ensanchan un poco y se desvanecen; cada una "respira" (aparece y se
## va) a su ritmo, así nunca se ve un patrón. Luz tibia de la lámpara. `speed_scale` lo aviva (un sorbo) y
## `modulate.a` lo apaga cuando el té se enfría (lo maneja el escritorio, como antes con las partículas).

var speed_scale := 1.0
var _t := 0.0
const ALTO := 30.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	_t += delta * speed_scale
	if modulate.a > 0.01:
		queue_redraw()

func _draw() -> void:
	for k in 3:
		var fase := k * 2.1
		var vida := 0.5 + 0.5 * sin(_t * 0.7 + fase * 1.3)          # cada hebra aparece y se va a su ritmo
		if vida < 0.08:
			continue
		var base := Vector2((k - 1) * 4.0, 0.0)
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for i in 16:
			var u := i / 15.0
			var y := -u * ALTO * (0.75 + 0.25 * vida)
			var amp := 1.0 + u * u * 6.0                                   # la S se abre al subir
			var x := sin(u * 4.2 - _t * 1.6 + fase) * amp + sin(u * 1.7 + _t * 0.5 + fase) * 1.5 * u
			pts.append(base + Vector2(x, y))
			var a := sin(u * PI) * (1.0 - u * 0.4) * 0.34 * vida             # nace y muere suave
			cols.append(Color(1.0, 0.97, 0.9, a))
		# trazos continuos (por tramos se notaban los empalmes): uno ancho y tenue, otro fino encima
		var tenue := PackedColorArray()
		for c in cols:
			tenue.append(Color(c, c.a * 0.45))
		draw_polyline_colors(pts, tenue, 3.4, true)
		draw_polyline_colors(pts, cols, 1.3, true)
