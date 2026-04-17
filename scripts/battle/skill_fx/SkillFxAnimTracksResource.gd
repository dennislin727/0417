extends Resource
class_name SkillFxAnimTracksResource

## 三軌手繪動畫管線：預警 → 施放 → 命中；每軌可留空或秒數為 0 以跳過。
## 動畫名留空時使用 `SpriteFrames` 的第一個動畫名稱。

@export_group("Telegraph")
@export var telegraph_frames: SpriteFrames
@export var telegraph_animation: String = ""
@export_range(0.0, 10.0, 0.01) var telegraph_sec: float = 0.0

@export_group("Cast")
@export var cast_frames: SpriteFrames
@export var cast_animation: String = ""
@export_range(0.0, 10.0, 0.01) var cast_sec: float = 0.0

@export_group("Impact")
@export var impact_frames: SpriteFrames
@export var impact_animation: String = ""
@export_range(0.0, 10.0, 0.01) var impact_sec: float = 0.0

@export_group("Presentation")
@export var track_modulate: Color = Color(1, 1, 1, 1)
@export var render_z_index: int = 28
