extends Resource
class_name SkillFxProceduralTemplate

enum Kind {
	WARNING_CIRCLE,
	WARNING_LINE,
	FISSURE,
	FAN_WAVE,
	SMOKE,
	FIRE,
	RAIN,
}

@export var template_id: String = "smoke"
@export var fx_kind: Kind = Kind.SMOKE
@export var duration_sec: float = 0.45
@export var size_px: float = 72.0
@export var width_px: float = 4.0
@export var length_px: float = 120.0
@export var angle_deg: float = 72.0
@export var particle_count: int = 28
@export var particle_size_px: float = 3.0
@export var drift_speed: float = 42.0
@export var motion_jitter: float = 10.0
@export var color_primary: Color = Color(1, 0.35, 0.2, 0.5)
@export var color_secondary: Color = Color(1, 0.75, 0.45, 0.82)
@export var fade_in_sec: float = 0.1
@export var fade_out_sec: float = 0.16
@export var loop: bool = false
@export var pixel_snap: bool = false
