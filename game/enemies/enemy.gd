class_name Enemy
extends CharacterBody2D
## A hostile creature. Its body (health, temperature, stomach, statuses) is a
## Creature child, so potions affect enemies exactly as they affect you: gas
## puts them to sleep, fire makes them burn, charge stuns them.
##
## Behaviour is a small state machine: idle (or asleep) until it sees or
## hears you, then chase, wind up, attack and recover. Shamblers lunge,
## cinder wisps keep their distance and spit fire, and the Rootwarden slams
## the ground and breathes out clouds of bog gas.

enum Kind { SHAMBLER, WISP, WARDEN }
enum State { IDLE, CHASE, WINDUP, ATTACK, RECOVER, DEAD }

const HIT_FLASH := preload("res://game/fx/hit_flash.gdshader")
const MARSH := preload("res://data/ingredients/marsh_vapor.tres")

var kind := Kind.SHAMBLER
var state := State.IDLE
var creature: Creature
var sprite: Sprite2D
var target: Player
var home := Vector2.ZERO

# Tuning, set per kind in _configure().
var speed := 30.0
var sight := 110.0
var attack_range := 18.0
var windup_time := 0.5
var recover_time := 0.7
var damage := 12.0
var frames := 4
var anim_fps := 6.0
var flying := false
var hit_color := Color(0.9, 0.85, 0.7)
var death_color := Color(0.8, 0.6, 0.4)
var display := "Shambler"

var _timer := 0.0
var _anim := 0.0
var _flash := 0.0
var _lunge := Vector2.ZERO
var _light: PointLight2D
var _mat: ShaderMaterial
var _attack_count := 0
var _wander_target := Vector2.ZERO
var _grid: WorldGrid
var _alerted := false


static func create(k: Kind) -> Enemy:
	var e := Enemy.new()
	e.kind = k
	return e


func _ready() -> void:
	home = global_position
	_wander_target = home
	motion_mode = MOTION_MODE_FLOATING
	add_to_group("enemies")
	creature = Creature.new()
	creature.name = "Creature"
	sprite = Sprite2D.new()
	_mat = ShaderMaterial.new()
	_mat.shader = HIT_FLASH
	sprite.material = _mat
	var shadow := BlobShadow.new()
	add_child(shadow)
	add_child(sprite)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	shape.shape = circle
	add_child(shape)
	_configure(circle, shadow)
	add_child(creature)
	creature.damaged.connect(_on_damaged)
	creature.died.connect(_on_died)
	creature.heard.connect(_on_heard)
	_grid = get_tree().get_first_node_in_group("world_grid")


