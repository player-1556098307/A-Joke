## 两种战棋共用。区分点按、长按、拖动和双指缩放，避免缩放结束误走棋。
class_name BoardGestures
extends RefCounted

signal tapped(point: Vector2)
signal held(point: Vector2)
signal panned(delta: Vector2)
signal zoomed(center: Vector2, scale: float)

var _fingers := {}
var _mouse := false
var _origin := Vector2.ZERO
var _last := Vector2.ZERO
var _pressed_at := -1
var _last_touch := -1000
var _drag := false

func reset() -> void:
	_fingers.clear()
	_mouse = false
	_pressed_at = -1
	_drag = false

func poll() -> void:
	if not _drag and _pressed_at >= 0 and Time.get_ticks_msec()-_pressed_at >= 420:
		_pressed_at = -1
		held.emit(_origin)

func _down(point: Vector2) -> void:
	_origin = point
	_last = point
	_pressed_at = Time.get_ticks_msec()
	_drag = false

func _pan(point: Vector2) -> void:
	if not _drag and _origin.distance_to(point) < 8:
		return
	_drag = true
	_pressed_at = -1
	panned.emit(point-_last)
	_last=point

func _up(point: Vector2, area: Rect2) -> void:
	var tap := _pressed_at>=0 and not _drag and point.distance_to(_origin)<8 and area.has_point(point)
	reset()
	if tap: tapped.emit(point)

func handle(event: InputEvent, area: Rect2) -> bool:
	if event is InputEventScreenTouch:
		_last_touch = Time.get_ticks_msec()
		if event.pressed:
			if not area.has_point(event.position) or _fingers.size()>=2:
				return false
			_fingers[event.index]=event.position
			if _fingers.size()==1:
				_mouse=false
				_down(event.position)
			else:
				_pressed_at=-1
				_drag=true
		elif _fingers.has(event.index):
			_fingers.erase(event.index)
			if event.canceled:
				reset()
			elif _fingers.is_empty():
				_up(event.position,area)
			else:
				_last=_fingers.values()[0]
		else:
			return false
		return true
	if event is InputEventScreenDrag and _fingers.has(event.index):
		var previous: Vector2 = _fingers[event.index]
		_fingers[event.index]=event.position
		if _fingers.size()==2:
			var other: Vector2 = _fingers.values()[1 if _fingers.keys()[0]==event.index else 0]
			var factor := other.distance_to(event.position)/maxf(other.distance_to(previous),1.0)
			zoomed.emit((previous+other)*.5,clampf(factor,.6,1.6))
			panned.emit((event.position-previous)*.5)
		else:
			_pan(event.position)
		return true
	if not event is InputEventMouse or not _fingers.is_empty():
		return false
	if event.device == InputEvent.DEVICE_ID_EMULATION and Time.get_ticks_msec()-_last_touch<400:
		return false
	if event is InputEventMouseButton:
		if not event.pressed and event.button_index==MOUSE_BUTTON_LEFT and _mouse:
			_up(event.position,area)
			return true
		if not event.pressed or not area.has_point(event.position):
			return false
		if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			zoomed.emit(event.position,1.15 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.15)
			return true
		if event.button_index==MOUSE_BUTTON_LEFT:
			_mouse=true
			_down(event.position)
			return true
	if event is InputEventMouseMotion and _mouse:
		if event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			_pan(event.position)
		else:
			reset()
		return true
	return false
