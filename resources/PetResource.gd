extends Resource
class_name PetResource

@export var pet_id: String = ""
@export var display_name: String = ""
@export_enum("fire", "water", "wood") var attribute: String = "fire"
@export_enum("impulsive", "steady", "timid", "glutton", "stubborn") var personality: String = "steady"

## 物種族群（同族共用精華，例如蝙蝠族 "bat"、松鼠族 "squirrel"、翡翠蟲族 "bug"）。
@export var species: String = ""
## 稀有度（進化程度）：base 未進化、evolved_1 一般一階、evolved_2 一般二階、special 特殊進化。
@export_enum("base", "evolved_1", "evolved_2", "special") var rarity: String = "base"

# 所有數值走資料，避免戰鬥程式硬編碼。
@export var base_stats: Dictionary = {
	"hp": 0,
	"atk": 0,
	"def": 0,
	"speed": 0,
	"crit_rate": 0.0,
	"crit_damage": 1.5
}

@export var normal_attack: Dictionary = {
	"id": "",
	"name": "",
	"range_type": "melee",
	"speed_profile": "standard",
	"priority": "medium",
	"coefficient": 1.0
}

@export var skill_active: Dictionary = {
	"skill_id": "",
	"name": "",
	"description": "",
	"cooldown_sec": 0.0,
	"damage_multiplier": 1.0,
	"targeting": "single",
	"tags": [],
	"debuff": {
		"type": "",
		"duration_sec": 0.0
	}
}

@export var skill_passive: Dictionary = {
	"skill_id": "",
	"name": "",
	"description": "",
	"tags": []
}

@export var evolution_id: String = ""
@export var evolution_branch_ids: PackedStringArray = []
@export var is_final_form: bool = false

## 升星消耗的精華道具 `item_id`（同敘事線多形態可共用，例如蝙蝠線 `pet_essence_bat_001`）。空字串時由程式依舊規則 fallback。
@export var star_essence_item_id: String = ""

## 戰鬥擊敗後的掉落物表。金幣不在此處，由關卡資料設定。
## 每個條目格式：{ "item_id": String, "weight": int, "quantity_min": int, "quantity_max": int }
@export var drop_table: Array = []

@export_file("*.tres") var sprite_frames_path: String = ""
## 家園展示格等 UI 點擊時可播的短叫聲（可選）。留空或檔案不存在時改用一般點擊音效。
@export_file() var ui_cry_sound_path: String = ""
@export var animation_profile: Dictionary = {
	"idle_frames": 4,
	"attack_frames": 6,
	"hit_frames": 3,
	"special_frames": 5,
	"death_frames": 6,
	"fps": 10
}