func _configure(circle: CircleShape2D, shadow: BlobShadow) -> void:
	match kind:
		Kind.SHAMBLER:
			display = "Shambler"
			sprite.texture = load("res://assets/art/characters/shambler.png")
			frames = 4
			sprite.offset = Vector2(0, -13)
			circle.radius = 6.0
			speed = 34.0
			damage = 14.0
			attack_range = 22.0
			creature.max_health = 50.0
			creature.heat_sensitivity = 0.55
			creature.burn_damage = 14.0
			hit_color = Color(0.85, 0.75, 0.55)
			death_color = Color(0.9, 0.6, 0.3)
			# Shamblers doze until something disturbs them.
			creature.ready.connect(func(): creature.add_status(Status.Kind.ASLEEP, 9999.0), CONNECT_ONE_SHOT)
			shadow.radius = 8.0
		Kind.WISP:
			display = "Cinder Wisp"
			sprite.texture = load("res://assets/art/characters/wisp.png")
			frames = 6
			anim_fps = 10.0
			sprite.offset = Vector2(0, -20)
			_mat.shader = preload("res://game/fx/hit_flash_unshaded.gdshader")
			circle.radius = 5.0
			speed = 46.0
			sight = 130.0
			attack_range = 95.0
			windup_time = 0.6
			recover_time = 1.4
			damage = 8.0
			flying = true
			creature.max_health = 30.0
			creature.heat_sensitivity = 1.0
			creature.burn_immune = true
			creature.normal_temperature = 60.0
			creature.cold_below = 25.0
			creature.cold_damage = 14.0
			hit_color = Color(1.0, 0.7, 0.3)
			death_color = Color(1.0, 0.6, 0.2)
			_light = Fx.make_light(Color(1.0, 0.55, 0.2), 70.0, 1.2, true)
			_light.position = Vector2(0, -18)
			add_child(_light)
			shadow.radius = 5.0
		Kind.WARDEN:
			display = "The Rootwarden"
			sprite.texture = load("res://assets/art/characters/warden.png")
			frames = 4
			anim_fps = 3.0
			sprite.offset = Vector2(0, -24)
			circle.radius = 14.0
			speed = 20.0
			sight = 150.0
			attack_range = 44.0
			windup_time = 0.9
			recover_time = 1.0
			damage = 24.0
			creature.max_health = 420.0
			creature.heat_sensitivity = 0.7
			creature.burn_damage = 22.0
			hit_color = Color(0.55, 0.4, 0.25)
			death_color = Color(0.6, 1.0, 0.7)
			shadow.radius = 20.0
			var eyes := Fx.make_light(Color(1.0, 0.5, 0.2), 40.0, 0.8)
			eyes.position = Vector2(0, -26)
			add_child(eyes)
	sprite.hframes = frames


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	_anim += delta * anim_fps
	_flash = maxf(_flash - delta * 6.0, 0.0)
	_mat.set_shader_parameter("flash", _flash)
	if target == null:
		target = get_tree().get_first_node_in_group("player")
	var asleep := creature.statuses.has(Status.Kind.ASLEEP)
	var stunned := not creature.can_move
	var slow := 1.0 / 3.0 if creature.statuses.has(Status.Kind.FROZEN) else 1.0
	if asleep:
		_anim = 0.0
		if randf() < delta * 0.8:
			Fx.popup(global_position + Vector2(randf_range(-4, 4), -26), "z", Color(0.7, 0.75, 1.0))
	if kind == Kind.WISP:
		_wisp_heat(delta)
	var desired := Vector2.ZERO
	match state:
		State.IDLE:
			if not stunned and _can_see_target():
				_alert()
			elif not stunned and kind != Kind.WARDEN:
				desired = _wander(delta) * 0.4
		State.CHASE:
			if stunned:
				pass
			elif not is_instance_valid(target) or target.is_dead():
				state = State.IDLE
			else:
				var to := target.global_position - global_position
				var dist := to.length()
				if kind == Kind.WISP:
					# Hover at range, drifting sideways.
					var side := to.orthogonal().normalized() * sin(Time.get_ticks_msec() * 0.001 + home.x)
					desired = (to.normalized() * (1.0 if dist > 80.0 else -1.0) + side * 0.8).normalized()
					if dist < attack_range and _timer <= 0.0 and _has_line(target.global_position):
						_start_windup()
				else:
					desired = _steer(to.normalized())
					if dist < attack_range and _timer <= 0.0:
						_start_windup()
				_timer -= delta
		State.WINDUP:
			_timer -= delta
			sprite.position = Vector2(randf_range(-1, 1), 0) * (1.0 - _timer / windup_time) * 1.5
			if not stunned and _timer <= 0.0:
				_attack()
			elif stunned:
				state = State.RECOVER
				_timer = recover_time
		State.ATTACK:
			_timer -= delta
			velocity = _lunge
			_lunge = _lunge.move_toward(Vector2.ZERO, 600.0 * delta)
			if _timer <= 0.0:
				_land_attack()
		State.RECOVER:
			_timer -= delta
			if _timer <= 0.0:
				state = State.CHASE
				_timer = randf_range(0.2, 0.6)
	if state != State.ATTACK:
		var want := desired * speed * slow
		if stunned:
			want = Vector2.ZERO
		velocity = velocity.move_toward(want, 400.0 * delta)
	move_and_slide()
	_animate(desired)


