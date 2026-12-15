class_name LeaderTile
extends Button

## One recruited leader on the table, as a tile of its effect (LD8b), as
## `CardTile` is for a built card.
##
## **Every leader prints its effect in the same place**: the pale strip under
## its name, above the Greek key border, its icons centred. One cut, `CUT`,
## holds every Standard leader's icons -- checked on a sheet of all 34
## strips, the widest being the seven-colour set -- so no measuring tool is
## needed, as `CardTile` needs one for cards whose bands differ. An
## `AtlasTexture` shows that part of the face.
##
## **Hover previews, a tap opens**, as a card tile: the tooltip names the leader
## and what it does; a tap asks for the large view, `leader_chosen`.

signal leader_chosen(leader: LeaderData)

## The icons on the 300x465 faces: under the name, above the key border.
const CUT := Rect2(45, 30, 210, 82)

var _leader: LeaderData = null
var _art := TextureRect.new()


func _init() -> void:
	theme_type_variation = &"ArtButton"
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_art)
	pressed.connect(_on_pressed)


func show_leader(leader: LeaderData) -> void:
	_leader = leader
	_art.texture = tile_texture(leader)
	tooltip_text = tooltip_for(leader)


func leader() -> LeaderData:
	return _leader


func art() -> TextureRect:
	return _art


## Width over height of every leader tile.
static func aspect() -> float:
	return CUT.size.x / CUT.size.y


## The tile's picture: `CUT` of the leader's face. Null for no leader.
static func tile_texture(leader: LeaderData) -> AtlasTexture:
	if leader == null or leader.art == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = leader.art
	atlas.region = CUT
	return atlas


## "Caesar: 2 shields." -- the name and what it does.
static func tooltip_for(leader: LeaderData) -> String:
	if leader == null:
		return ""
	return "%s: %s" % [leader.title, " ".join(DisplayNames.effect_lines(leader.effects))]


func _on_pressed() -> void:
	if _leader != null:
		leader_chosen.emit(_leader)
