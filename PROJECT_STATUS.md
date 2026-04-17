# 《怪物之路》專案進度

最後更新：2026-04-17（**戰鬥 Boss 地板電報**：由方塊閃爍改為圓形外圈 + 內圈隨 windup 擴張；**技能特效地基**：`BattleSkillFxPlayer`、程序化模板庫、三軌手繪 `SpriteFrames` 管線、`BattleManager.get_battle_skill_fx_player()`；文件同步 `ARCHITECTURE.md` v0.3.7、`DESIGN_BIBLE.md` §9.1.1）

---

## 歷史：2026-04-17（戰鬥電報圓形化 + 技能特效地基）

| 編號 | 內容 |
|------|------|
| T-30 | **Boss 地板電報改圓形**：`BattleTelegraphLayer` 改為每格 `BattleCellCircleWarning`（`_draw` 外弧 + 內圓 `lerp` + `ease`）；移除 `ColorRect` + 閃爍 Tween；`SceneTreeTimer` 以**世代號**避免重複 `show_warning`／`clear` 時舊回呼誤清。 |
| T-30 | **戰鬥技能特效骨架**：`scripts/battle/skill_fx/` — `SkillFxProceduralTemplate`／`SkillFxProceduralLibrary`（id：`smoke`、`fire`、`rain`、`fan_wave`、`fissure`、`warning_circle`、`warning_line`）／`SkillFxProceduralRunnerNode`；`SkillFxAnimTracksResource` + `SkillFxAnimPipelinePlayer`（三軌手繪，可空軌）；`BattleSkillFxPlayer` 掛 `BattleScene`、`BattleManager.battle_skill_fx_player_path` + `get_battle_skill_fx_player()`；範例 Resource `data/skill_fx/skill_fx_anim_tracks_empty.tres`。寵物技能與敵方演出後續再接線即可。 |

---

## 開工前 10 秒速查卡（動畫名地雷）

- 場景檔 `.tscn` 原則：**不要硬綁** `AnimatedSprite2D.animation = ...`（角色資源可替換時更禁止）。
- 程式播放原則：先確認 `sprite_frames`，再 `has_animation(anim_name)`，最後才 `play(anim_name)`。
- 錯誤訊息 `There is no animation with name ...`：先查場景序列化，再查資源命名，最後查流程邏輯。
- 工程硬規範：`ARCHITECTURE.md` **§F-1 `AnimatedSprite2D 動畫名防雷`**
- 設計側規範：`DESIGN_BIBLE.md` **§12.2.1 `AnimatedSprite2D 安全規範`**
- 同框座標契約：`docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md`（搭配 `ARCHITECTURE.md` **§E-6 / §E-6.1**）

---

## UI／對話層級檢查清單（對照「對話後降層 + IGNORE」）

全螢幕或高 `z_index` 面板（`PopupPanel`、序章對話、倉庫選種）關閉或退場時請逐項確認：

1. 根節點 `mouse_filter` 是否回到可穿透（`IGNORE`），避免攔截農田手勢。  
2. 自訂 `z_index` 是否回到與同層 UI 一致的基準，避免蓋住頂欄或主按鈕。  
3. **Windows**：`PopupPanel` 本體不直接做 `modulate` 動畫（見 2026-04-09 收斂修正）；淡入淡出改在內層 `MarginContainer`／子 `Control`。  
4. 對話進行中若需鎖手勢：對會衝突的輸入層呼叫 `set_process_input(false)` 或既有 `_reset()` 等專用入口，並在關閉時還原。

## AI 協作模式（Cursor × Gemini × 企劃）

**目的**：視覺／版面由 Gemini 多回合迭代；工程契約與合併由 Cursor 負責，避免待辦混成一大團無法驗收。

