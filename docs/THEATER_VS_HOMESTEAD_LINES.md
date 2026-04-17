# 劇場線 vs 常態家園線（呈現／輸入／節點地圖）

> **用途**：程式實作與開會對齊的「單一地圖」——**哪條線、節點掛哪、要不要 Shield／Dim／演員層、輸入與座標**。  
> **上位契約**：`docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md`（SubViewport 內 vs `/root` CanvasLayer）。  
> **產品軸（已定調）**：**「全屏 Dim 僅劇場；日常 NPC 對話不預設全屏 Dim。」** 常態家園靠對話框與排版維持可讀性，不靠全屏壓暗。

---

## 1. 一句話（可貼進紀錄／README）

- **Dim**：全螢幕、**僅劇場**；壓暗走 **`LAYER_THEATER_DIM`（117）**、`mouse_filter = IGNORE`。序章在 **`_theater_begin` 後即 `_theater_set_dim_visible(true)`**，故**含眼皮開合時**家園已在 117 下變暗。演員在 **118**，須畫在 **117 之上**。**禁止**在劇場進行中仍讓 `NpcDialogueUI` 內建全屏 `Dim` 參與繪製（該 UI 整棵在 **120**，會整片蓋過 118）——見 **§4.1**。其餘：若某格要連角色一起壓暗，屬**導播選項**（調光或暫關演員層），非堆疊強制。
- **輸入**：劇場用 **透明全屏 InputShield（STOP）** 鎖 SubViewport；可點區域由 **演員／對話的局部 STOP** 擔任。
- **演員層 v1 座標**：以 **360×640 設計座標** 為主；若須貼齊家園構圖，**最多單一錨點**橋接；**光球飛到底欄戰鬥鍵** → **MainShell／root 螢幕錨點**。

---

## 2. 主表：劇場線（A）vs 常態家園線（B）

| 欄位 | **A. 劇場線**（序章、強制教學、標記為劇場的劇情） | **B. 常態家園線**（農田為主、商店街感、可關閉大立繪） |
|------|-----------------------------------------------|--------------------------------------------------------|
| **何時用** | 鎖家園、全屏氛圍、導播說了算；可含可點道具、飛到殼上按鈕等 | 自由探索；按鈕叫出媽媽／NPC；點空白或專用關閉鍵收疊加 |
| **父節點（大方向）** | `/root/PresentationDirector` 底下 **`CanvasLayer` 劇場堆疊**（與現有對話／眼皮層**同帶邏輯順序**，層級數字集中定義、避免亂插） | **`SubViewport` 內** `HomesteadScene` 子樹；必要時 **分頁內專用 `CanvasLayer`**（仍只在 SubViewport 渲染堆疊內） |
| **InputShield**（透明全屏 **STOP**） | **啟用**——家園田、倉庫等 **不可點**（除非產品開極窄白名單並明文） | **不啟用**（不走劇場整窗鎖） |
| **全屏 Dim**（**IGNORE**） | **啟用**——僅視覺壓暗「背景那一層」（SubViewport 看起來變暗）；**不**當輸入盾 | **不啟用**（日常對話不靠全屏 Dim；可選輕量 vignette／排版，另案文件） |
| **演員層**（媽媽／嘟嘟／食物／特效等） | **啟用**——在 Dim **之上**；可對演員單獨調光做氣氛 | **通常不掛此層**；大立繪／小泡為 **家園疊加 UI**（`Control`／`Area2D` 等），生命週期跟「開／關面板」 |
| **輸入規則** | Shield 下 **田不可點**；**食物／下一步／木框**等為 **局部 STOP**；導播統一收斂「點繼續時道具一併收場」 | **田、倉庫、導覽可點**；疊加 NPC 對話 **不預設**整窗攔截；各面板自管 `mouse_filter` |
| **座標系** | **360×640 設計座標為主**；與家園構圖對齊時 **≤1 個錨點** SubViewport→螢幕映射；**導引 UI（光球→戰鬥 Tab）** → **MainShell／root 錨點** | **SubViewport 世界／場景錨點**；與農格、按鈕位置一致 |
| **資料** | 與 B **同一套 `NpcResource`**（動畫鍵、音效鍵、外觀） | 同左；差在 **實例父節點與生命週期** |
| **願景對照（序幕）** | 見下節「僅 A」清單 | 序幕願景 **不走 B**；B 對應地平線 Q 版、瀑布小鳥 Ambient、可關閉大立繪等 |

