extends RefCounted

## 戰鬥演出用狀態基底：把動畫／Tween 決策從 PetAnimController 拆出。
## 不使用 class_name，改以路徑 extends，避免與 PetAnimController 的 preload 互相卡住解析。

var _host: Node2D


func _init(host: Node2D) -> void:
	_host = host


func enter(_prev: RefCounted) -> void:
	pass


func exit(_next: RefCounted) -> void:
	pass
