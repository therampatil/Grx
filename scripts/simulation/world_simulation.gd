class_name WorldSimulation
extends Node
## Manages continuous 24-hour world clock, day/night lighting curves,
## dynamic weather state transitions (CLEAR, OVERCAST, RAIN, FOG),
## wind speed modulation, and 3D rain particle updates.

enum Weather { CLEAR, OVERCAST, RAIN, FOG }

signal time_period_changed(period_name: String)
signal weather_changed(new_weather: Weather)

@export var start_hour: float = 10.5
@export_range(0.0, 60.0, 0.5) var game_minutes_per_real_second: float = 1.0
@export_range(10.0, 360.0, 5.0) var weather_change_interval_game_minutes: float = 90.0
@export var lock_weather: bool = false

var time_of_day_hours: float = 10.5
var day_count: int = 1
var current_weather: Weather = Weather.CLEAR

var rain_intensity: float = 0.0
var rain_wetness: float = 0.0
var fog_density: float = 0.0
var wind_strength: float = 1.0

var sun_tint: Color = Color.WHITE
var ambient_brightness: float = 1.0
var night_emissive_strength: float = 0.0
var fog_color: Color = Color(0.68, 0.74, 0.82)

var _weather_timer_game_min: float = 0.0
var _last_period: String = ""
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	set_time_hours(start_hour)
	set_weather(Weather.CLEAR, true)


func step_simulation(delta: float) -> void:
	var game_min_delta := delta * maxf(game_minutes_per_real_second, 0.0)
	if game_min_delta > 0.0:
		time_of_day_hours += game_min_delta / 60.0
		if time_of_day_hours >= 24.0:
			day_count += int(floor(time_of_day_hours / 24.0))
			time_of_day_hours = fmod(time_of_day_hours, 24.0)
		var period := day_period_name()
		if period != _last_period:
			_last_period = period
			time_period_changed.emit(period)

		if not lock_weather:
			_weather_timer_game_min += game_min_delta
			if _weather_timer_game_min >= weather_change_interval_game_minutes:
				_weather_timer_game_min = 0.0
				_advance_weather_markov()

	_update_lighting_curve()
	_update_weather_envelopes(delta)


func set_time_hours(hours: float) -> void:
	time_of_day_hours = wrapf(hours, 0.0, 24.0)
	_last_period = day_period_name()
	_update_lighting_curve()


func set_weather(w: Weather, instant: bool = false) -> void:
	var changed := (current_weather != w)
	current_weather = w
	if instant:
		rain_intensity = 1.0 if w == Weather.RAIN else 0.0
		rain_wetness = 0.9 if w == Weather.RAIN else (0.15 if w == Weather.OVERCAST else 0.0)
		fog_density = 0.65 if w == Weather.FOG else (0.28 if w == Weather.RAIN else (0.12 if w == Weather.OVERCAST else 0.0))
		wind_strength = 1.65 if w == Weather.RAIN else (1.25 if w == Weather.OVERCAST else 1.0)
	if changed:
		weather_changed.emit(current_weather)


func formatted_time() -> String:
	var total_mins := int(floor(time_of_day_hours * 60.0)) % (24 * 60)
	var h24 := total_mins / 60
	var m := total_mins % 60
	var ampm := "AM" if h24 < 12 else "PM"
	var h12 := h24 % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, m, ampm]


func day_period_name() -> String:
	var h := time_of_day_hours
	if h < 5.0 or h >= 21.0:
		return "Night"
	if h < 7.5:
		return "Dawn"
	if h < 12.0:
		return "Morning"
	if h < 16.5:
		return "Afternoon"
	if h < 19.0:
		return "Golden Hour"
	return "Dusk"


func weather_name() -> String:
	match current_weather:
		Weather.CLEAR:
			return "Clear"
		Weather.OVERCAST:
			return "Overcast"
		Weather.RAIN:
			return "Rain"
		Weather.FOG:
			return "Fog"
	return "Clear"


func is_night() -> bool:
	return time_of_day_hours >= 19.0 or time_of_day_hours < 6.0


func get_sprite_ambient_modulate(is_indoor: bool) -> Color:
	if is_indoor:
		return Color(0.98, 0.94, 0.88, 1.0)
	var base_b := clampf(ambient_brightness * 0.85 + 0.25, 0.45, 1.0)
	var tint := sun_tint.lerp(Color.WHITE, 0.35)
	return Color(tint.r * base_b, tint.g * base_b, tint.b * base_b, 1.0)


func apply_to_sphere_material(mat: ShaderMaterial, is_indoor: bool) -> void:
	if mat == null:
		return
	if is_indoor:
		mat.set_shader_parameter("sun_tint", Vector3(1.0, 0.96, 0.90))
		mat.set_shader_parameter("ambient_brightness", maxf(ambient_brightness, 0.82))
		mat.set_shader_parameter("night_emissive_strength", maxf(night_emissive_strength, 0.85))
		mat.set_shader_parameter("rain_wetness", 0.0)
		mat.set_shader_parameter("fog_density", 0.0)
		mat.set_shader_parameter("fog_color", Vector3(fog_color.r, fog_color.g, fog_color.b))
	else:
		mat.set_shader_parameter("sun_tint", Vector3(sun_tint.r, sun_tint.g, sun_tint.b))
		mat.set_shader_parameter("ambient_brightness", ambient_brightness)
		mat.set_shader_parameter("night_emissive_strength", night_emissive_strength)
		mat.set_shader_parameter("rain_wetness", rain_wetness)
		mat.set_shader_parameter("fog_density", fog_density)
		mat.set_shader_parameter("fog_color", Vector3(fog_color.r, fog_color.g, fog_color.b))