---

## 3. 序幕願景清單 ↔ 僅 **劇場線 A**（避免實作只記堆疊漏鏡頭）

以下皆預設在 **A**：演員在 **`LAYER_THEATER_DIM`（117）之上**；家園由 Shield **鎖點擊**。**劇場時** `NpcDialogueUI` 內建 `Dim` 須關閉／移走，否則視覺上會變成「Dim 在演員上」（§4.1）。

| 願景片段 | 呈現／節點 | 輸入／導播備註 |
|----------|------------|----------------|
| 台詞「你終於醒了…」後 **媽媽漸顯** | 演員層媽媽 `modulate`／timeline | 與對話步驟對齊；媽媽 **不被 Dim 糊死** |
| 「快來吃早餐」**食物1／2 彈出**在媽媽上 | 演員層道具（建議 **Control** 可點區） | **可各自點** → 彈跳消失；**點繼續** → 導播一併收場（同一狀態機／步驟表） |
| 「妹妹去抓寵…」**嘟嘟汪**、媽媽擔心動畫、媽媽右移；嘟嘟在左後方 **go** | 演員層媽媽＋嘟嘟；動畫鍵來自 `NpcResource` | 位置用 **設計座標** 或 **單錨點** 微調 |
| 「她很厲害…」媽媽擔心、嘟嘟 **roll** | 同上 | 與台詞行同步 |
| 「去幫媽媽看…」媽媽鼓勵後 **右移出＋淡出**；嘟嘟 **idle** 留原處 | 演員層 tween | — |
| 嘟嘟台詞＋ **bark** 動畫＋ **bark 音效**；再 bark；**trans** 後移除 | 演員層＋音效 | 移除節點生命週期由導播收 |
| **lightball** 拋物線飛向 **底欄戰鬥按鈕**，近端縮小、到點移除；原戰鬥箭頭可先藏 | **演員或特效層**＋**MainShell 錨點**（`TabBattle` 全域位置） | **不**依賴 SubViewport 內座標 |

---

## 4. 設計附件：由底到頂 Canvas 堆疊（開會用）

邏輯順序 **由底 → 頂**（五層）；**②～④** 對應 `PresentationDirector` 常數 **`116`／`117`／`118`**（見附錄）；**⑤** 為 `LAYER_DIALOGUE`（`120`）。插入或改數字時依 `SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md` §4 **同步規則**。

```mermaid
flowchart BT
  L1["① 底：MainShell 內容槽 — SubViewport 內家園<br/>（非獨立 CanvasLayer；layer 0 帶）"]
  L2["② InputShield — layer 116 · LAYER_THEATER_INPUT_SHIELD<br/>全螢幕透明 STOP"]
  L3["③ Dim — layer 117 · LAYER_THEATER_DIM<br/>全螢幕 IGNORE"]
  L4["④ 演員 — layer 118 · LAYER_THEATER_ACTORS<br/>媽媽／食物／嘟嘟／lightball…"]
  L5["⑤ 對話 UI — layer 120 · LAYER_DIALOGUE<br/>木框／下一步 局部 STOP"]
  L1 --> L2
  L2 --> L3
  L3 --> L4
  L4 --> L5
```

**讀圖口訣**：① 被壓暗的是「背景那一層」；④ 的媽媽／道具是觀眾主要看清的層；② 負責「田點不到」；③ 不負責擋輸入。

### 4.1 實作前必讀：`NpcDialogueUI` 內建 Dim 與 `layer` 120 的衝突

