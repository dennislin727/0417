@tool
extends Node2D
class_name FarmPlotSlot

@export var slot_order: int = 0

@onready var crop_anchor: Marker2D = $CropAnchor
@onready var interaction_area: Area2D = $InteractionArea
@onready var interaction_shape: CollisionShape2D = $InteractionArea/CollisionShape2D


func get_anchor_local_position() -> Vector2:
	if crop_anchor == null:
		return Vector2.ZERO
	return crop_anchor.position
