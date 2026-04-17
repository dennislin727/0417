@tool
extends Node2D
## 單株田：`PlantAnim` 若已在檢查器編好含 `sprout`、`mature` 且各有至少 1 幀的 `SpriteFrames`，FarmGrid 只切動畫不覆寫；否則會用幼苗／成熟貼圖自動建立。
class_name FarmPlantSlot

@export var slot_order: int = 0

@onready var crop_anchor: Marker2D = $CropAnchor
@onready var squash_pivot: Node2D = $CropAnchor/SquashPivot
@onready var plant_anim: AnimatedSprite2D = $CropAnchor/SquashPivot/PlantAnim
@onready var interaction_area: Area2D = $InteractionArea
@onready var interaction_shape: CollisionShape2D = $InteractionArea/CollisionShape2D


func get_anchor_local_position() -> Vector2:
	if crop_anchor == null:
		return Vector2.ZERO
	return crop_anchor.position


func get_crop_squash_pivot() -> Node2D:
	return squash_pivot


func get_plant_anim() -> AnimatedSprite2D:
	return plant_anim


func contains_world_point(world_pos: Vector2) -> bool:
	if interaction_area == null or interaction_shape == null or interaction_shape.shape == null:
		return false
	var shape := interaction_shape.shape
	var inv: Transform2D = interaction_shape.global_transform.affine_inverse()
	var local_p: Vector2 = inv * world_pos
	if shape is CircleShape2D:
		var c: CircleShape2D = shape as CircleShape2D
		return local_p.length_squared() <= c.radius * c.radius
	if shape is RectangleShape2D:
		var r: RectangleShape2D = shape as RectangleShape2D
		var half := r.size * 0.5
		return absf(local_p.x) <= half.x and absf(local_p.y) <= half.y
	return false