func _animate(desired: Vector2) -> void:
	var moving := velocity.length() > 4.0 or kind == Kind.WISP or kind == Kind.WARDEN
	sprite.frame = int(_anim) % frames if moving else 0
	if absf(velocity.x) > 2.0 and kind != Kind.WARDEN:
		sprite.flip_h = velocity.x < 0.0
	if state == State.WINDUP:
		var t := 1.0 - _timer / windup_time
		sprite.scale = Vector2(1.0 + t * 0.15, 1.0 - t * 0.12)
		_mat.set_shader_parameter("flash", 0.35 * t)
	else:
		sprite.scale = sprite.scale.lerp(Vector2.ONE, 0.25)
	if flying:
		sprite.position.y = sin(Time.get_ticks_msec() * 0.004 + home.x) * 2.5
	if _light:
		_light.energy = 1.1 + 0.25 * sin(Time.get_ticks_msec() * 0.02)


# ---------------------------------------------------------------- senses

func _can_see_target() -> bool:
	if not is_instance_valid(target) or target.is_dead():
		return false
	var d := global_position.distance_to(target.global_position)
	return d < sight and _has_line(target.global_position)


func _has_line(to: Vector2) -> bool:
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -4), to + Vector2(0, -4))
	q.exclude = [get_rid()]
	if is_instance_valid(target):
		q.exclude.append(target.get_rid())
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _alert() -> void:
	if state == State.DEAD:
		return
	state = State.CHASE
	_timer = 0.4
	if not _alerted:
		_alerted = true
		Fx.popup(global_position + Vector2(0, -30 if kind != Kind.WARDEN else -54), "!", Color(1.0, 0.85, 0.3), true)
		Sfx.play(&"alert_%s" % Kind.keys()[kind].to_lower(), global_position)
		if kind == Kind.WARDEN:
			Game.set_flag(&"warden_awake")


func _on_heard(_at: Vector2) -> void:
	if state == State.IDLE:
		_alert()


func _wander(delta: float) -> Vector2:
	if global_position.distance_to(_wander_target) < 4.0 or randf() < delta * 0.2:
		_wander_target = home + Vector2(randf_range(-32, 32), randf_range(-24, 24))
	var to := _wander_target - global_position
	return to.normalized() if to.length() > 4.0 else Vector2.ZERO


## Turns away from walls in the way so creatures slide around corners.
func _steer(dir: Vector2) -> Vector2:
	if flying:
		return dir
	for angle in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var d := dir.rotated(angle)
		if not test_move(global_transform, d * 10.0):
			return d
	return dir


# ---------------------------------------------------------------- attacks

func _start_windup() -> void:
	state = State.WINDUP
	_timer = windup_time
	Sfx.play(&"windup", global_position, -6.0)


func _attack() -> void:
	_attack_count += 1
	match kind:
		Kind.SHAMBLER:
			state = State.ATTACK
			_timer = 0.22
			_lunge = (target.global_position - global_position).normalized() * 200.0
			Sfx.play(&"lunge", global_position)
		Kind.WISP:
			var bolt := EmberBolt.new()
			bolt.position = global_position + Vector2(0, -18)
			bolt.direction = (target.global_position + Vector2(0, -8) - bolt.position).normalized()
			bolt.shooter = self
			get_parent().add_child(bolt)
			Sfx.play(&"fireball", global_position)
			state = State.RECOVER
			_timer = recover_time
		Kind.WARDEN:
			if _attack_count % 3 == 0:
				_breathe_gas()
				state = State.RECOVER
				_timer = recover_time * 1.5
			else:
				state = State.ATTACK
				_timer = 0.15
				_lunge = Vector2.ZERO


func _land_attack() -> void:
	match kind:
		Kind.SHAMBLER:
			if is_instance_valid(target) and global_position.distance_to(target.global_position) < 18.0:
				target.take_hit(damage, global_position)
		Kind.WARDEN:
			# A ground slam: everything nearby is hurt and thrown back.
			Fx.shake(0.55)
			Fx.burst(&"dust", global_position, Color.WHITE, 6.0)
			Fx.burst(&"hit", global_position, hit_color, 2.0)
			Sfx.play(&"slam", global_position)
			var ring := ShockRing.new()
			ring.position = global_position
			ring.radius = attack_range
			get_parent().add_child(ring)
			if is_instance_valid(target) and global_position.distance_to(target.global_position) < attack_range + 6.0:
				target.take_hit(damage, global_position)
	state = State.RECOVER
	_timer = recover_time


