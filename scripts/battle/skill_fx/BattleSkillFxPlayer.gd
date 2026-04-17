extends Node
class_name BattleSkillFxPlayer

## 戰鬥內技能特效入口：程序化模板與三軌手繪序列。掛在 `BattleScene`，預設父節點為 `BattlefieldRoot`。

@export var battlefield_root_path: NodePath = NodePath("../BattlefieldRoot")


func _battlefield() -> Node2D:
	var n := get_node_or_null(battlefield_root_path)
	return n as Node2D if n is Node2D else get_parent() as Node2D


## 在世界座標播放內建程序化特效，回傳節點以便必要時提前 `queue_free()`。
func spawn_procedural_by_id(template_id: String, world_pos: Vector2, facing: Vector2 = Vector2.RIGHT) -> SkillFxProceduralRunnerNode:
	var parent := _battlefield()
	if parent == null:
		push_warning("BattleSkillFxPlayer: no battlefield parent")
		return null
	var tpl := SkillFxProceduralLibrary.make_template(template_id)
	var node := SkillFxProceduralRunnerNode.new()
	node.name = "SkillFxProc_%s" % template_id
	parent.add_child(node)
	node.global_position = world_pos
	node.setup(tpl, facing)
	return node


## 以自訂模板播放程序化特效。
func spawn_procedural_template(tpl: SkillFxProceduralTemplate, world_pos: Vector2, facing: Vector2 = Vector2.RIGHT) -> SkillFxProceduralRunnerNode:
	var parent := _battlefield()
	if parent == null or tpl == null:
		return null
	var node := SkillFxProceduralRunnerNode.new()
	node.name = "SkillFxProc_%s" % tpl.template_id
	parent.add_child(node)
	node.global_position = world_pos
	node.setup(tpl, facing)
	return node


## 播放三軌手繪動畫（非同步 coroutine，請以 `await` 呼叫）。
func play_anim_tracks(res: SkillFxAnimTracksResource, world_pos: Vector2) -> void:
	var parent := _battlefield()
	if parent == null or res == null:
		return
	var player := SkillFxAnimPipelinePlayer.new()
	player.name = "SkillFxAnimPipeline"
	parent.add_child(player)
	player.global_position = world_pos
	await player.play_and_finish(res)