func update_weather_particles(particles: GPUParticles3D, camera: Camera3D, is_indoor: bool) -> void:
	if particles == null:
		return
	var active := (not is_indoor) and (rain_intensity > 0.08)
	particles.emitting = active
	particles.visible = active
	if active and camera != null:
		particles.global_position = camera.global_position + Vector3(0.0, 2.5, 0.0)


func _advance_weather_markov() -> void:
	var roll := _rng.randf()
	match current_weather:
		Weather.CLEAR:
			if roll < 0.65:
				set_weather(Weather.CLEAR)
			elif roll < 0.85:
				set_weather(Weather.OVERCAST)
			else:
				set_weather(Weather.FOG)
		Weather.OVERCAST:
			if roll < 0.35:
				set_weather(Weather.CLEAR)
			elif roll < 0.72:
				set_weather(Weather.RAIN)
			else:
				set_weather(Weather.FOG)
		Weather.RAIN:
			if roll < 0.45:
				set_weather(Weather.RAIN)
			elif roll < 0.85:
				set_weather(Weather.OVERCAST)
			else:
				set_weather(Weather.CLEAR)
		Weather.FOG:
			if roll < 0.50:
				set_weather(Weather.CLEAR)
			else:
				set_weather(Weather.OVERCAST)


func _update_lighting_curve() -> void:
	var h := time_of_day_hours
	var w_dim := 1.0 - (rain_intensity * 0.22 + fog_density * 0.14)
	if h < 5.0 or h >= 21.0:
		# Deep Night
		sun_tint = Color(0.54, 0.66, 0.94)
		ambient_brightness = 0.34 * w_dim
		night_emissive_strength = 1.0
		fog_color = Color(0.14, 0.18, 0.28)
	elif h < 7.0:
		# Dawn transition (5..7)
		var t := (h - 5.0) / 2.0
		sun_tint = Color(0.54, 0.66, 0.94).lerp(Color(1.0, 0.82, 0.68), t)
		ambient_brightness = lerpf(0.34, 0.88, t) * w_dim
		night_emissive_strength = lerpf(1.0, 0.15, t)
		fog_color = Color(0.14, 0.18, 0.28).lerp(Color(0.76, 0.74, 0.78), t)
	elif h < 16.5:
		# Crisp Day (7..16:30)
		var noon_tint := Color(1.0, 0.99, 0.96)
		if current_weather == Weather.OVERCAST or current_weather == Weather.RAIN:
			noon_tint = Color(0.84, 0.88, 0.94)
		sun_tint = noon_tint
		ambient_brightness = 1.0 * w_dim
		night_emissive_strength = 0.0
		fog_color = Color(0.70, 0.76, 0.84)
	elif h < 19.0:
		# Golden Hour -> Sunset (16:30..19:00)
		var t := (h - 16.5) / 2.5
		sun_tint = Color(1.0, 0.98, 0.94).lerp(Color(1.0, 0.64, 0.42), minf(t * 1.4, 1.0))
		ambient_brightness = lerpf(1.0, 0.64, t) * w_dim
		night_emissive_strength = lerpf(0.0, 0.75, t)
		fog_color = Color(0.78, 0.66, 0.60)
	else:
		# Dusk -> Night (19:00..21:00)
		var t := (h - 19.0) / 2.0
		sun_tint = Color(1.0, 0.64, 0.42).lerp(Color(0.54, 0.66, 0.94), t)
		ambient_brightness = lerpf(0.64, 0.34, t) * w_dim
		night_emissive_strength = lerpf(0.75, 1.0, t)
		fog_color = Color(0.78, 0.66, 0.60).lerp(Color(0.14, 0.18, 0.28), t)


func _update_weather_envelopes(delta: float) -> void:
	var target_rain := 1.0 if current_weather == Weather.RAIN else 0.0
	var target_wet := 0.95 if current_weather == Weather.RAIN else (0.15 if current_weather == Weather.OVERCAST else 0.0)
	var target_fog := 0.68 if current_weather == Weather.FOG else (0.30 if current_weather == Weather.RAIN else (0.14 if current_weather == Weather.OVERCAST else 0.0))
	var target_wind := 1.75 if current_weather == Weather.RAIN else (1.25 if current_weather == Weather.OVERCAST else 1.0)

	var rate := clampf(delta * 0.45, 0.0, 1.0)
	rain_intensity = lerpf(rain_intensity, target_rain, rate)
	rain_wetness = lerpf(rain_wetness, target_wet, rate * 0.5)
	fog_density = lerpf(fog_density, target_fog, rate)
	wind_strength = lerpf(wind_strength, target_wind, rate)