func _breathe_gas() -> void:
	var spills: Spills = get_tree().get_first_node_in_group("spills")
	if spills == null or not is_instance_valid(target):
		return
	var toward := (target.global_position - global_position).normalized()
	var at := global_position + toward * 34.0
	spills.add(at, {MARSH: 45.0})
	Fx.burst(&"steam", at, Color.WHITE, 6.0)
	Sfx.play(&"gas", at)


## Cinder wisps warm the air around them, which can set things alight.
func _wisp_heat(delta: float) -> void:
	if _grid:
		_grid.add_heat(global_position, 260.0 * delta)
	if randf() < delta * 14.0:
		Fx.burst(&"fire", global_position + Vector2(randf_range(-3, 3), -12 + sprite.position.y), Color.WHITE, 0.5)


# ---------------------------------------------------------------- damage

func _on_damaged(amount: float) -> void:
	if state == State.DEAD:
		return
	_flash = 1.0
	if amount >= 1.0:
		Fx.popup(global_position + Vector2(randf_range(-6, 6), -24 if kind != Kind.WARDEN else -48), str(roundi(amount)), Color(1.0, 0.9, 0.6) if amount < 20.0 else Color(1.0, 0.5, 0.3), amount >= 20.0)
		Fx.burst(&"hit", global_position + Vector2(0, -10), hit_color, minf(amount / 10.0, 2.0))
	if amount >= 10.0:
		Sfx.play(&"hurt_%s" % Kind.keys()[kind].to_lower(), global_position, -3.0)
	if state == State.IDLE:
		_alert()


func _on_died() -> void:
	state = State.DEAD
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	Game.stats.slain += 1
	Fx.burst(&"death", global_position, death_color)
	Sfx.play(&"die_%s" % Kind.keys()[kind].to_lower(), global_position)
	remove_from_group("enemies")
	if kind == Kind.WARDEN:
		Fx.hitstop(0.35, 0.1)
		Fx.shake(1.0)
		Fx.flash(Color(1.0, 0.95, 0.8), 0.7)
		Fx.light_flash(global_position, Color(0.6, 1.0, 0.7), 260.0, 3.0, 2.0)
		for i in 6:
			get_tree().create_timer(0.15 * i).timeout.connect(func(): Fx.burst(&"explosion", global_position + Vector2(randf_range(-16, 16), randf_range(-40, 0)), Color.WHITE, 0.6))
		Game.set_flag(&"warden_slain")
		Game.notify("The Rootwarden falls. The thorns wither.", Color(0.7, 1.0, 0.75))
	else:
		Fx.hitstop(0.06)
		Fx.shake(0.15)
	var tw := create_tween()
	tw.tween_property(sprite, "scale", Vector2(1.3, 0.2), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.5)
	tw.tween_callback(queue_free)


func _process(_delta: float) -> void:
	queue_redraw()


## A small health bar over enemies that have been hurt (the Rootwarden's is
## on the HUD instead).
func _draw() -> void:
	if state == State.DEAD or kind == Kind.WARDEN or creature == null or creature.health >= creature.max_health:
		return
	var y := -34.0 if kind == Kind.SHAMBLER else -32.0
	var w := 16.0
	draw_rect(Rect2(-w / 2 - 1, y - 1, w + 2, 4), Color(0.03, 0.02, 0.03, 0.85))
	draw_rect(Rect2(-w / 2, y, w * health_share(), 2), Color(0.85, 0.25, 0.2))
	var x := -w / 2
	for kind_ in creature.statuses:
		draw_rect(Rect2(x, y - 4, 3, 2), Status.color_of(kind_))
		x += 4


## Health as a share, for health bars.
func health_share() -> float:
	return creature.health / creature.max_health