| 項目 | 約定 |
|------|------|
| **發包包（複本，不動主專案）** | 根目錄 `D:\2026monsterroad\第一個協作任務\`：內含 `00_協作計畫_SOP與Gemini指令.md`、`VISION_EXPERIENCE.md`／`ARCHITECTURE.md`／`AI_PROJECT_MAP.md` 複本，以及 `全局參考_複本\`（對齊 `res://` 的場景／腳本快照）。整包給 Gemini 即可開工。 |
| **真專案** | `新遊戲專案\` — 僅此處會跑 Godot 與 `.\check.ps1`。 |
| **Gemini 產出** | 依發包檔「回傳 Cursor 驗收格式」：變更檔案清單、節點樹、建議 `res://` 圖檔路徑、工程代辦；**允許分多回合**，不必一次到位。 |
| **合併與驗收** | Cursor 將 diff／資產合回 `新遊戲專案`，跑 `check.ps1`，並在下文 **協作回合紀要** 新增一列；重大契約變更仍須改 `ARCHITECTURE.md`。 |
| **銜接線（給 Gemini）** | 勿改 `SignalBus` 名稱、`SaveManager` 結構、不存在的 `res://`；細節見 `AI_PROJECT_MAP.md` §9 與根目錄 `MonsterRoad_最終任務書.md` §1。 |

### 執行排序原則（重要）

- **T-01～T-XX 是工程層級任務編號**：保留做追蹤與驗收，不代表未來每輪都依數字順序施工。
- **實際發包順序以願景玩家動線為主**：先做「玩家線性體驗」可見的段落（例如家園開場 → 對話引導 → 戰鬥導流），再回補對應的工程任務。
- **每回合以願景段落掛單**：例如 `VISION §2~§3.2`，並在回合紀要註記「本輪觸及哪些 T 編號」，確保連戲與可追溯同時成立。
- **驗收雙軌**：A 軌看願景連戲是否成立；B 軌看 T 編號對應的工程契約是否維持。

### 當前協作焦點（第一個任務）

- **範圍**：`VISION_EXPERIENCE.md` **§2～§3.2**（主殼五鍵、開場落家園、媽媽／嘟嘟對話鏈、戰鬥分頁引導）。
- **狀態**：企劃 × Gemini 進行中；主線程式**尚未**依美術／版面回合合併。

### 協作回合紀要（每合併一輪加一列，避免待辦發散）

| 回合 | 日期 | 產出摘要（Gemini／企劃） | 已合併主線 | 合併後工程待辦（Cursor） |
|------|------|---------------------------|------------|---------------------------|
| — | — | （尚無） | — | — |

### 本任務已知工程缺口（合併時優先處理）

以下與願景 §3.2 有關，**不**阻擋 Gemini 先出版面／動效稿；合併主線時由 Cursor 與企劃定觸發點。

1. **序章觸發**：`HomesteadScene._maybe_trigger_prologue()` 會呼叫 `NpcDialoguePresenter.run_homestead_prologue_if_needed`；媽媽→嘟嘟已於 Presenter 內串接。若仍見未觸發，請查 `SaveManager` 的 `prologue_mom_done` 與場景載入順序。
2. **戰鬥引導為臨時 UI**：`MainShell` 在 `opening_doodoo` 完成後以程式動態 `Label` 提示，待換成箭頭／Theme／動畫等正式稿。
3. **對白內容**：序章台詞在 `data/dialogue/opening_homestead_prologue.tres`（`OpeningHomesteadPrologueData`）；`dialogue_id` 常數見 `managers/DialogueIds.gd`。其餘 NPC 仍可逐步改 `DialogueResource`。

---

## 歷史：2026-04-16（HTML5 導出三大雷點修復）

> 對應 itch.io HTML5 匯出測試所發現的崩潰與視覺問題，已全部修復並記錄為架構雷點（`ARCHITECTURE.md §E-8`）。

