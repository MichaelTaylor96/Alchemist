class_name Player
extends CharacterBody2D
## The player character: top-down movement with a little acceleration and
## friction, a four-direction walk cycle, a swinging lantern, and a dodge
## roll. Its Creature child can stop it moving (Asleep) or slow it down
## (Frozen). In the chapter, falling sends you back to the last campfire.

## Top speed, in pixels per second.
@export var max_speed: float = 90.0
## How quickly the player reaches top speed, in pixels per second squared.
@export var acceleration: float = 900.0
## How quickly the player stops once no key is held, in pixels per second squared.
@export var friction: float = 1200.0

## Frozen creatures move at this share of max_speed.
const FROZEN_SPEED := 1.0 / 3.0
const DODGE_SPEED := 230.0
const DODGE_TIME := 0.22
const DODGE_COOLDOWN := 0.55
## Seconds you can't be hurt again after a hit.
const HURT_GRACE := 0.7

## The rows of alchemist.png.
enum Facing { DOWN, LEFT, RIGHT, UP }

@onready var sprite: Sprite2D = $Sprite2D
@onready var creature: Creature = $Creature

## The direction the player last moved in, as a unit vector.
var facing := Vector2.DOWN
## The nearest thing that E would use, or null. The HUD shows its prompt.
var focus: Interactable = null

var _row := Facing.DOWN
var _walk := 0.0
var _step_timer := 0.0
var _dodge_left := 0.0
var _dodge_cooldown := 0.0
var _dodge_dir := Vector2.ZERO
var _grace := 0.0
var _dead := false
var _lantern: Sprite2D
var _lantern_light: PointLight2D
var _lantern_swing := 0.0
var _lantern_vel := 0.0
var _mat: ShaderMaterial


func _ready() -> void:
	add_to_group("player")
	sprite.texture = preload("res://assets/art/characters/alchemist.png")
	sprite.hframes = 4
	sprite.vframes = 4
	sprite.offset = Vector2(0, -11)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://game/fx/hit_flash.gdshader")
	sprite.material = _mat
	var shadow := BlobShadow.new()
	shadow.radius = 6.0
	add_child(shadow)
	_lantern = Sprite2D.new()
	_lantern.texture = preload("res://assets/art/characters/lantern.png")
	_lantern.offset = Vector2(0, 3)
	var lm := CanvasItemMaterial.new()
	lm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_lantern.material = lm
	add_child(_lantern)
	_lantern_light = Fx.make_light(Color(1.0, 0.78, 0.5), 150.0, 1.15, true)
	add_child(_lantern_light)
	creature.died.connect(_on_died)
	creature.damaged.connect(_on_damaged)


func _physics_process(delta: float) -> void:
	_grace = maxf(_grace - delta, 0.0)
	_dodge_cooldown = maxf(_dodge_cooldown - delta, 0.0)
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if not creature.can_move or _dead:
		input = Vector2.ZERO
	var speed := max_speed
	if creature.statuses.has(Status.Kind.FROZEN):
		speed *= FROZEN_SPEED

	if _dodge_left > 0.0:
		_dodge_left -= delta
		velocity = _dodge_dir * DODGE_SPEED * (0.5 + _dodge_left / DODGE_TIME)
		if randf() < 0.6:
			Fx.burst(&"dust", global_position, Color.WHITE, 1.0, _dodge_dir)
	elif input != Vector2.ZERO:
		velocity = velocity.move_toward(input * speed, acceleration * delta)
		_face(input)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	if Input.is_action_just_pressed("dodge") and _dodge_cooldown <= 0.0 and creature.can_move and not _dead:
		_dodge(input if input != Vector2.ZERO else facing)

	move_and_slide()
	_animate(delta)
	_update_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and focus and not _dead and creature.can_move:
		focus.interact(self)
		get_viewport().set_input_as_handled()


## The direction the player is facing, for aiming pours.
func facing_vector() -> Vector2:
	return facing


func _face(direction: Vector2) -> void:
	facing = direction.normalized()
	if absf(direction.x) > absf(direction.y):
		_row = Facing.RIGHT if direction.x > 0.0 else Facing.LEFT
	else:
		_row = Facing.DOWN if direction.y > 0.0 else Facing.UP


## Turns to face a point, such as where you're throwing.
func look_at_point(point: Vector2) -> void:
	_face(point - global_position)


