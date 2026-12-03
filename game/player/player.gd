class_name Player
extends CharacterBody2D
## The player character: top-down movement with a little acceleration and
## friction, and a sprite that faces the direction of travel. Its Creature
## child can stop it moving (Asleep) or slow it down (Frozen).

## Top speed, in pixels per second.
@export var max_speed: float = 90.0
## How quickly the player reaches top speed, in pixels per second squared.
@export var acceleration: float = 900.0
## How quickly the player stops once no key is held, in pixels per second squared.
@export var friction: float = 1200.0

## Frozen creatures move at this share of max_speed.
const FROZEN_SPEED := 1.0 / 3.0

## The order of the frames in player.png.
enum Facing { DOWN, LEFT, RIGHT, UP }

@onready var sprite: Sprite2D = $Sprite2D
@onready var creature: Creature = $Creature

## The direction the player last moved in, as a unit vector.
var facing := Vector2.DOWN


func _physics_process(delta: float) -> void:
	# A vector of length 0 to 1 built from the four move actions in Project Settings.
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if not creature.can_move:
		input = Vector2.ZERO
	var speed := max_speed
	if creature.statuses.has(Status.Kind.FROZEN):
		speed *= FROZEN_SPEED

	if input != Vector2.ZERO:
		velocity = velocity.move_toward(input * speed, acceleration * delta)
		_face(input)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	# Moves by velocity and slides along any wall it hits.
	move_and_slide()


## The direction the player is facing, for aiming pours.
func facing_vector() -> Vector2:
	return facing


func _face(direction: Vector2) -> void:
	facing = direction.normalized()
	if absf(direction.x) > absf(direction.y):
		sprite.frame = Facing.RIGHT if direction.x > 0.0 else Facing.LEFT
	else:
		sprite.frame = Facing.DOWN if direction.y > 0.0 else Facing.UP
