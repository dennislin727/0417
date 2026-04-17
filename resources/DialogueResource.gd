extends Resource
class_name DialogueResource

@export var dialogue_id: String = ""
@export var speaker: String = ""
@export var lines: PackedStringArray = []

# 例：
# {
#   "type": "npc_unlock",
#   "npc_id": "flower_shop_owner",
#   "requires_stage_clear": "chapter_1_stage_3"
# }
@export var trigger_condition: Dictionary = {}

@export var next_dialogue_id: String = ""
@export var skippable: bool = true
