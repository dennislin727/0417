# 可視化直覺編輯盤點（起步期）

範圍：`D:\2026monsterroad\新遊戲專案`  
目的：把「已可視化」與「尚未可視化」一次拉出來，給工程師先改。

---

## 結論先看（給決策）

- 現況偏 **UI 驅動**，不是舊案那種 **世界 2D 直覺擺場景**。
- 已有部分可視化基礎（`Marker2D`、`@export`、場景分層），但缺少：
  - `Area2D` / `CollisionShape2D` / `CollisionPolygon2D` 的互動空間可視化
  - `@tool` 編輯器即時預覽（目前幾乎沒有）
  - 可在場景中直接看到「怪物/作物/互動範圍/文字錨點」的完整工作流
- 建議先做 **P0 三件事**（見下方「優先修正清單」），能最快回到你要的合作手感。

---

## 一、各場景盤點（可視化程度）

## 1) `scenes/HomesteadScene.tscn`（目前最接近可視化）

- 已有
  - `PetArea`（多隻 `AnimatedSprite2D`）可直接看位置。
  - `FarmGrid/Grid/PlotPoint1..4` 用 `Marker2D` 可視化格點。
  - `FarmGrid.gd` 有 `@export plot_points` / `plot_stem_counts` / 材質貼圖參數，偏 Inspector 友善。
- 缺口
  - （已補第一版）`FarmGrid` 已改掛 `Node2D`，農地脫離 `FarmPanel/FarmMargin` UI 容器，改為 `FarmWorld` 世界座標流。
  - （已補第一版）每格已生成 `Area2D + CollisionShape2D`（`SlotArea_*`），採收/播種半徑可視化可調。
  - （已補強）格位改為 `FarmPlotSlot.tscn` 實例（`PlotSlot1..4`），可在場景樹直接選取與調整。
  - 作物「每株皆為可獨立拖曳的場景節點」尚未完成（目前仍由 `FarmGrid` 依 slot 資料動態生成）。

## 2) `scenes/BattleScene.tscn`（半可視化）

- 已有
  - 角色槽位 (`Enemy1~3`, `Ally1~3`) 是場景節點，位置可拖可看。
  - `BattleManager.gd` 大量 `@export NodePath`，可在 Inspector 綁定流程節點。
  - `BackpackTarget` 使用 `Marker2D`，掉落吸附目標可視化。
- 缺口
  - （已補第一版）新增 `EnemyHitArea` / `AllyHitArea` 與 `BattleDebugLayer`，可視化命中區與技能落點。
  - 角色細部命中判定仍有一部分在程式，後續可再把各技能範圍拆成場景節點。
  - （已修正）`#` 混合命名已改為 `BattlefieldRoot/EnemyFront/Enemy1`、`BattlefieldRoot/AllyFront/Ally1`。

## 3) `scenes/WorldMapScene.tscn`

- 已有
  - 基本 UI 結構可視化（章節按鈕、關卡列表面板）。
- 缺口
  - （已補第一版）新增 `MapPoints/Chapter1~3Point`，章節按鈕改為跟隨 `Marker2D` 點位。
  - 若要支援拖曳地圖或點位熱區，再補 `Area2D` 章節觸發節點。

## 4) `scenes/ShopScene.tscn`

- 已有
  - 幾乎只有 placeholder。
- 缺口
  - 目前是「建置中」文字，尚無可視化商店布局與可互動節點規格。

## 5) `scenes/MainShell.tscn`、`MainMenuScene.tscn`、`SettingsScene.tscn`、`PetUpgradeScene.tscn`

- 已有
  - UI 版面可視化完整，錨點/offset 可直接調。
  - `MainShell.gd` 以 `SubViewport` 固定 360x640，減少子場景拉伸錯位。
- 缺口
  - 屬於 UI 層可視化，不是你想要的「世界 2D 可視化互動」。

---

## 二、腳本層盤點（直覺編輯能力）

- `@export`：有使用，主要在 `FarmGrid.gd`、`BattleManager.gd`、`PetAnimController.gd`、進化系統腳本。
- `@tool`：已補在 `FarmGrid.gd` 與 `BattleDebugLayer.gd`（可在編輯器預覽格點/半徑與戰場 debug 視覺）。
- `Area2D` / `CollisionShape2D` / `CollisionPolygon2D`：戰鬥已補，家園也已補第一版（`FarmGrid` 每格 `SlotArea_*`）。

---

## 三、優先修正清單（工程師先改）

## P0（本週先做，直接改善合作體感）

1. **家園農地改為可視化實體格**（已完成第一版）
   - 每格建立 `Node2D`（或 `Area2D`）子節點，格點、作物、互動範圍都可在場景看見。
   - 保留 `FarmGrid` 邏輯，但把格位來源從純資料陣列改為「場景節點 + fallback」。

2. **補上互動碰撞層**（已完成第一版）
   - 家園至少加入播種/採收 `Area2D + CollisionShape2D`（可調半徑/多邊形）。
   - 後續寵物互動、NPC 觸發沿用同模式，讓互動範圍可視化。

3. **建立一批 `@tool` 預覽點**
   - `FarmGrid.gd`：在編輯器就顯示格點、莖數、成熟預覽占位。
   - `PetAnimController.gd`：至少能在編輯器預覽 idle 動畫與偏移。
   - 目標是「改 Inspector 參數立即看到畫面反應」。

## P1（下一階段）

4. **世界地圖改為點位式**（已完成第一版）
   - 已用 `Marker2D` 代表章節入口，並由 UI 跟隨點位。

5. **戰鬥區補可視化 debug layer**（已完成第一版）
   - 已補 `BattleDebugLayer`：顯示區域框、受擊區、技能落點與角色站位點。

6. **節點命名規範化**（已完成）
   - 已移除 `#` 混合命名，改為 `EnemyFront/Enemy1`、`AllyFront/Ally1` 這種樹狀結構。

---

## 四、你可以直接對工程師說的版本

「這專案現在 UI 可視化有了，但世界 2D 可視化不足。  
請先把家園與互動改回 Godot 場景直覺流：

1) 農地每格要是可見可拖的場景節點，不是只在程式陣列。  
2) 互動範圍要有 `Area2D/CollisionShape2D`，我在編輯器看得到。  
3) 關鍵腳本補 `@tool`，改參數可以即時預覽。  

先把這三件做完，我們後續溝通效率就會回到之前那種順暢感。」  

---

## 五、對照舊案的差異重點（避免誤解）

- 舊案強在「世界節點可視化 + 互動碰撞可視化 + Inspector 調參 + 部分 @tool 預覽」。
- 新案目前強在「UI 分頁與流程管理」，弱在「2D 世界可視化編輯」。
- 不是重做全部，而是先補可視化管線，讓後續功能不會越做越黑盒。

