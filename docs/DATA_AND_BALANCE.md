# 數值與文案外提（手冊 §8.5 補充）

## 序章台詞

- **資料**：`data/dialogue/opening_homestead_prologue.tres`（`OpeningHomesteadPrologueData`）。  
- **程式**：`managers/NpcDialoguePresenter.gd` 僅負責流程與呈現，內文以 Resource 預設值為主，可在編輯器中覆寫 `.tres`。

## 家園 demo 種子

- **旗標**：`scripts/HomesteadScene.gd` 的 `@export var grant_demo_seed_inventory`（**預設 `false`**）。  
- 需在編輯器勾選才會執行 `_seed_test_inventory()`。

## 是否導入「GlobalBalance」式單一數值表

- **現況**：寵物、關卡、道具、作物等 **已** 以 `data/**/*.tres` 與各 `*Resource` 分散承載，戰鬥另有 `battle_config.tres` 等。  
- **評估結論**：短期 **不必** 另造單一 `GlobalBalance` 節點；若未來出現大量跨系統共用係數（例如全遊戲唯讀倍率表），再抽一層 `GlobalBalanceResource` 並在本檔與 `ARCHITECTURE_REBALANCE_PLAYBOOK.md` 註記路徑即可。

## 音訊混音超簡表（快速對齊）

- **BGM**：`-16 dB`（可調區間 `-18 ~ -14 dB`）
- **UI 點擊**：`-10 ~ -8 dB`
- **一般 SFX（播種/採收）**：`-8 ~ -6 dB`
- **角色叫聲（如嘟嘟）**：`-6 ~ -3 dB`
- **Voice（台詞）**：`-4 dB` 目標，需明顯高於 BGM
- **對話中 Ducking**：BGM 暫降到 `-20 dB`，結束後 `0.25~0.4s` 回復
- **批次事件**：同時觸發時「優先單次播放 + 疊加衰減」，避免炸音
- **目前家園點擊音**：程式已壓到 `-8 dB`

完整版本與現有音效清單請見：`docs/AUDIO_MIX_BASELINE.md`
