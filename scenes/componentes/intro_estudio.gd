extends Control
## LA INTRO DEL ESTUDIO (Esteban: «el mapache más pequeño, y solo un fade in y fade out sencillo pero un
## poco más lento, que se vea cinemático»). Negro, el logo de bandioh aparece despacio, se queda y se va. Nada se
## escala ni se mueve (escalar el nodo hacía titilar el borde): el logo se dibuja quieto, con mipmaps. Una vez por
## sesión; cualquier tecla o clic la salta.

signal terminada

const LOGO := "res://art/estudio/logo_vertical.png"
const RECT := Rect2(250, 105, 140, 140)   # chico y centrado (el logo es cuadrado)
const ENTRA := 2.0
const QUEDA := 2.2
const SALE := 1.8
static var vista := false          # ya se mostró en esta sesión (al volver al título no se repite)

var _logo: TextureRect
var _tween: Tween
var _saliendo := false


func _ready() -> void:
	vista = true
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var negro := ColorRect.new()
	negro.color = Color.BLACK
	negro.size = size
	negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(negro)
	var t: Texture2D = load(LOGO)
	if t == null:   # sin logo, no hay intro
		_terminar.call_deferred()
		return
	_logo = TextureRect.new()
	_logo.texture = t
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_SCALE
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_logo.position = RECT.position
	_logo.size = RECT.size
	_logo.modulate.a = 0.0
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)
	_tween = create_tween()
	_tween.tween_interval(0.8)
	_tween.tween_property(_logo, "modulate:a", 1.0, ENTRA).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_interval(QUEDA)
	_tween.tween_property(_logo, "modulate:a", 0.0, SALE).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_interval(0.5)
	_tween.tween_callback(_terminar)


func _input(ev: InputEvent) -> void:
	if _saliendo:
		return
	if (ev is InputEventKey and ev.pressed and not ev.echo) or (ev is InputEventMouseButton and ev.pressed):
		get_viewport().set_input_as_handled()
		if _tween:
			_tween.kill()
		_saliendo = true
		var tw := create_tween()
		tw.tween_property(_logo, "modulate:a", 0.0, 0.3)
		tw.tween_callback(_terminar)


func _terminar() -> void:
	_saliendo = true
	terminada.emit()
	queue_free()