**現況**：`NpcDialogueUI`（`scenes/ui/NpcDialogueUI.tscn`）子樹含 **全屏 `Dim` `ColorRect`**，且整棵對話 UI 掛在 **`LAYER_DIALOGUE`（120）**。

**因此**：只要劇場時該 `Dim` 仍 **可見／可繪製**（`visible`、`modulate.a`、或等同效果），它就會畫在 **`LAYER_THEATER_ACTORS`（118）之上**，與「壓暗只由 117 負責、演員在 Dim 之上」的設計**衝突**。

**實作劇場帶時必擇一（PR／第三欄須寫清採哪條）**：

| 選項 | 作法 | 取捨 |
|------|------|------|
| **A（建議）** | 劇場模式：**關掉或移走**對話樹內建 `Dim`（`visible = false`、`modulate.a = 0`、場景拆「無 Dim 版」、或程式只建立無 Dim 變體）；**全屏壓暗只走 117** `LAYER_THEATER_DIM`。 | 與五層堆疊、序幕願景一致。 |
| **B（不建議）** | 暫時仍用對話樹裡舊 `Dim` 當唯一壓暗。 | **無法**同時滿足「演員在畫面上高於該 Dim」——除非把演員改掛 **120 以上**（又與「木框在 120 蓋演員下緣」等編排打架）。 |

**層級順序確認（與程式現況一致）**：`116 → 117 → 118 → 120 → 125`；**眼皮（125）高於對話（120）**。

**輸入（延續共識）**：木框在 120、演員在 118 時，**木框區域蓋住演員下緣**屬合理編排；但若 **`LAYER_DIALOGUE` 這層仍是「整屏根節點 `STOP`」**，仍會吃掉 **118 上食物**的點擊——劇場／可點道具時，對話樹宜 **根節點 `IGNORE`**，只在 **木框／下一步／明確道具** 上使用 **`STOP`**（第三欄務必填實際 `mouse_filter` 與命中區）。

**一句話結論（PR 必驗）**：**劇場時禁用對話 UI 內建 Dim，全屏壓暗專用 `LAYER_THEATER_DIM`（117）。**

---

## 5. 家園內三類節點（語意補充，與本表關係）

| 類別 | 掛載 | 與 A／B |
|------|------|---------|
| **Ambient**（瀑布、小鳥、地平線 Q 版等） | **B**：SubViewport 內，與農田同座標系 | 不升級到劇場演員層除非明確要跨全窗 |
| **可互動 NPC／大立繪疊加** | **B**：家園子樹或分頁內 CanvasLayer | 關閉即隱藏；不預設全屏 Dim |
| **交易**（小卡旁／全屏 Modal） | **B** 為主；若產品標成「劇場」則改走 **A** | 全屏交易頁＝明確模式，避免與「點空白關媽媽」混淆 |

---

## 6. 附錄：`/root` 劇場 CanvasLayer 常數 ↔ 契約一覽（查 log／除錯）

**第三欄（PR／實作回填）應至少包含**：建立該層的 **腳本路徑與函式**（或 `create_canvas_layer` 呼叫點）、**`CanvasLayer` 節點名**、父節點（一律為 `PresentationDirector` 子節點時註明）、**`mouse_filter` 策略**（`STOP`／`IGNORE`／局部）、**進樹／出樹時機**（Autoload `ready`、劇場 `enter`／`exit`）、**是否蓋到頂欄／底欄**、與 **序幕／劇本步驟** 的對應（可簡寫步驟 id）。合併進主分支時可內嵌於 PR 說明，並在下表更新摘要或留「見 PR #___」。

