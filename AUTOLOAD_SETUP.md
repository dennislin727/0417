# Godot Autoload Setup (Current Project)

This document reflects the **actual** autoloads used by `新遊戲專案/project.godot`.

## Active Autoload Nodes

Open `Project Settings -> Autoload` and verify entries in this order:

1. `SignalBus` -> `res://managers/SignalBus.gd`
2. `SaveManager` -> `res://managers/SaveManager.gd`
3. `StaminaManager` -> `res://managers/StaminaManager.gd`
4. `StageFlowService` -> `res://managers/StageFlowService.gd`
5. `StageRewardService` -> `res://managers/StageRewardService.gd`
6. `StageCatalog` -> `res://managers/StageCatalog.gd`
7. `DropResolver` -> `res://managers/DropResolver.gd`
8. `BattleFlowRouter` -> `res://managers/BattleFlowRouter.gd`
9. `TutorialManager` -> `res://scripts/ui/TutorialManager.gd`
10. `NpcManager` -> `res://scripts/ui/NpcManager.gd`
11. `QuestManager` -> `res://scripts/ui/QuestManager.gd`

## Why This Order

- `SignalBus` must initialize first for event subscriptions.
- `SaveManager` should be ready before stamina/progression flows start persisting.
- Stage flow chain is ordered as:
  - `StageFlowService` (entry + stamina spend)
  - `StageRewardService` (reward apply + save)
  - `BattleFlowRouter` (scene transition on `stage_started`)
- UI managers come later and subscribe to already-available services.

## Quick Verification

1. Open `project.godot`, confirm `[autoload]` matches this file.
2. Start game from main menu and enter one stage:
   - should consume stamina via `StageFlowService`
   - should emit `stage_started`
   - should transition to `BattleScene` via `BattleFlowRouter`
3. If transition does not happen, check:
   - `BattleFlowRouter` exists in autoload list
   - `BattleScene` contains node named `BattleManager`

## Deprecated Paths

Do not use old root-level paths such as:

- `res://core/signal_bus.gd`
- `res://systems/persistence/save_manager.gd`
- `res://systems/progression/stamina_manager.gd`

These belong to archived legacy snapshot only.