| 編號 | 內容 |
|------|------|
| T-29 | **DirAccess 靜態 API 替換**：`HomesteadScene.gd`、`ShopManager.gd`、`BgmManager.gd`、`WorldMapManager.gd` 的 `DirAccess.open()` instance API 改為 `DirAccess.get_files_at()` + `DirAccess.get_directories_at()` 靜態 API。根因：Godot 4.x HTML5 PCK 虛擬檔案系統在部分版本中 `DirAccess.open("res://...")` 無法正確遍歷子目錄，導致 `crop_definitions` 空陣列 → 已種植農田的存檔載入時 FarmGrid null ref 崩潰，以及背包作物圖片消失。**「繼續」按鈕閃退的根因即此**：新遊戲農田為空不觸發，舊存檔有種植紀錄才崩潰。 |
| T-29 | **SubViewport 清除時序修復**（`MainShell._clear_content()`）：改 `queue_free()` → `free()`，確保舊 SubViewport 在同幀內立即銷毀，再由 `_push_scene()` 建立新的。根因：`queue_free()` 延遲到幀尾，同幀新舊兩個 SubViewport 並存 → HTML5 WebGL 雙渲染目標衝突崩潰。修復後序幕光球飛完切戰鬥分頁、以及切商店分頁均不再閃退。 |
| T-29 | **SubViewportContainer anchors 設置時機修復**（`MainShell._push_scene()`）：移除加入父節點**前**的 `set_anchors_preset(PRESET_FULL_RECT)`，改為 `content_host.add_child()` **後**才呼叫 `set_anchors_and_offsets_preset(PRESET_FULL_RECT)`。根因：節點未入樹時 size=(0,0)，offset 計算偏差 → HTML5 寬螢幕下家園/戰鬥地圖整體偏左。 |

---

## 歷史：2026-04-16（寵物物種重構 + 背包排序）

| 編號 | 內容 |
|------|------|
| T-24 | **寵物資料物種子資料夾重構**：建立 `data/pets/bat/`、`squirrel/`、`beetle/`，各放所有形態 `.tres` + 物種精華 `ItemResource`。新 `form_id` 格式 `"<species>/pet_<species>_00N"`；7 個舊 `.tres` 刪除；`EvolutionManager.form_resource_map` 全面更新。 |
| T-25 | **`PetResource.drop_table` 欄位**：新增掉落物表 `Array`；7 個 `.tres` 各填本物種精華（高階量較高，boss 掉 2–4 顆）。金幣由 `StageResource` 設定。 |
| T-26 | **`PetBagView` 排序 UI**：標題列加 `SortLabel` + `SortBtn`（循環 6 段：入手順序 → 種類 → 屬性 → 等級 → 星級 → 稀有度；彈跳動畫；共用 `inv_tab_change.png`）。 |
| T-27 | **`SaveManager` schema 5 遷移**：`_FORM_ID_MIGRATION_MAP` 轉換舊 7 個 `form_id`；`_infer_essence_from_form` 改為優先由 `species` 推導；`BattleScene.tscn` 寵物路徑同步更新；`PetUpgradeScene.tscn` 特殊進化規則與 `form_resource_map` 更新。 |
| T-28 | **寒冰蝙蝠王 & 特殊進化任意階段**：蝙蝠王正名**寒冰蝙蝠王**（water / special）；`SpecialEvolutionChecker` 規則擴充三條（bat_001 / bat_002 / bat_003 皆可持王冠直接特殊進化）；`bat_002.evolution_branch_ids` 清空。 |

---

## 歷史：2026-04-16（3×3 格位走位戰鬥系統）

