extends Resource
class_name ItemResource

@export var item_id: String = ""
@export var display_name: String = ""
@export_enum("common", "rare", "special", "essence") var rarity: String = "common"

# 關卡來源（stage_id），由 StageResource 與內容資料維護。
@export var source_stages: PackedStringArray = []

@export var usable_in_battle: bool = false
@export var item_type: String = "material"
@export var stack_limit: int = 9999
@export_multiline var short_desc: String = ""

# 供甜點店/花店/鐵匠等系統判斷用途，僅資料標記。
@export var tags: PackedStringArray = []
