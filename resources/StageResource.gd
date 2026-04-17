extends Resource
class_name StageResource

@export var stage_id: String = ""
@export var stage_name: String = ""
@export var chapter: int = 1

# 一關三波（可擴充），每波資料格式由內容層維護：
# { "wave_index": 1, "monsters": [{"monster_id": "m_001", "count": 2}] }
@export var waves: Array[Dictionary] = []

@export var weather_mode: String = "random_weighted"
@export_enum("sunny", "rainy", "night", "foggy", "none") var fixed_weather: String = "none"
@export var weather_weights: Dictionary = {
	"sunny": 35,
	"rainy": 35,
	"night": 15,
	"foggy": 15
}

# 掉落表建議格式：
# { "item_id": "ice_flower", "chance": 0.5, "min": 1, "max": 2, "rarity": "common" }
@export var drop_table: Array[Dictionary] = []

@export_file("*.png", "*.jpg", "*.webp", "*.tres") var background_path: String = ""
@export var stamina_cost: int = 3
@export var sweep_unlocked_by_three_star: bool = true
@export var clear_star_on_clear: int = 3

## 通關結算：本關「寵物戰鬥經驗」池總量（依 §9.8 分配給未滿級之出戰寵物）
@export var pet_battle_exp_total: int = 60
## 通關結算：帳號經驗（與寵物池獨立；全滿級寵物時仍會發放）
@export var account_exp_on_clear: int = 12
