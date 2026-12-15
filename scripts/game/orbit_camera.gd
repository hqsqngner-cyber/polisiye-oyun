## Diorama kamerası: sahnenin etrafında döner ve yakınlaşır.
## Tek parmak sürükleme döndürür, iki parmak kıstırma (pinch) yakınlaştırır; +/- düğmeleri de vardır.
extends Camera3D

@export var target := Vector3(0.0, 0.6, -1.8)
@export var yaw := 0.0
@export var pitch := 38.0
@export var distance := 13.0
@export var min_distance := 5.0
@export var max_distance := 20.0
@export var min_pitch := 12.0
@export var max_pitch := 75.0
@export var degrees_per_pixel := 0.25


func _ready() -> void:
	_apply()


func rotate_by(pixel_delta: Vector2) -> void:
	yaw -= pixel_delta.x * degrees_per_pixel
	pitch = clampf(pitch + pixel_delta.y * degrees_per_pixel, min_pitch, max_pitch)
	_apply()


func zoom_by(amount: float) -> void:
	distance = clampf(distance + amount, min_distance, max_distance)
	_apply()


func _apply() -> void:
	var p := deg_to_rad(pitch)
	var y := deg_to_rad(yaw)
	var offset := Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * distance
	position = target + offset
	look_at(target, Vector3.UP)
