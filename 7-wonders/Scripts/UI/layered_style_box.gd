@tool
class_name LayeredStyleBox
extends StyleBox

## Several style boxes drawn as one, each inset from the edge by its own
## amount: the parchment first, the gold frame over it.
##
## It exists because a `PanelContainer` draws exactly one style box, and the
## look wants two textures from two packs -- the RPG pack's parchment and the
## Fantasy UI Borders' frame, which is one-colour line art tinted gold. A
## script `StyleBox`'s `_draw()` is called by a `PanelContainer` and its
## content margins count, both checked on 4.7.2 before this was written.
##
## The content margins are this box's own (`content_margin_*`), not the
## layers': the frame sits inside the parchment's edge, and what matters is
## how far the content keeps clear of both.
##
## `@tool` so the editor's theme preview draws it too.

## Drawn in order, first at the back.
@export var layers: Array[StyleBox] = []

## How far in from the edge each layer is drawn, by index; missing is 0.
@export var insets: PackedFloat32Array = PackedFloat32Array()


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	for index in layers.size():
		var layer := layers[index]
		if layer != null:
			layer.draw(to_canvas_item, rect.grow(-inset_of(index)))


func inset_of(index: int) -> float:
	return insets[index] if index < insets.size() else 0.0
