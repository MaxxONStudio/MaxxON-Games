extends CharacterBody3D

const StationHUD = preload("res://scripts/hud.gd")
const WALK_SPEED := 5.7
const ACCELERATION := 28.0
const GRAVITY := 21.0
const JUMP_SPEED := 7.0
const EYE_HEIGHT := 1.58

var active := true
var _jump_requested := false
var _walk_cycle := 0.0
var _hud: StationHUD

@onready var _head: Node3D = $Head


func _ready() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.78
	capsule.radius = 0.33
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = capsule.height * 0.5
	add_child(collider)
	floor_snap_length = 0.25
	_hud = $"../HUD/Overlay"
	_hud.look_dragged.connect(_look)
	_hud.jump_pressed.connect(_request_jump)


func reset(at: Vector3) -> void:
	global_position = at
	rotation = Vector3.ZERO
	_head.rotation = Vector3.ZERO
	_head.position.y = EYE_HEIGHT
	velocity = Vector3.ZERO
	_walk_cycle = 0.0
	_jump_requested = false
	active = true


func finish() -> void:
	active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event.screen_relative * 0.0026)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _hud.mobile_controls:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_SPACE:
				_request_jump()


func _physics_process(delta: float) -> void:
	if not active:
		return
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	)
	var move: Vector2 = (keys + _hud.move_vector).limit_length()
	var direction := transform.basis * Vector3(move.x, 0.0, move.y)
	velocity.x = move_toward(velocity.x, direction.x * WALK_SPEED, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, direction.z * WALK_SPEED, ACCELERATION * delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif _jump_requested:
		velocity.y = JUMP_SPEED
	_jump_requested = false
	move_and_slide()

	var speed := Vector2(velocity.x, velocity.z).length() / WALK_SPEED
	var bob := 0.0
	if is_on_floor() and speed > 0.1:
		_walk_cycle += delta * 11.0 * speed
		bob = sin(_walk_cycle) * speed * 0.027
	_head.position.y = lerpf(_head.position.y, EYE_HEIGHT + bob, minf(delta * 14.0, 1.0))


func _request_jump() -> void:
	_jump_requested = true


func _look(amount: Vector2) -> void:
	rotation.y = wrapf(rotation.y - amount.x, -PI, PI)
	_head.rotation.x = clampf(_head.rotation.x - amount.y, -1.42, 1.42)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_jump_requested = false
