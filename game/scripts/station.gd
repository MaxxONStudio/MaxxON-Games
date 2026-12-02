extends Node3D

const PlayerController = preload("res://scripts/player.gd")
const StationHUD = preload("res://scripts/hud.gd")
const SPAWN := Vector3(0, 0.12, 21)
const EVACUATION := Vector3(0, 0, 26)
const BEACON_LOCATIONS := [
	Vector3(0, 0, 9),
	Vector3(-23, 0, 0),
	Vector3(21, 0, -4),
	Vector3(-15, 0, -23),
	Vector3(18, 0, -24),
]
const AMBER := Color("#ffad50")
const MINT := Color("#65e1b8")

class Beacon:
	var location: Vector3
	var lamp: MeshInstance3D
	var ring: MeshInstance3D
	var sign: Label3D
	var collected := false

var _snow := _material(Color("#cadbe2"))
var _hull := _material(Color("#254958"))
var _trim := _material(Color("#467187"))
var _deck := _material(Color("#365461"))
var _rubber := _material(Color("#152d39"))
var _glass := _material(Color("#5da9c0"), 0.5)
var _standby := _material(AMBER, 1.0)
var _online := _material(MINT, 0.8)
var _ice := _material(Color("#94b7ca"))
var _beacons: Array[Beacon] = []
var _pad_ring: MeshInstance3D
var _pad_sign: Label3D
var _score := 0
var _time := 0.0
var _complete := false

@onready var _player: PlayerController = $Player
@onready var _hud: StationHUD = $HUD/Overlay


func _ready() -> void:
	_build_environment()
	_build_station()
	_hud.restart_requested.connect(_restart)
	_restart()


func _physics_process(delta: float) -> void:
	if _complete:
		return
	_time += delta
	var player_position := _player.global_position
	var on_ground := player_position.y < 2.4
	for index in _beacons.size():
		var beacon := _beacons[index]
		beacon.lamp.rotation.y += delta * (0.65 if beacon.collected else 1.6)
		beacon.lamp.position.y = 1.92 + sin(_time * 2.5 + index) * 0.11
		if not beacon.collected and on_ground and player_position.distance_squared_to(beacon.location) < 2.6 ** 2:
			_activate(beacon)

	if _score == _beacons.size() and on_ground and player_position.distance_squared_to(EVACUATION) < 2.8 ** 2:
		_complete = true
		_player.finish()
		_hud.show_result(_time)
	elif player_position.y < -8.0:
		_player.reset(SPAWN)


func _activate(beacon: Beacon) -> void:
	beacon.collected = true
	beacon.lamp.material_override = _online
	beacon.ring.material_override = _online
	beacon.sign.modulate = MINT
	_score += 1
	_hud.refresh(_score, _beacons.size())
	if _score == _beacons.size():
		_pad_ring.material_override = _online
		_pad_sign.text = "ЭВАКУАЦИЯ ГОТОВА"
		_pad_sign.modulate = MINT


func _restart() -> void:
	_score = 0
	_time = 0.0
	_complete = false
	for beacon in _beacons:
		beacon.collected = false
		beacon.lamp.material_override = _standby
		beacon.ring.material_override = _standby
		beacon.sign.modulate = AMBER
	_pad_ring.material_override = _trim
	_pad_sign.text = "ЗОНА ЭВАКУАЦИИ"
	_pad_sign.modulate = Color("#d3edf7")
	_player.reset(SPAWN)
	_hud.reset()
	_hud.refresh(_score, _beacons.size())


