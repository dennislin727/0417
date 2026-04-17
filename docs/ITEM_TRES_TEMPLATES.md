# Item/Crop `.tres` Templates（可複製模板）

本文件提供可直接複製使用的 `.tres` 範本，搭配 `docs/ITEM_RESOURCE_SPEC.md` 使用。  
每個模板都附上「中文填寫提示」，可快速批量建檔。

---

## 1) 種子物品模板（`res://data/farm/<name>/seed_<name>.tres`）

```gdscript
[gd_resource type="Resource" script_class="ItemResource" load_steps=2 format=3]

[ext_resource type="Script" path="res://resources/ItemResource.gd" id="1"]

[resource]
script = ExtResource("1")
item_id = "seed_example"
display_name = "範例種子"
item_type = "seed"
short_desc = "可播種於家園農地。"
tags = PackedStringArray("seed")
```

中文填寫提示：
- `item_id`：固定用 `seed_<name>`。
- `item_type`：固定 `"seed"`。
- `tags`：至少含 `"seed"`，避免被分錯頁籤。

---

## 2) 成熟作物模板（`res://data/farm/<name>/<name>.tres`）

```gdscript
[gd_resource type="Resource" script_class="ItemResource" load_steps=2 format=3]

[ext_resource type="Script" path="res://resources/ItemResource.gd" id="1"]

[resource]
script = ExtResource("1")
item_id = "example_crop"
display_name = "範例作物"
item_type = "material"
short_desc = "可用於花店、甜點店或其他加工配方。"
tags = PackedStringArray("crop")
```

中文填寫提示：
- 成熟作物不是種子，`item_type` 不要填 `seed`。
- 建議加 `crop` 或 `flower` 等標籤方便未來篩選。

---

## 3) 頭飾/裝備道具模板（`res://data/items/headwear/item_<name>.tres`）

```gdscript
[gd_resource type="Resource" script_class="ItemResource" load_steps=2 format=3]

[ext_resource type="Script" path="res://resources/ItemResource.gd" id="1"]

[resource]
script = ExtResource("1")
item_id = "item_example_hat"
display_name = "範例頭飾"
rarity = "rare"
item_type = "material"
stack_limit = 99
short_desc = "可用於裝備或進化需求。"
tags = PackedStringArray("equip", "headwear")
```

中文填寫提示：
- 目前專案可用 `item_type = "material"` + `tags` 區分裝備用途。
- 若為唯一裝備，後續可再加不可堆疊規則（目前先沿用既有結構）。

---

## 4) 寵物精華模板（`res://data/pets/<pet_name>/pet_essence_<element>_001.tres`）

```gdscript
[gd_resource type="Resource" script_class="ItemResource" load_steps=2 format=3]

[ext_resource type="Script" path="res://resources/ItemResource.gd" id="1"]

[resource]
script = ExtResource("1")
item_id = "pet_essence_example_001"
display_name = "範例精華"
rarity = "essence"
item_type = "essence"
short_desc = "寵物養成與進化素材。"
tags = PackedStringArray("essence")
```

中文填寫提示：
- `item_type` 固定 `"essence"`。
- `tags` 固定至少 `"essence"`，便於 UI/特效判斷。

---

## 5) 一般加工品模板（`res://data/items/crafted_goods/<crafted_name>.tres`）

```gdscript
[gd_resource type="Resource" script_class="ItemResource" load_steps=2 format=3]

[ext_resource type="Script" path="res://resources/ItemResource.gd" id="1"]

[resource]
script = ExtResource("1")
item_id = "crafted_example"
display_name = "範例加工品"
rarity = "special"
item_type = "material"
short_desc = "由商店配方製作，可做後續進階用途。"
tags = PackedStringArray("crafted")
```

中文填寫提示：
- 加工品通常歸在一般道具；除非你要新增新類型，否則先用 `material`。
- `rarity` 可依體感調整（`common/rare/special`）。

---

## 6) 稀有戰鬥素材模板（`res://data/items/rare_materials/<rare_material>.tres`）

```gdscript
[gd_resource type="Resource" script_class="ItemResource" load_steps=2 format=3]

[ext_resource type="Script" path="res://resources/ItemResource.gd" id="1"]

[resource]
script = ExtResource("1")
item_id = "rainbow_silk"
display_name = "彩虹蠶絲"
rarity = "rare"
item_type = "material"
source_stages = PackedStringArray("stage_x_y")
short_desc = "由特定怪物低機率掉落的稀有素材，可用於頭飾與靈藥配方。"
tags = PackedStringArray("rare_drop", "monster_drop", "craft_material")
```

中文填寫提示：
- 這類素材**不是種子**，不經農地，直接由戰鬥掉落進入「一般道具」。
- 建議固定加 `rare_drop`、`monster_drop` 等 tag，方便後續掉落表與 UI 篩選。
- `source_stages` 建議填掉落來源關卡，方便除錯與平衡調整。

---

## 7) 作物規則模板（`res://data/farm/crop_<name>.tres`）

```gdscript
[gd_resource type="Resource" script_class="FarmCropResource" load_steps=2 format=3]

[ext_resource type="Script" path="res://resources/FarmCropResource.gd" id="1"]

[resource]
script = ExtResource("1")
crop_id = "crop_example"
display_name = "範例作物"
seed_item_id = "seed_example"
output_item_id = "example_crop"
mom_hint = "這批作物很好照顧，記得晚點回來採收。"
stage_durations_sec = PackedInt32Array(60, 180, 360)
yield_min = 1
yield_max = 2
```

中文填寫提示：
- `seed_item_id` 一定要對應 `data/items/seed_*.tres`。
- `output_item_id` 一定要對應 `data/items/*.tres` 的成熟作物。
- 這份是農地規則，不是背包物品。

---

## 8) 最小建檔流程（建議）

1. 先建 `seed_<name>.tres`（種子）。  
2. 再建 `<name>.tres`（成熟作物）。  
3. 最後建 `crop_<name>.tres`，串上 `seed_item_id` 與 `output_item_id`。  
4. 若有配方，再補 `data/recipes/*.tres` 並確認 `item_id` 全部存在。  

---

## 9) 常見錯誤快速排查

- 種子跑去一般道具：檢查是否 `item_type != "seed"` 或缺 `seed` tag。  
- 採收物不顯示：檢查 `output_item_id` 對應的 `data/items/<id>.tres` 是否存在。  
- 配方材料顯示 ID：檢查該 `item_id` 是否缺 `display_name`。  
- 關卡掉落正常但倉庫不見：檢查是否缺 `data/items/<item_id>.tres`。  

