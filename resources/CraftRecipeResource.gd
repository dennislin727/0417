extends Resource
class_name CraftRecipeResource

@export var recipe_id: String = ""
@export var display_name: String = ""
@export_enum("dessert", "flower", "blacksmith") var shop_type: String = "dessert"

# [{ "item_id": "ice_flower", "amount": 2 }]
@export var input_items: Array[Dictionary] = []
# [{ "item_id": "sweet_potion", "amount": 1 }]
@export var output_items: Array[Dictionary] = []

# 首次拿到指定素材時可解鎖配方（尤其鐵匠）
@export var unlock_item_ids: PackedStringArray = []
