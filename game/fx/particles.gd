class_name FxParticles
extends Node2D
## A lightweight particle system drawn in code. Fx owns two of these per
## level, one blended additively (fire, sparks, glows) and one normally
## (smoke, dust, droplets, debris). Particles live in packed arrays so a few
## thousand stay cheap.

const MAX := 2500

enum Shape { SQUARE, CIRCLE, STREAK }

var pos := PackedVector2Array()
var vel := PackedVector2Array()
var life := PackedFloat32Array()      # seconds left
var span := PackedFloat32Array()      # total lifetime
var size_a := PackedFloat32Array()    # size at birth
var size_b := PackedFloat32Array()    # size at death
var col_a := PackedColorArray()
var col_b := PackedColorArray()
var grav := PackedFloat32Array()
var drag := PackedFloat32Array()
var shape := PackedByteArray()


func spawn(p: Vector2, v: Vector2, lifetime: float, s0: float, s1: float, c0: Color, c1: Color,
		gravity := 0.0, damping := 0.0, kind := Shape.SQUARE) -> void:
	if pos.size() >= MAX:
		return
	pos.append(p)
	vel.append(v)
	life.append(lifetime)
	span.append(lifetime)
	size_a.append(s0)
	size_b.append(s1)
	col_a.append(c0)
	col_b.append(c1)
	grav.append(gravity)
	drag.append(damping)
	shape.append(kind)


func _process(delta: float) -> void:
	var i := 0
	var n := pos.size()
	while i < n:
		life[i] -= delta
		if life[i] <= 0.0:
			_remove(i)
			n -= 1
			continue
		var v := vel[i]
		v.y += grav[i] * delta
		v *= maxf(0.0, 1.0 - drag[i] * delta)
		vel[i] = v
		pos[i] += v * delta
		i += 1
	queue_redraw()


func _remove(i: int) -> void:
	var last := pos.size() - 1
	pos[i] = pos[last]; pos.resize(last)
	vel[i] = vel[last]; vel.resize(last)
	life[i] = life[last]; life.resize(last)
	span[i] = span[last]; span.resize(last)
	size_a[i] = size_a[last]; size_a.resize(last)
	size_b[i] = size_b[last]; size_b.resize(last)
	col_a[i] = col_a[last]; col_a.resize(last)
	col_b[i] = col_b[last]; col_b.resize(last)
	grav[i] = grav[last]; grav.resize(last)
	drag[i] = drag[last]; drag.resize(last)
	shape[i] = shape[last]; shape.resize(last)


func _draw() -> void:
	for i in pos.size():
		var t := 1.0 - life[i] / span[i]
		var s := lerpf(size_a[i], size_b[i], t)
		if s <= 0.05:
			continue
		var c := col_a[i].lerp(col_b[i], t)
		var p := pos[i]
		match shape[i]:
			Shape.CIRCLE:
				draw_circle(p, s, c)
			Shape.STREAK:
				draw_line(p, p - vel[i] * 0.035, c, s)
			_:
				var h := s * 0.5
				draw_rect(Rect2(p.x - h, p.y - h, s, s), c)


func clear() -> void:
	for arr in [pos, vel, life, span, size_a, size_b, col_a, col_b, grav, drag, shape]:
		arr.resize(0)
