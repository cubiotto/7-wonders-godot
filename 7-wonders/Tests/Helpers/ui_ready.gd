class_name UiReady
extends RefCounted

## Runs `_ready()` through a scene the way the tree would, for tests that have
## no tree.
##
## A `--script` run is still inside `_initialize()`, so nothing added to the
## root is ever readied (docs/15). A leaf component can be readied with a
## single `notification(NOTIFICATION_READY)`, but a composite cannot: the
## notification reaches only the node it is sent to, so a PlayerAreaView
## readied that way would leave the WonderBoardView and TokenRowView inside it
## un-readied, with their @onready references null and nothing drawn.
##
## This walks the subtree **children first**, the order the real tree uses,
## and readies each node **exactly once** however often it is called. The
## second property matters for anything that adds children at runtime: after
## `TableView.show_table()` builds its seats, calling `make_ready()` on the
## table again readies only the new ones. Readying a node twice would run its
## `_ready()` twice, and every `connect()` in there would fail as already
## connected.

var _readied: Dictionary = {}


func make_ready(node: Node) -> void:
	for child: Node in node.get_children():
		make_ready(child)
	var id := node.get_instance_id()
	if _readied.has(id):
		return
	_readied[id] = true
	node.notification(Node.NOTIFICATION_READY)
