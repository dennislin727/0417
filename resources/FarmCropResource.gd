extends Resource
class_name FarmCropResource

@export var crop_id: String = ""
@export var display_name: String = ""
@export var seed_item_id: String = ""
@export var output_item_id: String = ""
@export var mature_texture: Texture2D
@export_multiline var mom_hint: String = ""

# 成長秒數：多個數字會加總為「從播種到可採收」的總成長時間（不含每格成熟延遲）。
@export var stage_durations_sec: PackedInt32Array = PackedInt32Array([300, 900, 1800])
@export var yield_min: int = 1
@export var yield_max: int = 2
