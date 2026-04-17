# SubViewport × `/root` CanvasLayer 繪製／輸入契約

> **維護對象**：在 `MainShell` 五分頁殼底下新增「全螢幕」效果、對話、暗角、轉場、教學箭頭時，必須先對照本檔。  
> **上位規格**：版面與玩法數值以 `DESIGN_BIBLE.md` 為準；本檔描述 **工程現況** 與 **可維護約束**。若產品要改「只蓋內容區」，屬刻意變更，須同步改程式並更新本檔。

---

## 1. 執行時結構（誰在哪棵子樹）

| 區塊 | 節點／腳本 | 父節點 | 說明 |
|------|------------|--------|------|
| 主殼（頂欄、分頁內容槽、底欄） | `scenes/MainShell.tscn`、`scripts/ui/MainShell.gd` | 目前場景根（一般為視窗根 `Viewport` 的子樹） | 一般 **Control**，預設在 **CanvasLayer 0**（未掛 `CanvasLayer` 時）。 |
| 分頁世界 | `MainShell.tscn` 內 **固定** `TabSubViewportContainer` → `TabSubViewport`（`360×640`）；`_push_scene()` 僅 `free()` 舊子場景後掛入新分頁 | `%ContentHost`（`MarginContainer`） | **遊戲世界／分頁 UI** 在 **SubViewport 內** 座標系；與 `/root` 上 Autoload **不同子樹**。 |
| 全域服務＋覆蓋 UI | 多數 Autoload（例：`NpcDialoguePresenter`、`StaminaToastLayer`） | `/root` 下與主殼 **同層** 的兄弟節點 | 使用 **`CanvasLayer`** 時，繪製與輸入相對於 **整個應用視窗**，**不是** SubViewport 內的 360×640 區域。 |

**判斷口訣**：改動前先答一題——**目標畫面要在 SubViewport 內，還是 root 視窗上？** 再決定父節點與 `CanvasLayer.layer`。

**NPC 與全屏對話同框（補遺）**：玩家看見的**大立繪**須與 `NpcDialogueUI`（root **120**）同座標系，由 **`NpcDialoguePresenter`** 掛在常駐 root **118**（`NpcPortraitRoot`）；分頁場景（家園／商店等）內保留**錨點**節點（**可為完整 `NpcActor2D` + `AnimatedSprite2D` + Resource**，供編輯器即時預覽，執行時隱藏並由 Presenter 依 `global_*` 複製顯示）。勿刪 `MomNpc` 等錨。完整說明見 **`ARCHITECTURE.md`** **§E-6** 與 **§E-6.1**。

---

## 2. 主殼安全區與內容槽（數值來源：`scenes/MainShell.tscn`）

以下為 **目前場景檔** 錨點與 offset，供對齊 HUD／教學箭頭／未來「僅內容區」遮罩：

| 區域 | 約束（實際數值） |
|------|------------------|
| **頂欄** | `TopBar` 錨在頂部，`offset_bottom = 44.0` → 頂部保留高度 **44px**。 |
| **內容槽** | `ContentHost`：`offset_top = 44`、`offset_bottom = -77` → 主內容區為視窗高度扣 **頂 44px**、**底 77px**（與底欄視覺預留一致，實作以此為準）。 |
| **底欄** | `BottomBar` 錨在底部，`offset_top = -65`；分頁鈕 `custom_minimum_size` 高度 **48px**。`BottomBg` 使用 `mouse_filter = ignore`，點擊由鈕接收。 |

**與設計規格**：`DESIGN_BIBLE.md` 戰鬥節有「頂部狀態列 50px」等 **分頁內** 版面描述；`MainShell` 實際頂欄為 **44px**。分頁內戰鬥場景仍以聖經為準；**跨殼** 對齊時以 **本檔 + `MainShell.tscn`** 為準。

---

## 3. SubViewport 設定（來源：`scenes/MainShell.tscn`；邏輯解析度常數見 `scripts/ui/MainShell.gd`）

| 屬性 | 值 | 契約意義 |
|------|-----|----------|
| `SubViewport.size` | `Vector2i(360, 640)` | 與 `DESIGN_VIEWPORT_SIZE` 一致；分頁場景以 **直式 360×640** 為邏輯解析度。 |
| `transparent_bg` | `true` | 視窗外緣若露出，底層可透出；全螢幕遮罩仍可能蓋在殼上。 |
| `handle_input_locally` | `true` | 滑鼠／觸控在 **對應螢幕區域** 由 **SubViewport 內** 處理；與 root 上 `CanvasLayer` 的 Control **分層仲裁**（見下節）。 |
| `SubViewportContainer.stretch` | `true` | 內容縮放填滿 `ContentHost`；**座標**仍以 viewport 內邏輯座標為主，螢幕映射由容器處理。 |