func _build_environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#163851")
	sky_material.sky_horizon_color = Color("#a3c4d2")
	sky_material.ground_horizon_color = Color("#9fc1d1")
	sky_material.ground_bottom_color = Color("#546b7e")
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#beddf4")
	environment.ambient_light_energy = 0.7
	environment.fog_enabled = true
	environment.fog_light_color = Color("#9db9ca")
	environment.fog_density = 0.008
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-29, -36, 0)
	sun.light_color = Color("#ffe4c5")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55.0
	add_child(sun)

	_box(self, Vector3(0, -0.5, 0), Vector3(220, 1, 220), _snow, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4127
	for index in 32:
		var angle := TAU * float(index) / 32.0
		var distance := rng.randf_range(70.0, 100.0)
		var height := rng.randf_range(12.0, 29.0)
		var ridge := CylinderMesh.new()
		ridge.top_radius = rng.randf_range(0.0, 5.0)
		ridge.bottom_radius = rng.randf_range(9.0, 18.0)
		ridge.height = height
		ridge.radial_segments = 5
		ridge.rings = 0
		var peak := _mesh(self, ridge, Vector3(cos(angle) * distance, height * 0.28, sin(angle) * distance), _ice if index % 3 == 0 else _snow)
		peak.rotation.y = rng.randf_range(0.0, TAU)


func _build_station() -> void:
	_box(self, Vector3(0, 0.014, 4), Vector3(4.5, 0.022, 49), _deck)
	_box(self, Vector3(0, 0.018, -13), Vector3(55, 0.024, 3.6), _deck)
	for z in range(-19, 28, 3):
		for x in [-2.0, 2.0]:
			_box(self, Vector3(x, 0.033, z), Vector3(0.09, 0.025, 1.4), _ice)

	for side in [-1, 1]:
		_box(self, Vector3(side * 36, 0.7, 0), Vector3(0.38, 1.4, 66), _trim, true)
		_box(self, Vector3(0, 0.7, side * 33), Vector3(72, 1.4, 0.38), _trim, true)
		for offset in range(-30, 31, 6):
			_box(self, Vector3(side * 36, 0.9, offset), Vector3(0.56, 1.8, 0.56), _hull)
			_box(self, Vector3(offset, 0.9, side * 33), Vector3(0.56, 1.8, 0.56), _hull)

	_module(Vector3(-12, 0, -1), 11.0, "ЛАБОРАТОРИЯ")
	_module(Vector3(12, 0, 6), 9.0, "АНГАР")
	_module(Vector3(-23, 0, -13), 10.0, "ГЕНЕРАТОР")
	for crate in [Vector3(-6, 0, 4), Vector3(5, 0, -9), Vector3(7, 0, -9), Vector3(24, 0, 8), Vector3(-24, 0, 8), Vector3(25, 0, -15)]:
		_box(self, crate + Vector3(0, 0.42, 0), Vector3(1.65, 0.84, 1.3), _hull, true)
		for x in [-0.52, 0.52]:
			_box(self, crate + Vector3(x, 0.44, 0), Vector3(0.13, 0.9, 1.34), _trim)

	_build_tower(Vector3(0, 0, -25))
	_disc(self, EVACUATION + Vector3(0, 0.026, 0), 3.45, 0.055, _rubber)
	_pad_ring = _ring(self, EVACUATION + Vector3(0, 0.062, 0), 3.15, 0.11, _trim)
	for x in [-0.6, 0.6]:
		_box(self, EVACUATION + Vector3(x, 0.057, 0), Vector3(0.13, 0.02, 1.8), _ice)
	_box(self, EVACUATION + Vector3(0, 0.057, 0), Vector3(1.2, 0.02, 0.13), _ice)
	_pad_sign = _label(self, EVACUATION + Vector3(0, 2.45, 0), "ЗОНА ЭВАКУАЦИИ", Color("#d3edf7"), true)

	for index in BEACON_LOCATIONS.size():
		_build_beacon(BEACON_LOCATIONS[index], index + 1)


func _module(at: Vector3, width: float, title: String) -> void:
	_box(self, at + Vector3(0, 1.63, 0), Vector3(width, 3.26, 5.2), _hull, true)
	_box(self, at + Vector3(0, 3.27, 0), Vector3(width + 0.45, 0.35, 5.62), _trim)
	_box(self, at + Vector3(0, 3.49, 0), Vector3(width + 0.28, 0.12, 5.4), _snow)
	_box(self, at + Vector3(0, 0.22, 0), Vector3(width + 0.2, 0.43, 5.32), _rubber)
	_box(self, at + Vector3(0, 1.17, 2.62), Vector3(1.7, 2.3, 0.07), _rubber)
	_box(self, at + Vector3(0, 2.36, 2.69), Vector3(1.8, 0.08, 0.08), _standby)
	for x in [-0.31, 0.31]:
		for z in [-2.62, 2.62]:
			_box(self, at + Vector3(x * width, 1.96, z), Vector3(1.65, 0.7, 0.08), _rubber)
			_box(self, at + Vector3(x * width, 1.96, z + signf(z) * 0.05), Vector3(1.49, 0.53, 0.04), _glass)
	var sign_plate := _label(self, at + Vector3(0, 2.79, 2.65), title, Color("#dfedf6"))
	sign_plate.pixel_size = 0.0065


func _build_tower(at: Vector3) -> void:
	_box(self, at + Vector3(0, 0.55, 0), Vector3(4.4, 1.1, 4.4), _hull, true)
	for x in [-1.4, 1.4]:
		for z in [-1.4, 1.4]:
			_box(self, at + Vector3(x, 6.7, z), Vector3(0.22, 12, 0.22), _trim)
	for y in [2.4, 5.5, 8.6, 11.7]:
		_box(self, at + Vector3(0, y, 0), Vector3(3.2, 0.16, 3.2), _hull)
		for sign_value in [-1, 1]:
			var brace := _box(self, at + Vector3(0, y + 1.55, 1.4 * sign_value), Vector3(0.12, 4.2, 0.12), _trim)
			brace.rotation_degrees.z = sign_value * 42.0
	_disc(self, at + Vector3(0, 13.05, 0), 2.2, 0.6, _rubber)
	_ring(self, at + Vector3(0, 13.39, 0), 1.93, 0.15, _standby)
	_box(self, at + Vector3(0, 14.2, 0), Vector3(0.12, 2.1, 0.12), _trim)
	_disc(self, at + Vector3(0, 15.26, 0), 0.2, 0.25, _standby)


func _build_beacon(at: Vector3, number: int) -> void:
	var beacon := Beacon.new()
	beacon.location = at
	_disc(self, at + Vector3(0, 0.033, 0), 2.0, 0.065, _rubber)
	beacon.ring = _ring(self, at + Vector3(0, 0.076, 0), 1.78, 0.085, _standby)
	_box(self, at + Vector3(0, 0.18, 0), Vector3(0.86, 0.36, 0.86), _trim)
	_box(self, at + Vector3(0, 0.81, 0), Vector3(0.37, 1.55, 0.37), _hull, true)
	var lens := PrismMesh.new()
	lens.size = Vector3(0.48, 0.52, 0.48)
	beacon.lamp = _mesh(self, lens, at + Vector3(0, 1.92, 0), _standby)
	beacon.sign = _label(self, at + Vector3(0, 2.95, 0), "МАЯК %02d" % number, AMBER, true)
	_beacons.append(beacon)


func _box(parent: Node3D, at: Vector3, dimensions: Vector3, finish: Material, solid := false) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = dimensions
	var mesh := _mesh(parent, box, at, finish)
	if solid:
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dimensions
		collider.shape = shape
		body.add_child(collider)
		body.position = at
		parent.add_child(body)
	return mesh


func _disc(parent: Node3D, at: Vector3, radius: float, height: float, finish: Material) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.bottom_radius = radius
	cylinder.top_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 32
	cylinder.rings = 0
	return _mesh(parent, cylinder, at, finish)


func _ring(parent: Node3D, at: Vector3, radius: float, width: float, finish: Material) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - width
	torus.outer_radius = radius + width
	torus.rings = 36
	torus.ring_segments = 8
	return _mesh(parent, torus, at, finish)


func _mesh(parent: Node3D, geometry: Mesh, at: Vector3, finish: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = geometry
	instance.material_override = finish
	instance.position = at
	parent.add_child(instance)
	return instance


func _label(parent: Node3D, at: Vector3, title: String, tint: Color, billboard := false) -> Label3D:
	var plate := Label3D.new()
	plate.text = title
	plate.position = at
	plate.modulate = tint
	plate.outline_modulate = Color("#091c2b")
	plate.font_size = 38
	plate.outline_size = 12
	plate.pixel_size = 0.012
	if billboard:
		plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(plate)
	return plate


func _material(color: Color, emission := 0.0) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.roughness = 0.88
	if emission > 0.0:
		finish.emission_enabled = true
		finish.emission = color
		finish.emission_energy_multiplier = emission
	return finish
