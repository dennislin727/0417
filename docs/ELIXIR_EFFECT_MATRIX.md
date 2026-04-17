# Elixir Effect Matrix（靈藥效果對照）

此表對應 `data/items/crafted_goods/` 的 24 個靈藥，作為戰前 Buff 參數落地基準。  
目前 `BuffSystem` 已支援欄位（資料層）：

- `damage_pct`
- `damage_reduction_pct`
- `cc_duration_pct`
- `crit_rate_flat`
- `cooldown_reduction_pct`
- `hp_max_pct`
- `regen_pct_per_sec`
- `regen_duration_sec`
- `control_immunity_sec`
- `atk_speed_pct`
- `status_resist_pct`
- `evade_chance_pct`
- `on_hit_burst_pct`
- `stagger_resist_pct`
- `party_regen_pct_per_sec`
- `all_stats_pct`
- `random_dual_buff`
- `random_pool`

> 註：部分欄位雖已進入 `BuffSystem` 回傳結構，但戰鬥端是否實際生效，仍需由戰鬥計算層逐項接線。

---

## 1) 先可直接落地（只用現有欄位）

| item_id | 道具名 | 建議 `buff_profiles[item_id]` |
|---|---|---|
| `sunflare_adrenaline` | 燃燒萃取液 | `{ "damage_pct": 0.18 }` |
| `resonance_metallic_syrup` | 共鳴糖漿 | `{ "damage_pct": 0.12, "crit_rate_flat": 0.08 }` |
| `emerald_scale_shield_brew` | 守護盾水 | `{ "damage_reduction_pct": 0.22 }` |
| `mirror_note_concerto` | 鏡律共振水 | `{ "crit_rate_flat": 0.12 }` |
| `frost_fire_harmony_dew` | 冷熱和諧露 | `{ "damage_pct": 0.10, "damage_reduction_pct": 0.10 }` |
| `emerald_steel_fortificator` | 鋼玉強韌劑 | `{ "damage_reduction_pct": 0.16 }` |
| `void_magma_pressure` | 虛空熱壓精華 | `{ "damage_pct": 0.20 }` |
| `fantasy_sun_nectar` | 幻日聖蜜 | `{ "damage_reduction_pct": 0.18 }` |
| `crystal_vine_glaze` | 翠鑽蔓延汁 | `{ "damage_reduction_pct": 0.15 }` |
| `dessert_tonic` | 糖霜靈藥（舊） | `{ "damage_pct": 0.08, "crit_rate_flat": 0.04 }` |

---

## 2) 戰鬥端待接效果（資料欄位已備妥）

| item_id | 道具名 | 敘事效果 | 建議對應欄位（範例） |
|---|---|---|---|
| `aurora_chrono_elixir` | 極光靈藥 | 技能冷卻縮短 | `cooldown_reduction_pct: 0.25` |
| `pulsing_thorn_vitality` | 荊棘紅藥 | 生命上限提升 | `hp_max_pct: 0.25` |
| `glass_slime_regeneration` | 再生甘露 | 持續群補 | `regen_pct_per_sec: 0.02`、`regen_duration_sec: 12` |
| `unyielding_bone_essence` | 剛毅藥粉 | 免疫擊飛/暈眩 | `control_immunity_sec: 8` |
| `phantom_wind_nectar` | 急速露露 | 攻速提升 | `atk_speed_pct: 0.25` |
| `void_starfall_panacea` | 全能密劑 | 隨機雙增益 | `random_dual_buff: true`、`random_pool: [...]` |
| `moonlight_steel_heart_ointment` | 意志軟膏 | 異常抗性提升 | `status_resist_pct: 0.40` |
| `mirrored_mist_ghost_jelly` | 虛像果凍 | 受擊偏移減傷 | `evade_chance_pct: 0.18` 或 `damage_reduction_pct: 0.18` |
| `dream_fire_burst_powder` | 爆發鬆餅粉 | 揮砍爆發 | `damage_pct: 0.16`、`on_hit_burst_pct: 0.10` |
| `abyssal_magma_tonic` | 深海補品 | 難以擊倒 | `stagger_resist_pct: 0.50` |
| `rainbow_silk_fizz` | 蘇打甘露 | 全隊持續治療 | `party_regen_pct_per_sec: 0.015` |
| `ancient_sunlight_essence` | 萬靈精華 | 全面強化 | `all_stats_pct: 0.15` 或拆到多欄位 |
| `thorn_gear_pulse_oil` | 機音律動油 | 持續修復 | `regen_pct_per_sec: 0.015`、`damage_reduction_pct: 0.08` |
| `glass_bone_marrow` | 琉璃骨髓萃取 | 心智穩定抗負面 | `status_resist_pct: 0.35` |
| `sub_zero_time_glaze` | 冰鎮凍露 | 連段順暢（CD/攻速） | `cooldown_reduction_pct: 0.12`、`atk_speed_pct: 0.12` |

---

## 3) 實作建議（最小改動）

1. 保留 `buff_profiles` 作為覆寫入口（優先覆寫預設 profile）。  
2. 戰鬥層逐項接入新欄位（例如 `atk_speed_pct`、`hp_max_pct`、`status_resist_pct`）。  
3. 戰鬥前 UI 顯示「已生效欄位」與「開發中效果」兩段，避免誤解。  
4. 等戰鬥層接完後，再將 24 個靈藥效果全部標記為已實裝。  