---

## 4. 繪製順序（簡化模型）

1. **底層**：主殼 `Control` 樹（頂欄、`SubViewportContainer` 繪製出的貼圖、底欄）——視為 **預設 CanvasLayer 0**。
2. **SubViewport 內部**：各分頁場景自己的 `CanvasLayer`（例：戰鬥結算 `StageResultUI`）只參與 **該 SubViewport 的渲染堆疊**，**不會**自動與 root 上 `NpcDialoguePresenter` 的 layer 混在同一張「layer 數字表」裡比較；比較時永遠分兩句話：**「viewport 內誰蓋誰」** 與 **「root 上誰蓋整個視窗」**。
3. **root `CanvasLayer`**：數字 **愈大愈靠近玩家**。層級常數由 **`PresentationDirector`** Autoload 集中定義（手冊 §8.2）；實際建立層請優先 `PresentationDirector.create_canvas_layer(...)`。

| layer | 常數名稱（`PresentationDirector`） | 用途 |
|------|-----------------------------------|------|
| 90 | `LAYER_TOAST` | `StaminaToastLayer`：體力不足提示 |
| 115 | `LAYER_WAKE_OVERLAY` | 序章 Wake 暗角（暫存） |
| 116 | `LAYER_THEATER_INPUT_SHIELD` | 劇場：全屏透明輸入盾（`STOP`），鎖 SubViewport／殼下互動（契約見 `THEATER_VS_HOMESTEAD_LINES.md`） |
| 117 | `LAYER_THEATER_DIM` | 劇場：全屏壓暗（`IGNORE`），僅畫不擋 |
| 118 | `LAYER_THEATER_ACTORS` | 序章劇場：演員／道具／特效（在 Dim 之上）；**常態**下亦為 `NpcDialoguePresenter` 之 **NPC 立繪根**（與對話 **120** 同 root 座標系）。分頁內只放錨點，見 **`ARCHITECTURE.md` §E-6**。 |
| 119 | — | **保留**：插入新 root 劇場層前，先改常數並更新本表與 `THEATER_VS_HOMESTEAD_LINES.md` 附錄 |
| 120 | `LAYER_DIALOGUE` | `NpcDialoguePresenter` 主對話 UI（`NpcDialogueUI` 子樹內含全屏 `Dim`；**layer 高於 118**） |
| 125 | `LAYER_EYELID_FX` | 序章眼皮動畫（暫存） |