| 編號 | 內容 |
|------|------|
| T-23 | **3×3 格位走位戰鬥系統**：新增 `BattleGridManager`（9 格座標與占位管理）、`BattleTelegraphLayer`（地板紅色警示 CanvasLayer，layer=15）、`BattleDragController`（拖曳走位 + Tap 放技，GRID_REGION 防誤觸）。`BattleScene.tscn` 全面改版：敵方剩單一 `Enemy1` 置上方中央 (180, 110)，我方三隻置 3×3 底排 (70/180/290, 473)，舊 Enemy2/Enemy3 節點移除。`BattleManager` 新增 `_init_grid`、`_place_allies_to_grid`、`_setup_telegraph_layer`；`_play_enemy_ultimate` 加入格位電報選擇邏輯；`_tick_team_atb` 補施法中 ATB 鎖定防止重複觸發；新增 `can_trigger_ultimate` / `get_ally_index` 供 DragController 呼叫。`PetAnimController` 新增 `update_origin`。暫時資源：4 份 `SpriteFrames.tres`（`temp_frames/`）、`monster_temp_boss.tres`（hp=3600, speed=200, 格位電報技能），三隻現有寵物 `sprite_frames_path` 接上暫時貼圖。`stage_1_1.tres` 改為每波單怪（`monster_temp_boss`）。`battle_config.tres` 填入調校數值（普攻飛行 0.18s、knockback 0.15s）。 |

---

## 歷史：2026-04-15（道具系統地基完成）

| 編號 | 內容 |
|------|------|
| T-18 | **資料夾結構收斂**：作物三件組統一 `data/farm/<name>/`；一般道具分流到 `data/items/rare_materials`、`data/items/crafted_goods`；新增 `data/headgears`、`data/tops`。 |
| T-19 | **資料驅動索引**：`ItemDataHelper` 改為遞迴索引 `farm/items/headgears/tops/pets`，UI/系統不再依賴單一路徑硬編。 |
| T-20 | **內容批量落地**：新增頭飾 31 件、上衣 11 件（共 42 件）`ItemResource`；並新增對應 `blacksmith` 配方至 `data/recipes/headgears`、`data/recipes/tops`。 |
| T-21 | **平衡規則落地**：`ShopManager` 合成倍率改為單一入口；鐵匠三階（2 材 x2 / 3 材 x3 / 傳說 x4），甜點店依輸出稀有度（common x1 / rare x2 / special/essence x3），花店維持 x1。 |
| T-22 | **文件同步**：`DESIGN_BIBLE.md` 補「合成配方倍率規則（正式口徑）」；`ARCHITECTURE.md` 補 Economy 倍率責任與 `ItemDataHelper` 多目錄索引契約。 |

## 歷史：2026-04-13（家園倉庫完成收斂）

| 編號 | 內容 |
|------|------|
| T-17 | **倉庫媽媽演出與互動收尾**：開倉庫改為「先出對話框、後媽媽右移+漸顯」；媽媽倉庫專用縮放與下移（小 20%、下移 50）；直接關閉改為媽媽先 0.3s 漸隱，最後一刻才關閉對話框與背包；按「確定種植」時媽媽立即播鼓勵（不再等待播種落完）；對話主按鈕新增攔截路徑（`primary_action_pressed` + hold-on-last-line）避免內建收框搶時序；倉庫對話文案改為口語模板 `（物品名）! 現在有（數量）個 (ˊᗜˋ*)`，格內堆疊白字移除；`HomesteadScene._exit_tree()` 強制無 await 收尾，修正切戰鬥/寵物/商店/系統後 root 對話框殘留。背包點擊回饋改為 icon 本體彈跳，空格互動保留媽媽回應與可視回饋。 |

## 歷史：2026-04-12

| 編號 | 內容 |
|------|------|
| T-16 | **狀態模式**：`PetAnimController` 拆出 `scripts/battle/states/`（待機／攻擊／受擊／死亡／大招）；**Signal-Only 意圖**：`SignalBus.game_flow_*_requested` + `GameFlow` 訂閱；`StageFailedUI`／`HomesteadScene`／`PetUpgradeScene`／**`MainShell`**／**`MainMenuController`** 排程意圖改 emit；**BattleManager** `_async_flow_epoch` + `_invalidate_battle_async_flows` 防 `await` 殘留；`ARCHITECTURE`：PlantSlot 路徑、E-4 與場景／`project.godot` `layer_8` 對齊、**`FarmPlotSlot` 標為舊案／備用**、async 檢查分層說明、Roster／田格單一真相、Y-Sort 適用範圍；**`IntegrityTest`** 對四個 `game_flow_*_requested` 皆做 emit→consume 探針。 |

