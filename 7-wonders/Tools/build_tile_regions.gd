extends SceneTree

## Builds res://Data/Cards/tile_regions.tres: for every card, the part of its
## face a tile shows -- its effect's icons, **centred**, with the same margin of
## the card's own colour all round, as Board Game Arena's tiles are (PL3c, and
## centred at the owner's asking, 2026-09-25). Run headless:
##
##   godot --headless --path <project> --script res://Tools/build_tile_regions.gd
##
## **Edit this file, not the .tres** -- the next run overwrites it. Run it again
## whenever card art changes. `city_tiles_test` measures a sample of cards
## afresh with `measure()` and fails if the file disagrees.
##
## How the cut is found:
##   * **the card's colour band, card by card.** The faces were cut from
##     scanned sheets, so each sits a few pixels higher or lower (its band
##     starts anywhere from row 13 to 26). The band is read down the card's
##     left edge, where no icon ever is: the rows whose colour stays close to
##     its middle's. The name banner hangs `BANNER` rows into it.
##   * **the icons inside it.** Each row's background is the **median** colour
##     of that row -- the icons cover less than half of any row, so the median
##     is always background, and it follows the band's shading. A column (a row)
##     is content where at least `MIN_HITS` of its pixels differ from their
##     row's background by more than `DIFF`. Only columns from `EDGE` (the
##     card's darker border) to `EFFECT_END` (the chain symbols start right of
##     it) are searched.
##   * **the cut, around them**: `CardTile.CUT_HEIGHT` tall on all but three
##     cards (whose effects fill their band, and get all of it), so
##     every tile shows its icons at one scale; `PAD` either side, and never
##     narrower than it is tall, so one icon is a square; the icons in its
##     middle both ways -- moved only if that would leave the band.
## Tuned by eye on a sheet of all 80, 2026-09-25.

const OUT := "res://Data/Cards/tile_regions.tres"
const EDGE := 12
const EFFECT_END := 250
const DIFF := 0.30
const MIN_HITS := 3
const PAD := 6
## The left edge read for the band: inside the border's shading, left of any icon.
const EDGE_STRIP := Vector2i(2, 11)
const EDGE_DIFF := 0.2
## A row known to be inside every band, and how far the name banner reaches in.
const BAND_MIDDLE := 70
const BANNER := 10
## The Greek key's first rows still read as band colour down the left edge.
const KEY := 4


func _initialize() -> void:
	var regions := TileRegions.new()
	var off_centre: Array[String] = []
	for card: CardData in DeckBuilder.load_all_cards():
		var region := measure(card.art)
		regions.regions[card.id] = region
		var icon := icon_rect(card.art)
		var slack := absf(region.get_center().y - icon.get_center().y)
		if slack > 1.0 or icon.size.y > region.size.y:
			off_centre.append("%s (%.1f)" % [card.id, slack])
	var err := ResourceSaver.save(regions, OUT)
	print("build_tile_regions: %d cards, saved %s (%s)" % [regions.regions.size(), OUT, error_string(err)])
	print("  moved off centre to stay in the band: %s" % (", ".join(off_centre) if not off_centre.is_empty() else "none"))
	quit(0 if err == OK else 1)


## The tile's rect inside the card's face, for `art` -- the whole band if
## nothing stands out.
static func measure(art: Texture2D) -> Rect2:
	var image := _pixels(art)
	var rows := band_rows(image)
	var icon := _icon_in(image, rows)
	if not icon.has_area():
		return CardTile.BAND
	# The few effects taller than the cut (a Bazar's card, arrows and coin)
	# take their band's whole height rather than lose their tips.
	var height := mini(maxi(int(CardTile.CUT_HEIGHT), icon.size.y + 2), rows.y + 1 - rows.x)
	var width := maxi(icon.size.x + 2 * PAD, height)
	var x := clampi(icon.position.x - (width - icon.size.x) / 2, 0, image.get_width() - width)
	var y := clampi(icon.position.y - (height - icon.size.y) / 2, rows.x, rows.y + 1 - height)
	return Rect2(x, y, width, height)


## The icons' own bounds on `art`: what `measure` centres.
static func icon_rect(art: Texture2D) -> Rect2:
	var image := _pixels(art)
	return Rect2(_icon_in(image, band_rows(image)))


## The first and last rows of `image`'s colour band a cut may use: under the
## name banner, above the Greek key.
static func band_rows(image: Image) -> Vector2i:
	var middle := _edge_colour(image, BAND_MIDDLE)
	var top := BAND_MIDDLE
	while top > 0 and _distance(_edge_colour(image, top - 1), middle) < EDGE_DIFF:
		top -= 1
	var bottom := BAND_MIDDLE
	while bottom < image.get_height() - 1 and _distance(_edge_colour(image, bottom + 1), middle) < EDGE_DIFF:
		bottom += 1
	return Vector2i(top + BANNER, bottom - KEY)


static func _icon_in(image: Image, rows: Vector2i) -> Rect2i:
	var column_hits := PackedInt32Array()
	column_hits.resize(EFFECT_END)
	var row_hits := PackedInt32Array()
	row_hits.resize(rows.y + 1)
	for row in range(rows.x, rows.y + 1):
		var background := _row_median(image, row)
		for col in range(EDGE, EFFECT_END):
			if _distance(image.get_pixel(col, row), background) > DIFF:
				column_hits[col] += 1
				row_hits[row] += 1
	var left := _first_hit(column_hits, EDGE, EFFECT_END, 1)
	var right := _first_hit(column_hits, EFFECT_END - 1, EDGE - 1, -1)
	var top := _first_hit(row_hits, rows.x, rows.y + 1, 1)
	var bottom := _first_hit(row_hits, rows.y, rows.x - 1, -1)
	if left < 0 or top < 0:
		return Rect2i()
	return Rect2i(left, top, right - left + 1, bottom - top + 1)


## The first index from `from` towards `to` (exclusive) with `MIN_HITS`; -1 if none.
static func _first_hit(hits: PackedInt32Array, from: int, to: int, step: int) -> int:
	for index in range(from, to, step):
		if hits[index] >= MIN_HITS:
			return index
	return -1


static func _pixels(art: Texture2D) -> Image:
	var image := art.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGB8)
	return image


static func _edge_colour(image: Image, row: int) -> Color:
	var sum := Color(0, 0, 0)
	for col in range(EDGE_STRIP.x, EDGE_STRIP.y):
		sum += image.get_pixel(col, row)
	return sum / float(EDGE_STRIP.y - EDGE_STRIP.x)


static func _distance(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


static func _row_median(image: Image, row: int) -> Color:
	var reds := PackedFloat32Array()
	var greens := PackedFloat32Array()
	var blues := PackedFloat32Array()
	for col in range(EDGE, EFFECT_END):
		var c := image.get_pixel(col, row)
		reds.append(c.r)
		greens.append(c.g)
		blues.append(c.b)
	reds.sort()
	greens.sort()
	blues.sort()
	var middle := reds.size() / 2
	return Color(reds[middle], greens[middle], blues[middle])