**劇場實作陷阱**：`NpcDialogueUI` 整棵在 **120**，其內建全屏 `Dim` 若於劇場仍顯示，會**蓋過** `LAYER_THEATER_ACTORS`（118）上的演員，與「壓暗在 117、演員在 Dim 上」意圖衝突。**劇場時須禁用對話樹內建 Dim，全屏壓暗專用 117`**（擇一與輸入細節見 `docs/THEATER_VS_HOMESTEAD_LINES.md` **§4.1**）。

**同步規則**：變更任一 `layer` 數字或常數名稱時，**同一 PR** 內須一併更新：`managers/PresentationDirector.gd`、**本節表格**、`docs/THEATER_VS_HOMESTEAD_LINES.md`（含附錄一覽表，第三欄實作回填）。

新增全螢幕效果時，應 **避免** 與上述層級無文檔地重疊；若必須插入，請更新 `PresentationDirector` 與本表。

---

## 5. 輸入與點擊穿透

| 情境 | 行為 |
|------|------|
| **僅 SubViewport 內可互動** | 事件落在 `ContentHost` 映射區域時，由 `handle_input_locally = true` 的 SubViewport 消化；主殼底欄若在同一幀可點，屬 **視窗層級** 與 **viewport 層級** 的競爭，依 Godot 命中順序與各 Control `mouse_filter`。 |
| **root 上全螢幕 Control 且 `MOUSE_FILTER_STOP`** | 例：**非劇場**時 `NpcDialoguePresenter` 的 `NpcDialogueUI` 根節點預設 `STOP`——會攔截 **整個視窗** 的指標事件，**包含頂欄與底欄**；對話進行中玩家 **無法** 切分頁，除非對話 UI 改 filter 或縮小命中區。 |
| **劇場序章**（`THEATER_VS_HOMESTEAD_LINES.md`） | **116** 全屏透明 `STOP` 鎖田與殼；**117** 全屏壓暗 `IGNORE`；**120** 對話根 `IGNORE`、同層下 **`TheaterTapThrough`** 接「點空白下一步」；內建 `Dim` 關閉。 |
| **Wake／眼皮 `MOUSE_FILTER_IGNORE`** | 暗角與眼皮不攔截點擊，下層（含底欄）仍可能收到事件——序章流程仍應以 **業務邏輯**（例如鎖定教學狀態）補強，而非僅依賴遮罩擋滑鼠。 |
| **教學箭頭**（例：`MainShell._on_dialogue_completed_hint`） | 以 `add_child` 掛在 `MainShell` 上、`mouse_filter = ignore`，不擋底欄；`z_index = 55` 僅影響 **主殼子樹內** 與預設 layer 0 的排序，**不保證** 蓋在 root `CanvasLayer` 之上。 |

---

## 6. 全螢幕對話／暗角：產品決策（契約）

| 項目 | **現況（程式事實）** | **若未來要改成「只蓋 ContentHost」** |
|------|----------------------|----------------------------------------|
| 對話／序章 Wake／眼皮 | 掛在 **`/root` 下 Autoload** 的 `CanvasLayer`，`ColorRect`／對話根節點多為 **全視窗**（`PRESET_FULL_RECT` 或 `get_viewport().get_visible_rect()`）。 | 改為掛在 `MainShell` 的 `ContentHost` 下（或專用子殼），並重新測 **輸入**、**安全區**、與 **存檔／轉場** 時序；**必須更新本檔**。 |
| 與底欄是否重疊 | **會**：視覺與（對話 UI）命中區皆覆蓋底欄。 | 若產品要求底欄永遠可見可點，對話根節點需限制在內容矩形內或底欄上方留空。 |

**預設契約（維護用）**：在未另立產品決議前，**Autoload 上新增的全螢幕覆蓋預設語意＝整個應用視窗**；若需求是「僅蓋 360×640 分頁區」，視為 **例外**，須在 PR／commit 說明與本檔註記。

---

## 7. 新功能必填註記（給審閱與未來 AI）

新增或修改 **全螢幕／半透明／模態** UI 時，請在腳本或 PR 說明中寫清四項：

1. **父節點**：`/root` Autoload、`MainShell` 子樹，或 **SubViewport 內** 某節點。  
2. **`CanvasLayer.layer`**（若有）：數字與與現有 90／115／**116–119（劇場帶）**／120／125 的關係。  
3. **`mouse_filter`**：`STOP`／`PASS`／`IGNORE` 與是否允許底欄。  
4. **是否假設 360×640**：若在 viewport 內，座標與安全區以 SubViewport 為準；若在 root，是否刻意涵蓋頂／底欄。

若使用 **`LAYER_THEATER_*`** 或變更其數字：另依 `docs/THEATER_VS_HOMESTEAD_LINES.md` **§6 附錄第三欄**回填（或於 PR 內使用該檔 §7 範本表格）。

---

## 8. 相關檔案

| 檔案 | 角色 |
|------|------|
| `scenes/MainShell.tscn` | 頂欄、內容槽、底欄錨點與尺寸。 |
| `scripts/ui/MainShell.gd` | SubViewport 建立、`DESIGN_VIEWPORT_SIZE`。 |
| `managers/PresentationDirector.gd` | root `CanvasLayer` 層級常數與建立入口。 |
| `managers/NpcDialoguePresenter.gd` | 序章流程、對話 UI 掛載。 |
| `scripts/ui/StaminaToastLayer.gd` | 使用 `PresentationDirector.LAYER_TOAST`。 |
| `docs/THEATER_VS_HOMESTEAD_LINES.md` | **劇場線 vs 常態家園線**：父節點、Shield／Dim／演員層、輸入、座標與序幕願景對照；含 Mermaid 堆疊圖。 |
| `ARCHITECTURE.md`（§座標系 **E-6**、§動畫名防雷 **F-1**） | **NPC 對話立繪**：SubViewport 與 root 雙座標系、錨點＋`show_npc_portrait_bust_at_anchor` 模式、鐵則與反模式；並含 `AnimatedSprite2D` 不存在動畫名防雷規範。 |
| `DESIGN_BIBLE.md`（**12.2.1**） | `AnimatedSprite2D` 設計側安全規範與驗收語意（供美術／企劃對照）。 |

---

*本檔對應架構手冊 §8.1；變更主殼或全域 layer 時請同步更新。與「對話＋NPC 同框」相關之產品／程式決策請一併對照 **`ARCHITECTURE.md` §E-6**。*
