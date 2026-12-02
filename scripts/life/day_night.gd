class_name DayNight
extends Node3D
## Sun/sky cycle driven by the system clock, so all players see roughly the same time of day.

@export var day_length_sec := 1200.0   # 20 real minutes per day

var _sun: DirectionalLight3D
var _env: Environment
var _sky: ProceduralSkyMaterial


func _ready() -> void:
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 140.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(_sun)

	_sky = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = _sky
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.fog_enabled = true
	_env.fog_density = 0.0015
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_process(0.0)


func _process(_delta: float) -> void:
	var t: float = fposmod(Time.get_unix_time_from_system(), day_length_sec) / day_length_sec
	var elev := (t - 0.25) * TAU          # 0.25 = sunrise, 0.5 = noon, 0.75 = sunset
	var s := sin(elev)
	_sun.rotation = Vector3(-elev, deg_to_rad(35.0), 0.0)
	_sun.light_energy = clampf(s * 1.8, 0.0, 1.3)
	_sun.visible = _sun.light_energy > 0.02
	_sun.light_color = Color(1.0, 0.62, 0.4).lerp(Color(1.0, 0.97, 0.9), smoothstep(0.0, 0.4, s))

	var k := smoothstep(-0.1, 0.25, s)
	var horizon := Color(0.03, 0.04, 0.09).lerp(Color(0.65, 0.78, 0.92), k)
	var glow := clampf(1.0 - absf(s) / 0.25, 0.0, 1.0) * 0.6
	horizon = horizon.lerp(Color(0.95, 0.55, 0.3), glow)
	_sky.sky_top_color = Color(0.01, 0.02, 0.06).lerp(Color(0.25, 0.5, 0.9), k)
	_sky.sky_horizon_color = horizon
	_sky.ground_horizon_color = horizon
	_sky.ground_bottom_color = Color(0.02, 0.02, 0.03).lerp(Color(0.25, 0.25, 0.27), k)
	_env.ambient_light_energy = lerpf(0.25, 1.0, k)
	_env.fog_light_color = horizon
