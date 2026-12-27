class_name DKLampShadows
extends Node
## Gece gölgeleri: yalnızca oyuncuya en yakın iki lamba gölge düşürür, öteki lambalar işlemciyi ve ekran kartını yormaz.
## Lamba değişirken gölge birden belirmez, koyulaşarak gelir.

const MOST := 2
const REACH := 13.0               ## kameradan bu kadar uzaktaki lambalar
const EVERY := 0.3                ## saniye
const STRONG := 0.85

var _wanted: Array = []
var _lit: Array = []
var _wait := 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = EVERY
		_choose()
	_lit = _lit.filter(func(lamp: Variant) -> bool: return is_instance_valid(lamp))
	for lamp in _lit.duplicate():
		var goal := STRONG if lamp in _wanted else 0.0
		lamp.shadow_opacity = move_toward(lamp.shadow_opacity, goal, delta * 2.5)
		if goal == 0.0 and lamp.shadow_opacity == 0.0:
			lamp.shadow_enabled = false
			_lit.erase(lamp)


func _choose() -> void:
	var camera := get_viewport().get_camera_3d()
	_wanted = []
	if camera == null or DKDaylight.is_day:
		return
	var eye := camera.global_position
	var near: Array = []
	for node in get_tree().get_nodes_in_group(DKDaylight.NIGHT_LIGHTS):
		var lamp := node as OmniLight3D
		if lamp != null and lamp.omni_range >= 6.0 and lamp.is_visible_in_tree():
			var away := lamp.global_position.distance_to(eye)
			if away < REACH:
				near.append([away, lamp])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for entry in near.slice(0, MOST):
		var lamp: OmniLight3D = entry[1]
		_wanted.append(lamp)
		if not lamp in _lit and _lit.size() < MOST + 1:
			lamp.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
			lamp.shadow_bias = 0.06
			lamp.shadow_opacity = 0.0
			lamp.shadow_enabled = true
			_lit.append(lamp)
