class_name FitPanel
extends PanelContainer

## A centred popup's panel that shrinks, whole, to fit the screen (X3, phone
## layout, 2026-09-27). The popups were laid out for a 1920x1080 canvas; a
## phone's is about 1046x483 (a Galaxy S25 Ultra, 3120x1440 at 505 dpi, under
## `ScreenFit`), and the card view alone is 852x678 -- its Close and Discard
## buttons drawn off the screen, so a card could not be built at all.
##
## The popup keeps its layout and is drawn smaller. What is scaled is the
## panel's parent, the full-screen `CenterContainer`, about the screen's
## centre -- not the panel: a container resets its children's scale each
## time it lays them out (verified 2026-09-27, the probe's panel stayed at
## 1.0), and the `CenterContainer` sits in a plain control, which does not.
## A scaled control takes taps where it is drawn -- Godot maps input through
## the scale -- so every button still works. Nothing changes where the panel
## already fits: a desktop, a tablet, and most prompts on a phone.

## The share of the screen a panel may fill, leaving the scrim visible.
const MARGIN := 0.96


func _ready() -> void:
	resized.connect(_fit)
	var holder := get_parent() as Control
	if holder != null:
		holder.resized.connect(_fit)
	_fit()


## The scale that fits `panel` inside `screen`: 1 when it already fits, else
## the largest that fits both ways.
static func scale_for(panel: Vector2, screen: Vector2) -> float:
	if panel.x <= 0.0 or panel.y <= 0.0:
		return 1.0
	return minf(1.0, minf(screen.x * MARGIN / panel.x, screen.y * MARGIN / panel.y))


## Measured against the screen, not the holder: a `CenterContainer` grows to
## hold a panel larger than the screen, so its own size is already too big.
## The pivot is then chosen so the panel's centre lands on the screen's.
func _fit() -> void:
	var holder := get_parent() as Control
	if holder == null or not is_inside_tree():
		return
	var screen := get_viewport_rect().size
	var factor := scale_for(size, screen)
	holder.scale = Vector2(factor, factor)
	if factor >= 1.0:
		holder.pivot_offset = Vector2.ZERO
		return
	# In the holder's parent: a point p of the holder is drawn at
	# position + pivot + (p - pivot) * factor. Solved for the pivot that
	# draws the panel's centre at the screen's centre.
	var centre := position + size / 2.0
	var target := (holder.get_parent() as Control).get_global_transform().affine_inverse() * (screen / 2.0) \
		if holder.get_parent() is Control else screen / 2.0
	holder.pivot_offset = (target - holder.position - centre * factor) / (1.0 - factor)
