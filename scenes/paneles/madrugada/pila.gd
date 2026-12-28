extends Control
## Las notas viejas, debajo de la de encima: asoman por los bordes, cada una un poco girada. Se guardan tres
## como mucho (la más vieja, ya tapada, se descarta). `golpe` las hunde un pelito junto con la de encima.

const Papelito := preload("res://scenes/paneles/madrugada/papelito.gd")


var _hojas: Array = []   # {pos, rot, piv, tam, n}
var _golpe := 0.0
var _cuenta := 7

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func agregar(pos: Vector2, rot: float, corrida: Vector2, tam: Vector2, piv: Vector2) -> void:
	_cuenta += 1
	_hojas.append({"pos": pos + corrida, "rot": rot, "piv": piv, "tam": tam, "n": _cuenta})
	while _hojas.size() > 3:
		_hojas.pop_front()
	queue_redraw()

func golpe() -> void:
	_golpe = 1.0
	set_process(true)

func _process(delta: float) -> void:
	_golpe = maxf(_golpe - delta * 6.0, 0.0)
	queue_redraw()
	if _golpe <= 0.0:
		set_process(false)

func _draw() -> void:
	for h in _hojas:
		var piv: Vector2 = h["piv"]
		draw_set_transform_matrix(Transform2D(float(h["rot"]), h["pos"] + piv + Vector2(0, _golpe * 0.6)) * Transform2D(0.0, -piv))
		Papelito.dibujar_hoja(self, h["tam"], 0.6, int(h["n"]))
	draw_set_transform_matrix(Transform2D.IDENTITY)
