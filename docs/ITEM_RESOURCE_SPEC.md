# Item Resource Spec（物品資源規格）

本文件定義 `res://data/items/` 與 `res://data/farm/` 的責任邊界、命名規範、欄位規範與分頁顯示規則。  
目的：避免重複建檔、避免掉落/配方有 `item_id` 但背包無法顯示。

---

## 1) 資料夾責任劃分

| 路徑 | 放什麼 | 主要用途 | 中文附註 |
|---|---|---|---|
| `res://data/items/` | 非農作物三件組的道具（頭飾、稀有素材、礦石、加工品等） | 顯示名稱、分類、標籤、堆疊上限、描述 | **全域道具資料庫**；建議再分 `rare_materials` / `headwear` / `tops` / `crafted_goods` 子資料夾 |
| `res://data/pets/` | 寵物資源與寵物精華道具（依寵物名稱分資料夾） | 角色資料 + 精華資料管理 | 例如 `res://data/pets/fire/pet_essence_fire_001.tres` |
| `res://data/farm/` | 可種植作物規則與作物分組資料夾（每個作物一個資料夾，內含 seed / output / crop 三件組） | 農地播種/生長/採收行為 | **農業資料主目錄**；建議作物相關資源集中放在各自子資料夾 |

---

## 2) 倉庫分頁規則（目前採用）

| 分頁 | 收納條件 | 不應出現 | 中文附註 |
|---|---|---|---|
| `持有種子` | `is_seed = true` 的物品 | 成熟作物、頭飾、精華、礦石、加工品 | 玩家在此只做「選種」決策，避免干擾 |
| `一般道具` | 非種子物品 | 種子 | 所有可進一步使用/加工的道具集中於此 |

補充：
- 種子不顯示在一般道具。
- 成熟作物不回流到種子分頁。

---

## 3) 作物三件組模型（標準）

每一個可種植作物，建議固定建立三份資源：

| 類型 | 檔名範例 | 關鍵 ID | 中文附註 |
|---|---|---|---|
| 作物規則 | `crop_honey_bloom.tres` | `crop_id = "crop_honey_bloom"` | 給農地系統讀的規則 |
| 種子物品 | `seed_honey_bloom.tres` | `item_id = "seed_honey_bloom"` | 進入「持有種子」分頁 |
| 採收物品 | `honey_bloom.tres` | `item_id = "honey_bloom"` | 進入「一般道具」分頁，可做配方材料 |

`crop_*.tres` 需滿足：
- `seed_item_id = "seed_<name>"`
- `output_item_id = "<name>"`

---

## 4) `ItemResource` 欄位規範

腳本：`res://resources/ItemResource.gd`

| 欄位 | 型別 | 建議值/規則 | 中文附註 |
|---|---|---|---|
| `item_id` | `String` | 必填，唯一，snake_case | 全系統主鍵，掉落/配方/背包都靠它 |
| `display_name` | `String` | 必填，UI 顯示用 | 玩家看到的名稱 |
| `rarity` | `String(enum)` | `common / rare / special / essence` | 稀有度呈現與篩選依據 |
| `source_stages` | `PackedStringArray` | 可空，填可掉落關卡 | 資料註記用途，方便追來源 |
| `usable_in_battle` | `bool` | 預設 `false` | 戰鬥可用道具預留欄位 |
| `item_type` | `String` | `seed` 或 `material` 或 `essence` 等 | 物品大分類（邏輯與顯示會參考） |
| `stack_limit` | `int` | 常見素材建議 `9999` 或 `99` | 單格堆疊上限 |
| `short_desc` | `String` | 建議填寫 | UI 簡述，減少純 ID 顯示 |
| `tags` | `PackedStringArray` | 可多標籤：`seed`、`crop`、`flower`、`equip`、`essence` | 跨系統用途標記（商店、分類、特殊判斷） |

### 4.1 物品類型建議（實務）

| 物品類別 | `item_type` | 必要 tags | 中文附註 |
|---|---|---|---|
| 種子 | `seed` | `["seed"]` | 只進「持有種子」 |
| 成熟作物/一般素材 | `material` | 例：`["crop"]`、`["flower"]` | 進「一般道具」，可配方消耗 |
| 稀有戰鬥素材 | `material` | 例：`["rare_drop"]`、`["monster_drop"]` | 不經種植，低機率戰鬥掉落，進「一般道具」 |
| 頭飾/裝備素材 | `material` | 例：`["equip"]`、`["headwear"]` | 本專案暫以 material + tag 區分 |
| 寵物精華 | `essence` | `["essence"]` | 進「一般道具」，供進化/培養系統 |
| 加工品（靈藥等） | `material` 或 `special` 稀有度 | 例：`["crafted"]` | 進「一般道具」 |

---

## 5) `FarmCropResource` 欄位規範

腳本：`res://resources/FarmCropResource.gd`

