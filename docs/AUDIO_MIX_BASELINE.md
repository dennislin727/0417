# Audio Mix Baseline

本文件提供家園/序章目前可用的音量標竿，目標是：
- 操作回饋清楚，但不刺耳
- 劇情對話可聽清楚
- 後續新音效可快速對齊同一尺度

## 1) 建議 Bus 基準 (Godot)

建議先建立以下 Audio Bus（若尚未建立可先沿用 Master，再逐步拆分）：

- `Master`: `0 dB`（最終總控，避免長期超過 0 dB）
- `BGM`: `-16 dB`（建議工作區間 `-18 ~ -14 dB`）
- `UI`: `-10 dB`
- `SFX`: `-8 dB`
- `Voice`: `-4 dB`

若暫時不拆 Bus，可用 `AudioStreamPlayer.volume_db` 先做到接近上述比例。

## 2) 對話 Ducking（建議）

劇情/對話進行時：
- `BGM` 降到 `-20 dB` 左右
- 對話結束後在 `0.25 ~ 0.4s` 回到原本音量

這樣可避免台詞被 BGM 掩蓋。

## 3) 目前專案已接音效清單（現況）

### 3.1 Homestead 點擊（已降低）

- `res://assets/sfx/farm/sfxuihomestead_click_01.MP3`
- `res://assets/sfx/farm/sfxuihomestead_click_02.MP3`
- `res://assets/sfx/farm/sfxuihomestead_click_03.MP3`

觸發點：
- 未成熟作物點擊（sprout/jelly）
- 倉庫背包道具格、空格點擊

現況音量：
- 程式內已固定 `-8 dB`

### 3.2 作物拔起

- `res://assets/sfx/farm/resassetssfxfarmcrop_pull_01.mp3`

觸發點：
- 拖曳/單格採收
- 一鍵收成（整批只播一次）

現況音量：
- 單次：`0 dB`
- 一鍵收成多株時：依數量自動衰減，最低到 `-8 dB`

### 3.3 播種/成熟鏈

- `res://assets/sfx/farm/fx_farm_seed_scatter.mp3`
- `res://assets/sfx/farm/sfx_farm_sprout_1.MP3`
- `res://assets/sfx/farm/sfx_farm_sprout_2.MP3`
- `res://assets/sfx/farm/sfx_farm_sprout_3.MP3`

現況音量：
- 預設 `0 dB`（後續可視聽感再下修 `2~4 dB`）

### 3.4 序章嘟嘟叫聲

- `res://assets/sfx/doodoo/dog_barking.mp3`

現況音量：
- 預設 `0 dB`

## 4) 新音效對齊規則（快速版）

新增音效時先按類別套以下初值：

- `UI 點擊/輕觸`: `-10 ~ -8 dB`
- `一般操作 SFX`（播種、採收、切頁）: `-8 ~ -6 dB`
- `角色叫聲/特徵 SFX`: `-6 ~ -3 dB`
- `BGM`: `-18 ~ -14 dB`

若聽感衝突，優先順序：
1. 保台詞可懂（先降 BGM）
2. 保操作可感知（UI/SFX 不要低於 `-12 dB`）
3. 避免瞬間疊音（批次事件只播一次或做衰減）

## 5) 備註

- 倉庫開啟/入倉 bounce 音效目前已移除（保留視覺彈跳）。
- 後續若要再開啟，建議先以 `-12 dB` 起跑，再依實機聽感調整。

## 6) Audio QA Checklist（每次加音效都跑一次）

- [ ] **可聽見**：在一般遊玩音量下，該音效能被辨識，不會被 BGM 吃掉。
- [ ] **不刺耳**：連點/連續觸發 5 次，耳感不會尖銳或疲勞。
- [ ] **不炸音**：批次事件（如一鍵收成）不會因疊加造成明顯爆量。
- [ ] **對話清楚**：劇情/對話期間，台詞仍明確可懂（必要時啟用 BGM ducking）。
- [ ] **類別一致**：新音效音量落在本文件同類型建議區間（UI/SFX/Voice/BGM）。