| layer | `PresentationDirector` 常數 | PR／實作回填（第三欄；合併主線時更新） |
|------|------------------------------|--------------------------------------|
| 115 | `LAYER_WAKE_OVERLAY` | 現況：`NpcDialoguePresenter._play_eyelid_open` → `WakeOverlayHost` |
| 116 | `LAYER_THEATER_INPUT_SHIELD` | **`NpcDialoguePresenter._theater_begin`** → `TheaterInputShieldLayer` → `TheaterInputShield`（全屏透明 `ColorRect`、`STOP`）。**進**：`_run_mom_opening_sequence` 開頭；**出**：`_theater_end`。蓋整窗含底欄。 |
| 117 | `LAYER_THEATER_DIM` | **`_theater_begin`** → `TheaterDimLayer` → `TheaterDim`（`Color(0,0,0,0.45)`、`IGNORE`）。**可見**：`_theater_begin` 結尾即 `_theater_set_dim_visible(true)`（含眼皮）；**出**：`_theater_end`。劇場唯一全屏壓暗。 |
| 118 | `LAYER_THEATER_ACTORS` | **`_theater_begin`** → `TheaterActorsLayer` → `TheaterActorsRoot`（`Node2D`）。**`MomNpc`**：眼皮後 `reparent(TheaterActorsRoot, keep_global=true)`；**出**：`_theater_end` 還原至 `HomesteadScene`。食物／嘟嘟／光球待同一根下掛。 |
| 119 | *（保留）* | *插入新層前：先佔用本列並改 `PresentationDirector` + §4 契約表 + 本附錄。* |
| 120 | `LAYER_DIALOGUE` | **`_ready`**：`NpcDialogueLayer` 子節點順序（底→頂）`TheaterTapThrough`（全屏 `STOP`，劇場時 `visible=true`）→ `NpcDialogueUI`。劇場時 **`NpcDialogueUI.set_theater_mode(true)`**：內建 `Dim` 關、根 `IGNORE`、木框 `STOP`；點空白由 `TheaterTapThrough.gui_input` → `advance_from_outside_tap`（見 §4.1）。 |
| 125 | `LAYER_EYELID_FX` | 現況：`NpcDialoguePresenter._play_eyelid_open` → `EyelidFxLayer` |

> **眼皮（125）高於對話（120）** 為現有程式事實；劇場 116–118 仍 **低於** 對話層，故對話木框可蓋演員；若產品要「某步演員蓋住木框」，屬例外，須另開層或改子樹 `z_index` 並更新契約。

---

## 7. 附錄：可貼進 PR 的草稿（改 layer／新增劇場節點時）

複製下列空白範本到 PR 描述，填完即滿足第三欄契約。

```markdown
## PresentationDirector / 劇場層

- [ ] `managers/PresentationDirector.gd` 常數已更新（若改數字）
- [ ] `docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md` §4 表格已同步
- [ ] `docs/THEATER_VS_HOMESTEAD_LINES.md` §6 附錄第三欄已回填或已附連結
- [ ] **必驗**：劇場進行中 **`NpcDialogueUI` 內建全屏 `Dim` 已禁用**；全屏壓暗**僅**由 `LAYER_THEATER_DIM`（117）繪製（§4.1）
- [ ] **必驗（可點道具時）**：對話樹 **`mouse_filter`** 已對齊共識（根 `IGNORE`、木框／下一步／道具 `STOP`），不吞 118 食物點擊

### 變更摘要
（例：新增 `LAYER_THEATER_ACTORS` 實例掛載點、或將 Dim 自對話場景拆至 layer 117）

| 常數 | layer | 節點名 | 建立位置（檔案:函式） | mouse_filter | 進樹／出樹 | 蓋底欄？ | 對應劇本／步驟 |
|------|-------|--------|----------------------|--------------|-----------|----------|----------------|
| … | … | … | … | … | … | … | … |
```

---

## 8. 修訂紀錄

| 日期 | 摘要 |
|------|------|
| 2026-04-12 | 初版＋**實裝／迭代**：116–118＋120 TapThrough／§4.1／§6；117 **與眼皮同期**亮；`opening_doodoo` 不切分頁改 **`apply_opening_prologue_battle_hint`**；嘟嘟／光球／bark；`NpcDialogueUI` 木框 `STOP`；序章結束 `MomNpc` 還位 **`visible=false`**。 |