func _animate(delta: float) -> void:
	var moving := velocity.length() > 10.0
	if moving:
		_walk += delta * velocity.length() / 9.0
		_step_timer -= delta
		if _step_timer <= 0.0 and _dodge_left <= 0.0:
			_step_timer = 0.3
			Fx.burst(&"dust", global_position + Vector2(0, 1), Color.WHITE, 0.4, velocity.normalized())
			Sfx.play(&"step", global_position, -14.0, 0.15)
	else:
		_walk = 0.0
	var f := int(_walk) % 4 if moving else 0
	sprite.frame = _row * 4 + f
	# Squash while dodging, flash while hurt.
	if _dodge_left > 0.0:
		sprite.scale = Vector2(1.15, 0.85)
	else:
		sprite.scale = sprite.scale.lerp(Vector2.ONE, 0.3)
	var blink := _grace > 0.0 and int(_grace * 20.0) % 2 == 0
	_mat.set_shader_parameter("flash", 0.8 if blink and _grace > HURT_GRACE - 0.15 else 0.0)
	sprite.modulate.a = 0.55 if blink else 1.0
	# The lantern hangs from the hand and swings with movement.
	var hand := Vector2(6, -6)
	match _row:
		Facing.LEFT: hand = Vector2(-6, -6)
		Facing.UP: hand = Vector2(5, -8)
	_lantern.z_index = -1 if _row == Facing.UP else 0
	_lantern_vel += (-_lantern_swing * 60.0 - velocity.x * 0.08) * delta
	_lantern_vel *= 0.92
	_lantern_swing += _lantern_vel * delta * 10.0
	_lantern.position = hand + Vector2(0, (1 if f % 2 == 1 else 0))
	_lantern.rotation = clampf(_lantern_swing, -0.8, 0.8)
	_lantern_light.position = _lantern.position + Vector2(0, 5).rotated(_lantern.rotation)
	_lantern_light.energy = 1.1 + 0.05 * sin(Time.get_ticks_msec() * 0.011)


func _dodge(dir: Vector2) -> void:
	_dodge_dir = dir.normalized()
	_dodge_left = DODGE_TIME
	_dodge_cooldown = DODGE_COOLDOWN
	_grace = maxf(_grace, DODGE_TIME + 0.05)
	Sfx.play(&"dodge", global_position, -6.0)


func _update_focus() -> void:
	var best: Interactable = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("interactables"):
		var it := node as Interactable
		if it == null or not it.can_interact(self):
			continue
		var d := it.focus_point().distance_to(global_position + Vector2(0, -6))
		if d < it.reach and d < best_d:
			best = it
			best_d = d
	focus = best


# ---------------------------------------------------------------- damage

## A hit from an enemy: hurts, knocks you back and shakes the screen. You
## can't be hit again for a moment, or while dodging.
func take_hit(amount: float, from: Vector2) -> void:
	if _grace > 0.0 or _dead:
		return
	_grace = HURT_GRACE
	creature.hurt(amount)
	creature.push((global_position - from).normalized() * 160.0)


func _on_damaged(amount: float) -> void:
	if amount < 1.0:
		return
	Fx.shake(clampf(amount / 30.0, 0.15, 0.6))
	Fx.chroma(clampf(amount / 15.0, 0.4, 1.0))
	Fx.flash(Color(0.8, 0.1, 0.1), 0.18)
	Fx.hitstop(0.05)
	Fx.burst(&"hit", global_position + Vector2(0, -10), Color(0.75, 0.1, 0.15), 1.2)
	Fx.popup(global_position + Vector2(0, -26), str(roundi(amount)), Color(1.0, 0.35, 0.35))
	Sfx.play(&"hurt_player", global_position, -2.0)


func is_dead() -> bool:
	return _dead


func _on_died() -> void:
	if not Game.in_chapter:
		return
	_dead = true
	Game.stats.deaths += 1
	Sfx.ui(&"death")
	Fx.flash(Color(0.3, 0.0, 0.05), 0.5)
	Engine.time_scale = 0.4
	var tw := create_tween().set_ignore_time_scale()
	tw.tween_property(sprite, "rotation", PI / 2.0, 0.5).set_trans(Tween.TRANS_BOUNCE)
	tw.tween_interval(1.0)
	tw.tween_callback(func():
		Engine.time_scale = 1.0
		Game.blink(_respawn, 0.6))


func _respawn() -> void:
	_dead = false
	sprite.rotation = 0.0
	global_position = Game.checkpoint
	velocity = Vector2.ZERO
	var spills: Spills = get_tree().get_first_node_in_group("spills")
	creature.reset()
	rest()
	Game.notify("You wake by the campfire.", Color(1.0, 0.8, 0.6))


## A full rest: health and statuses restored, flasks restocked.
func rest() -> void:
	creature.reset()
	Fx.burst(&"heal", global_position, Color.WHITE, 2.0)
	var inv: Inventory = $Inventory
	inv.restock_flasks()
