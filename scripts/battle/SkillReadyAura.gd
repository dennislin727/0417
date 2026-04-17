@tool
extends Node2D
class_name SkillReadyAura

@export var ring_radius: float = 26.0
@export var ring_width: float = 3.0
@export var pulse_amplitude: float = 0.12
@export var pulse_speed_hz: float = 2.2
@export var base_color: Color = Color(0.65, 0.95, 1.0, 0.82)
@export var glow_color: Color = Color(1.0, 1.0, 1.0, 0.95)
@export var y_offset: float = 8.0
## 直接在 Inspector 拖貼圖；空值時 fallback 為程式繪製圓環。
var _aura_texture: Texture2D
@export var aura_texture: Texture2D:
	get:
		return _aura_texture
	set(value):
		_aura_texture = value
		_apply_aura_texture()
@export var aura_texture_scale: Vector2 = Vector2(1.0, 1.0)

var _time_sec: float = 0.0
var _sprite: Sprite2D


func _ready() -> void:
	position = Vector2(0.0, y_offset)
	visible = Engine.is_editor_hint()
	z_index = -1
	_ensure_sprite()
	_apply_aura_texture()
	set_process(false)


func set_active(active: bool) -> void:
	visible = active
	set_process(active)
	if not active:
		scale = Vector2.ONE
		_time_sec = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_time_sec += delta
	var pulse := 1.0 + sin(_time_sec * TAU * pulse_speed_hz) * pulse_amplitude
	scale = Vector2(pulse, pulse)
	if _sprite == null or _sprite.texture == null:
		queue_redraw()


func _draw() -> void:
	if _sprite != null and _sprite.texture != null:
		return
	draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, 40, base_color, ring_width, true)
	draw_arc(Vector2.ZERO, ring_radius * 0.72, 0.0, TAU, 32, glow_color, maxf(ring_width - 1.0, 1.0), true)


func _ensure_sprite() -> void:
	if _sprite != null:
		return
	var n: Node = get_node_or_null("AuraSprite")
	if n is Sprite2D:
		_sprite = n as Sprite2D
	else:
		_sprite = Sprite2D.new()
		_sprite.name = "AuraSprite"
		add_child(_sprite)
		_sprite.z_index = -1
		_sprite.z_as_relative = true
	_sprite.visible = false
	_sprite.centered = true


func _apply_aura_texture() -> void:
	if _sprite == null:
		return
	if _aura_texture == null:
		_sprite.texture = null
		_sprite.visible = false
		queue_redraw()
		return
	_sprite.texture = _aura_texture
	_sprite.scale = aura_texture_scale
	_sprite.visible = true