## 歷史：2026-04-09

以下已由 Cursor 對齊並通過 **`.\check.ps1`**（`TypeStrictScan --strict` + `IntegrityTest`）：

| 編號 | 內容 |
|------|------|
| T-01 | `PetUpgradeScene`：移除示範灌精華／假 roster；空 roster 顯示「目前沒有寵物…」並停用選單。 |
| T-02 | `MainShellScene` 已存在，維持不變。 |
| T-03 | `StageFailedUI` 已接 `stage_failed`（既有）。 |
| T-04 | `BattleHealthOverlay` 層級調為 **20**（與飄字層級區隔）。 |
| T-05 | `SaveManager.set_currency`／`currency_changed` + `MainShell` 頂欄（既有）。 |
| T-06 | 新增 `data/stages/stage_1_7.tres`、`monster_boss_gatekeeper.tres` 並註冊至 `BattleScene` 的 `monster_library`。 |
| T-07 | `HomesteadScene`：移除 `_seed_demo_inventory`／`_ensure_item_minimum`；空 roster 時 `hint_label` 提示。 |
| T-08 | `HomesteadScene` 配方材料、`PetUpgradeScene` 特殊條件：優先 `ItemDataHelper` → `display_name`。 |
| T-09 | `item_ruby.tres`、`stage_1_5` 掉落紅寶石；`recipe_crown_forge.tres`（鐵匠王冠）並掛入家園商店配方列表。 |
| T-10 | `EvolutionManager.star_essence_costs` 已為願景向 **10／30…**（既有）。 |
| T-11 | `StageResultUI`：掃蕩 x1／x3／x5 → `StageFlowService.request_sweep`（三星且關卡允許掃蕩時顯示）。 |
| T-12 | `MainShell`：`opening_doodoo` 完成後 **`GameFlow.request_shell_tab(TAB_BATTLE)`** 並 `_select_tab(BATTLE)`。 |
| T-13 | `StageResource.clear_star_on_clear` 在專案中為 **通關給星數（int，預設 3）**，非 bool；`stage_1_*.tres` 已一致。 |
| T-14 | **升星精華（方向一）**：`PetResource.star_essence_item_id`；蝙蝠線共用 `pet_essence_bat_001`；`SaveManager` **schema 4** 遷移；`EvolutionManager.resolve_star_essence_item_id`；`PetDetailView` 精華持有／下一星需求、`ConfirmationDialog`「確認升星嗎？」（確認／取消）；移除 `PetUpgradeScene` 強化 overlay；新增 `data/items/pet_essence_*_001.tres`。 |
| T-15 | **TypeStrictScan（strict）**：全專案 `var := … .get(…)／load(…)／maxi|mini` 高風險列改為顯式型別賦值，**findings: 0**；`.\check.ps1`（TypeStrictScan + IntegrityTest）綠燈。 |

（Gemini 銜接線已上移至本檔 **「AI 協作模式」** 一節；歷史批次不再重複。）


## 願景羅盤（序章體驗）

- **權威文件**：`D:\2026monsterroad\VISION_EXPERIENCE.md`（**v2.0**）描述 1-1～1-7 的玩家動線、教學節點與 Domain 串聯；**架構契約**見同目錄 `新遊戲專案\ARCHITECTURE.md`（已標註與願景對照表、Home Domain、打擊感設計目標 vs `time_scale` 禁令）。
- **與舊稿差異**：v1.0 末段曾寫「戰鬥尚無血條／數值噴發」— v2.0 已改寫；**目前建置**亦具血條、傷害字、震動與受擊縮放（見下方「目前可以測試」）。
- **願景標示的實作優先（與現況對照）**：

