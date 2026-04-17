extends Resource
class_name NpcResource

@export var npc_id: String = ""
@export var display_name: String = ""

# 與 Pet/Monster 一樣以資源路徑驅動動畫，方便量產 NPC。
# 手編 `SpriteFrames`（例如 `data/npc/doodoo_spriteframes.tres`）會綁大量 PNG 路徑；檔名或目錄變更後請在編輯器重存或工具重產。
@export_file("*.tres") var sprite_frames_path: String = ""
@export var default_animation: String = "idle"

# 角色在場景中的基準偏移（可針對不同立繪微調）。
@export var sprite_offset: Vector2 = Vector2.ZERO
@export var z_index: int = 0
