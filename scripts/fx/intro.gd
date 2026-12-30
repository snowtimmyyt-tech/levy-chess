class_name Intro
extends CanvasLayer
## The opening: two title cards, each covered in blood and wiped away.
## A click or a key skips it.

signal finished

const HOLD := [3.0, 2.0] # seconds each card is shown
const SPLAT := 1.0       # blood piling up until nothing shows
const WIPE := 0.7        # blood wiped off, revealing what is next
const BLOOD := Color(0.5, 0.0, 0.02)
const TEXT := Color(0.93, 0.08, 0.1)

var time := 0.0
var card := 0
var phase := "hold" # hold, splat, wipe
var _card: Control
var _clip: Control
var _blood: Control
var _edge: Control
var _splats: Array = [] # [position, radius, shade]
var _drips: Array = []  # [start, length, width, delay]
var _shown := 0
var _size := Vector2(1600, 900)


func _ready() -> void:
	layer = 20
	_size = get_viewport().get_visible_rect().size
	_card = _layer(self, _draw_card)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP # nothing behind can be clicked
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.size = _size
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)
	_blood = _layer(_clip, _draw_blood)
	_edge = _layer(self, _draw_edge)
	_start_card(0)


func _layer(parent: Node, painter: Callable) -> Control:
	var c := Control.new()
	c.size = _size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(painter)
	parent.add_child(c)
	return c


func _start_card(n: int) -> void:
	card = n
	_drips.clear()
	if n == 0:
		# Drips hang from the bottom of the title.
		var font := UIKit.font(900)
		var width := font.get_string_size("Evil Chess", HORIZONTAL_ALIGNMENT_LEFT, -1, 150).x
		var x := (_size.x - width) / 2 + 18
		while x < (_size.x + width) / 2 - 12:
			_drips.append([Vector2(x, _size.y * 0.42 - 8), randf_range(50, 330), randf_range(5, 13), randf_range(0.0, 1.1)])
			x += randf_range(20, 46)


## One blot for every cell of a grid, in random order, so the screen ends up
## completely covered; plus loose drops for ragged edges.
func _make_splats() -> void:
	_splats.clear()
	var cell := 130.0
	for y in range(int(_size.y / cell) + 1):
		for x in range(int(_size.x / cell) + 1):
			var at := Vector2(x + 0.5, y + 0.5) * cell + Vector2(randf_range(-30, 30), randf_range(-30, 30))
			_splats.append([at, randf_range(125, 165), randf_range(-0.12, 0.1)])
	_splats.shuffle()
	_shown = 0


func _process(delta: float) -> void:
	time += delta
	match phase:
		"hold":
			if time >= HOLD[card]:
				_make_splats()
				_enter("splat")
		"splat":
			var t := minf(1.0, time / (SPLAT * 0.85))
			var want := int(_splats.size() * t * t) # slow start, then a flood
			if want > _shown:
				if _shown % 9 == 0 or want - _shown > 8:
					Audio.play("splat", randf_range(0.7, 1.3), -6)
				_shown = want
				_blood.queue_redraw()
			if time >= SPLAT:
				_enter("wipe")
				if card == 0:
					_start_card(1)
				else:
					_card.hide() # the main menu is underneath
		"wipe":
			var x := _size.x * ease(minf(1.0, time / WIPE), -2.0)
			_clip.position.x = x
			_blood.position.x = -x
			if time >= WIPE:
				_clip.position.x = 0
				_blood.position.x = 0
				_shown = 0
				_blood.queue_redraw()
				if _card.visible:
					_enter("hold")
				else:
					_done()
	_card.queue_redraw()
	_edge.queue_redraw()


func _enter(next: String) -> void:
	phase = next
	time = 0.0


func _input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed():
		get_viewport().set_input_as_handled()
		_done()


func _done() -> void:
	if is_queued_for_deletion():
		return
	finished.emit()
	queue_free()


func _draw_card() -> void:
	_card.draw_rect(Rect2(Vector2.ZERO, _size), Color(0.02, 0.0, 0.005))
	if card == 0:
		var seen := time if phase == "hold" else 99.0
		for d in _drips:
			var grown: float = d[1] * ease(clampf((seen - d[3]) / 2.2, 0.0, 1.0), 0.5)
			if grown <= 0:
				continue
			var end: Vector2 = d[0] + Vector2(0, grown)
			_card.draw_line(d[0], end, BLOOD, d[2], true)
			_card.draw_circle(end, d[2] * 0.75, BLOOD)
		_line(UIKit.font(900), "Evil Chess", 0.42, 150, TEXT)
		_line(UIKit.font(700), "made with Godot", 0.86, 56, Color(0.8, 0.3, 0.3))
	else:
		_line(UIKit.font(700), "made by", 0.43, 58, TEXT)
		_line(ThemeDB.fallback_font, "vibe_developer", 0.57, 86, TEXT)


func _line(font: Font, text: String, height: float, size: int, colour: Color) -> void:
	var at := Vector2(0, _size.y * height)
	_card.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, _size.x, size, 16, Color(0.22, 0, 0.01))
	_card.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, _size.x, size, colour)


func _draw_blood() -> void:
	for i in _shown:
		var at: Vector2 = _splats[i][0]
		var radius: float = _splats[i][1]
		var shade: float = _splats[i][2]
		var colour := BLOOD.lightened(shade) if shade > 0 else BLOOD.darkened(-shade)
		var rng := RandomNumberGenerator.new()
		rng.seed = i * 977 + 5 # the same ragged shape on every redraw
		var points := PackedVector2Array()
		for p in 18:
			points.append(at + Vector2.from_angle(TAU * p / 18) * radius * rng.randf_range(0.72, 1.22))
		_blood.draw_colored_polygon(points, colour)
		for drop in 5:
			_blood.draw_circle(at + Vector2.from_angle(rng.randf() * TAU) * radius * rng.randf_range(1.2, 1.7), rng.randf_range(5, 17), colour)


## Ragged blobs along the front of the wipe.
func _draw_edge() -> void:
	if phase != "wipe" or time >= WIPE:
		return
	var x := _clip.position.x
	for i in 16:
		_edge.draw_circle(Vector2(x + sin(i * 2.7) * 14, i * _size.y / 15.0), 36 + 22 * absf(sin(i * 1.9)), BLOOD)