| 願景優先項 | 意義 | 現況（簡述） |
|------------|------|----------------|
| 1-7 敗北引導面板 | 連結戰鬥、商店、家園的樞紐（三選一建議） | 已有敗北 UI 與 `GameFlow` 捷徑；文案／關卡導向是否完全等同願景三路徑需逐條驗收 |
| 王冠：`ItemResource` ↔ `PetResource` 特殊進化 | 雙 tags（進化材料／裝備等） | `item_crown.tres` 等多 tag 範例已落地；紙娃娃與進化 UI 仍漸進 |
| 家園「燈、燈、燈」三格連續發芽 | 首次播種後節奏感、回訪動機 | 已有幼苗播種／點擊果凍與相關訊號；是否達願景「連續三格特寫節奏」待對照演出規格加強 |

## 2026-04-09 收斂修正（最小修復）

| 項目 | 說明 |
|------|------|
| 戰鬥整體變慢 | `HitFeedbackManager` **已移除** `Engine.time_scale` Hit Stop。原因：連續命中時 `prev_scale` 會被存成 `0.05`，計時回復後仍維持慢動作，外觀像「世界時鐘降速」。改為僅震動／縮放／飄字。 |
| 商店彈窗閃退 | `PopupPanel`（Window 系）**不可**直接指定 `modulate`；改對 `ShopPopup/PopupMargin` 做淡入與縮放。 |
| MainShell 子頁錯位 | `MainShell._push_scene()` 改為 **SubViewport 固定 360×640** 再 `stretch`，避免子場景被直向壓縮後錨點與按鈕重疊。 |
| 精華「80 / 0」 | `StarUpgradeUI`：滿星或無下一階成本時不再顯示分母 0。 |

**給外部 AI 的專案地圖**：見 `AI_PROJECT_MAP.md`（腳本連動、除錯順序、建議附檔清單）。

## 待辦分流（工程 backlog × 協作跑道 × 長期）

**維護方式**：與 **協作回合紀要** 表搭配——Gemini 每一輪只把「本輪承諾項」寫進回報；合併主線後把對應 bullet 勾掉或移到歷史，**避免**在同一清單無限堆「待 Gemini」而無版本。

### A. 協作跑道可吸收（偏 UX／美術／文案；契約不變）