| 欄位 | 型別 | 規範 | 中文附註 |
|---|---|---|---|
| `crop_id` | `String` | 必填、唯一、`crop_<name>` | 作物規則 ID |
| `display_name` | `String` | 建議與採收物名稱一致或易辨識 | 農地 UI 顯示名 |
| `seed_item_id` | `String` | 必填，需對應 `data/farm/<name>/seed_<name>.tres` | 播種消耗品 |
| `output_item_id` | `String` | 必填，需對應 `data/farm/<name>/<name>.tres` | 採收產物 |
| `mature_texture` | `Texture2D` | 可空（視美術資源） | 成熟狀態圖像 |
| `mom_hint` | `String` | 可填 | 家園引導文案 |
| `stage_durations_sec` | `PackedInt32Array` | 至少 1 段秒數 | 生長時間配置 |
| `yield_min` / `yield_max` | `int` | `min <= max` | 產量區間（可用於擴充掉落） |

---

## 6) 來源與流向（你定義的遊戲規則）

| 來源 | 進入背包的物品 | 進入分頁 | 中文附註 |
|---|---|---|---|
| 戰鬥 / 掃蕩掉落 | 可為種子、成熟素材、稀有素材（依 stage/drop 設定） | 種子 -> `持有種子`；其他 -> `一般道具` | 掉落只看 `item_id`，是否種子由 item 資料判斷；稀有素材建議用 `rare_drop` tag |
| 花店/商店取得 | 多為種子或加工品 | 同上 | 若花店賣/換種子，應直接進 `持有種子` |
| 農地採收 | 成熟作物（`output_item_id`） | `一般道具` | 採收產物不回流種子分頁 |
| 配方製作（花店/甜點店/鐵匠） | 加工品、頭飾等 | `一般道具` | 供後續系統再消耗 |

---

## 7) 合成用途與系統流向（核心口徑）

| 類型 | 主要來源 | 主要流向 | 中文附註 |
|---|---|---|---|
| 精華 | 怪物掉落 | 寵物頁（一般進化／升星） | 精華只服務寵物養成，不進種植流程 |
| 種子（一般素材） | 戰鬥掉落、花店取得 | 家園播種 -> 產出成熟作物 | 種子是農業入口，僅顯示在「持有種子」 |
| 成熟作物 | 家園採收 | 鐵匠或甜點鋪 + 金幣 -> 合成道具 | 成熟作物屬一般道具，可作配方材料 |
| 稀有素材 | 戰鬥低機率掉落 | 鐵匠或甜點鋪 + 金幣 -> 合成道具 | 不經農地，直接作高階合成材料 |
| 合成道具（頭飾） | 鐵匠合成 | 紙娃娃裝扮、特殊進化道具 | 可同時具備 `equip` / `evolution_material` 等標籤 |
| 合成道具（靈藥） | 甜點鋪合成 | 進關前使用，該場戰鬥全員能力提升 | 屬戰前 consumable 類語意（可用 tag 標記） |
| 金幣 | 戰鬥/系統發放 | 商店與合成費用 | 顯示於頂部貨幣欄位，不進倉庫道具格 |

---

## 8) 建檔前檢查清單（Checklist）

- [ ] 新增的每個 `item_id` 都有 `res://data/items/<item_id>.tres`
- [ ] 每個 `crop_*.tres` 的 `seed_item_id` 與 `output_item_id` 都能在 `items` 找到
- [ ] 種子物品皆設定：`item_type = "seed"` 且 `tags` 含 `"seed"`
- [ ] 成熟作物/加工品/頭飾/精華皆非 seed（避免被分到持有種子）
- [ ] 稀有戰鬥素材建議加上 `rare_drop` 或 `monster_drop` tag
- [ ] `display_name` 與 `short_desc` 已填（避免 UI 顯示原始 ID）
- [ ] 配方 `input_items/output_items` 內所有 `item_id` 均有對應資源

---

## 9) 命名建議（簡版）

- 種子：`seed_<name>`（例：`seed_ice_flower`）
- 成熟作物：`<name>`（例：`ice_flower`）
- 作物規則：`crop_<name>`（例：`crop_ice_flower`）
- 裝備/頭飾：`item_<name>`（例：`item_crown`）
- 寵物精華：`pet_essence_<element>_<tier>`

> 中文附註：固定前綴可降低跨系統誤用（例如把 `crop_` 當 `item_id`）。

---

## 10) 待你確認的可選強化

1. 是否將「一般道具」再細分子分類（素材/裝備/精華）只做 UI 篩選，不改背包結構。  
2. 是否建立 `tools` 檢查腳本，自動掃描 `stage/recipe/crop` 引用到的 `item_id` 是否缺檔。  
3. 是否將種子判斷統一為 `item_type == "seed"`（目前已以 `is_seed` 為入口，資料端仍建議保持一致）。