- **序章開場包**（進行中）：家園高山意象、對話 UI、媽媽／嘟嘟演出、戰鬥 tab 箭頭與動效 — 見根目錄 `第一個協作任務\` 發包檔與上文 **已知工程缺口**。
- **主殼與各頁視覺**：層級、安全區、按鈕回饋；`PetUpgradeScene` 空狀態美化。
- **願景驗收向 UI**：1-1／1-2 **寵物 tab 強提示**（跳動）；結算 **News Bar**；商店材料**點擊引導**至 1-5／花店（可分批合併）。

### B. 工程 backlog（Cursor 主責；可與協作回合對齊）

#### 戰鬥下一波視覺強化（接 T-23）

- **寵物血條**：每隻寵物腳下小血條（`ProgressBar` 或自製 `ColorRect`，跟隨 `global_position`，`BattleHealthOverlay` 統一管理；不擋格位判斷）。
- **大招 ready 提示**：ATB 滿時寵物本體播「呼吸光暈」或縮放脈動 Tween（`PetAnimController` 新增 `play_ult_ready_hint()`），吸引玩家 Tap。
- **傷害飄字**：保留現有飄字系統，確認位置在格位中央正確偏移（現有 `BattleHealthOverlay` layer 20 已有架構，需與 3×3 格位座標對齊驗收）。
- **敵方血條**：敵人上方水平血條（單敵模式可直接用 `Label` + `ProgressBar`，`BattleHealthOverlay` 加入 `register_enemy` 路徑）。
- **爆擊擊飛**：敵人被爆擊致死時，以 Tween 做「拋物線飛出畫面 + 旋轉」替代原地 death 動畫（`PetAnimController` 或 `MonsterAnimController` 的 `play_death_blown()` 分支，速度與角度可 `@export` 調整）。

#### 一般工程

- **序章／存檔 flag**：`prologue_mom_done` 與首進家園流程驗收（見上文缺口 1 更新敘述）。
- **國王線無敵技**與戰鬥 **CC** 完整對策（邏輯＋表現；見 `VISION_EXPERIENCE.md`）。
- **Hit Stop 替代**：願景 **0.05s** 局部頓幀；**禁止**全域 `time_scale`（見 `ARCHITECTURE.md`）。
- **掃蕩**：多次結算／掉落展示仍簡化（僅 `request_sweep`）；可強化但不改契約。
- **評星規則**：時間／承傷／無人死亡等細則仍待定義。
- **SubViewport**：子場景若依賴根 viewport 座標需個案測試。HTML5 已知雷點見 `ARCHITECTURE.md §E-8`（DirAccess / free() 時序 / anchors 設置時機）。
- **`SignalBus`**：部分事件仍缺接收端（如部分 `dialogue_triggered` 用途）。

### C. 長期／資料量（非當前協作回合必要）

- **道具覆蓋率**：核心 item/recipe 已齊；剩餘以 icon、美術動畫與少數敘事道具呈現為主，非資料結構缺口。  
- **數值與經濟**：與 `NUMBERS.md`、關卡掉落交叉校準。  
- **內容批量**：劇情 `DialogueResource` bulk、Chapter 3+ 關卡與怪物資料。

## 各對話串狀態

| 串別 | 負責系統 | 狀態 | 已完成 | 待處理 |
|------|----------|------|--------|--------|
| A | 數值 | ✅完成 | 同上；新增 `item_ruby`、`stage_1_7`、`monster_boss_gatekeeper`、`recipe_crown_forge`；道具/配方資源已批量擴充並通過檢查。 | Chapter 3+ 關卡與掉落數值精修。 |
| B | 架構 | ✅完成 | Autoload 含 `GameFlow`、`PresentationDirector`（root `CanvasLayer` 出口）、`NpcDialoguePresenter`（序章含嘟嘟串接）、`StaminaToastLayer` 等；`SignalBus` 高頻訊號見 `docs/SIGNAL_BUS_INTEGRATION.md`。 | 根目錄舊骨架與 `新遊戲專案` 並存，仍建議收斂單一真相來源。 |
| C | 戰鬥 | 🔄進行中 | **3×3 格位走位系統落地**（T-23）：拖曳走位、Tap 放技、Boss 電報預警、格位占用管理、暫時美術接線、佈局修正。1-7 Boss 資料與血條層級已補強。 | 下一波：寵物底部血條、大招 ready 光暈提示、傷害飄字精修、敵方血條顯示、爆擊擊飛特效；全屏 CC 多目標擴充；`battle_action_performed` 接收端補齊。 |
| D | 進化 | ✅完成 | 空 roster UX、材料顯示名；升星精華改以 `PetResource` 欄位為準；寵物物種資料夾重構（T-24～T-28）：`form_id` 路徑契約、`drop_table`、寒冰蝙蝠王命名、特殊進化任意階段規則。 | 戰鬥隊伍編成、圖鑑同步仍待。 |
| E | 家園 | ✅完成（本輪範圍） | 倉庫媽媽演出、倉庫對話攔截時序、切分頁強制收尾、背包 icon/空格互動回饋、口語模板文案已收斂。 | 「燈燈燈」特寫節奏、動態節點池化（可列下階段優化）。 |
| F | UI系統 | 🔄進行中 | 掃蕩列、設定 About、嘟嘟後自動切戰鬥 tab。 | **協作**：序章開場家園／主殼／對話視覺（`第一個協作任務`）；其餘：NPC 頁、圖鑑 tab、版式與安全區。 |
| G | 內容批量 | 🔄進行中 | 道具系統主體已落地（42 件時裝資源＋配方、稀有素材鏈、加工品/靈藥鏈、倍率規則）。 | icon 美術補齊、關卡怪物掉落素材分配、加工品增益數值與戰鬥端串接、時裝 idle 動畫軌與進化道具鏈路驗收。 |

## ⚠️ Review 用設計決策（保守實作）

- **GameFlow Autoload**：以整數 tab 與字串 shop 傳遞意圖，避免 `StageFailedUI` 等早期載入腳本解析時依賴 `MainShellScene` class 造成循環／順序問題。
- **掃蕩與非戰鬥 `stage_cleared`**：`StageResultUI` 僅在當前場景路徑包含 `BattleScene` 時顯示；掃蕩若僅發訊號不進戰鬥，不會誤彈戰鬥結算 UI。
- **甜點店捷徑**：戰敗「去甜點店」→ `GameFlow.TAB_SHOP` + `request_homestead_shop("dessert")`，實際仍為家園內彈窗，待商店街場景後替換。
- **Hit Stop**：已不採用全域 `Engine.time_scale`；若需類似效果請用動畫／局部節點（見 `PROJECT_STATUS` 待辦）。
- **紙娃娃／彩蛋**：`npc_paper_doll_mode_requested` 與 `NpcManager.notify_npc_outfit_equipped`（王冠+研究員）僅接骨架或訊號，完整裝扮 UI 待美術與內容。

## 目前可以測試的功能

- 主選單 → `MainShell`（無則退回家園）：五 tab 切換世界地圖／寵物／家園／商店／設定。
- 戰鬥：血條（overlay layer 20）、傷害字、震動與受擊縮放、天氣 HUD、勝利結算與**掃蕩**、敗北三捷徑；關卡 **1-7** 可載入。**3×3 格位系統**（T-23）：拖曳我方寵物換格、Tap 寵物施放大招、Boss 電報地板警示（紅色閃爍 `ColorRect`，2s 電報 + 可閃躲），單波單 Boss，`stage_1_1` 三波 `monster_temp_boss`。
- 家園：五寵展示、農田播種／幼苗動畫、成熟提示、商店甜點 tab 自動彈窗（自 Shell 商店進入）。
- 進化頁：精華門檻與特殊材料列點；**無寵物時有空狀態提示**。
- 寵物資訊頁：**持有精華／下一星需求**、**升星**→確認後消耗並寫存（與 `EvolutionManager.star_essence_costs` 一致）。
- 設定：**關於怪物之路**（路徑說明）。

## 已知問題（精簡）

- 掃蕩僅呼叫 `request_sweep`，多次結算／掉落展示可再加強。
- 關卡評星尚未導入時間／承傷等規則。
- `SignalBus` 部分事件仍缺業務接收端（如部分 `dialogue_triggered` 用途）。
- 時裝系統目前已完成資源與配方層，尚待 icon 與 NPC idle 動畫軌（以道具名稱命名）串接。

**HTML5 匯出已修復（T-29，2026-04-16）**：DirAccess instance API → 靜態 API；SubViewport free() 時序；anchors 設置時機。詳見 `ARCHITECTURE.md §E-8`。

## 下一階段介面藍圖（與現況對照）

- 主殼五 tab 已落地，順序與願景一致（戰鬥／寵物／家園／商店／系統）；原「四頁簽」規劃中的 **NPC／圖鑑** 尚未獨立為 tab，仍併入家園／地圖流程。
- **紙娃娃**：願景為點擊商店街 **NPC 本人**（非僅交易按鈕）進裝扮；目前 `npc_paper_doll_mode_requested` 等仍偏骨架，動態立繪（如研究員戴冠）與彩蛋對話待內容與美術。
- 世界地圖美術版、寵物背包列表頁、讀取畫面等仍待。

## 美術缺口

- 關卡背景、精靈動畫欄位、戰鬥立繪／cut-in 資產仍多為空。
- 血條圖 `res://assets/ui/healthbar_fill.png`、幼苗 `res://assets/homestead/sprout_anim.tres` 為預留路徑，現以幾何／Tween 佔位。

---
