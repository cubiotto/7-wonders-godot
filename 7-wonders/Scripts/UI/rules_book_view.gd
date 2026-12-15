class_name RulesBookView
extends Panel

## The rules book (asked for by the owner, 2026-10-11): pages over the screen,
## *How to play* -- the base game in short sections (`RulesGuide`) -- *Chains*
## -- every chain in the game, as card art (`ChainList`) -- and since LD8b2
## *Leaders*: the expansion in short, and every leader with its words.
##
## Opened by *Rules* on the main menu and in the game's *Menu*. It asks
## nothing and changes nothing, so it closes however a player expects: the
## Close button, a tap outside the panel, or `ui_cancel`; never by the wheel
## (`SeatPopup.is_tap()`, found by the owner on the seat view).
##
## Each page is made the first time it is shown and kept, so turning back and
## forth reads the cards once.

signal closed

enum Page { GUIDE, CHAINS, LEADERS }

## How wide a card is drawn in the chain list: three to a link, and links
## side by side, while its name still fits under it.
const CHAIN_CARD_WIDTH := 120.0
const CHAIN_CARD_SIZE := Vector2(CHAIN_CARD_WIDTH, CHAIN_CARD_WIDTH / CardView.ASPECT)
## The page button showing its page is the primary one, as the main menu
## marks its first choice.
const CURRENT_TAB := &"PrimaryButton"
## How wide a leader's words are beside its face on the Leaders page.
const LEADER_WORDS_WIDTH := 300.0
const AGE_NAMES: PackedStringArray = ["", "I", "II", "III"]

@onready var _close: Button = %Close
@onready var _guide_tab: Button = %GuideTab
@onready var _chains_tab: Button = %ChainsTab
@onready var _leaders_tab: Button = %LeadersTab
@onready var _scroll: ScrollContainer = %Scroll
@onready var _page_box: VBoxContainer = %Page

var _page := Page.GUIDE
var _guide_page: VBoxContainer = null
var _chains_page: VBoxContainer = null
var _leaders_page: VBoxContainer = null


func _ready() -> void:
	_close.pressed.connect(close)
	_guide_tab.pressed.connect(show_page.bind(Page.GUIDE))
	_chains_tab.pressed.connect(show_page.bind(Page.CHAINS))
	_leaders_tab.pressed.connect(show_page.bind(Page.LEADERS))
	_refresh()


## Opens on `page`, at its top.
func open(page: Page = Page.GUIDE) -> void:
	visible = true
	show_page(page)


## Idempotent: `closed` is emitted once per close.
func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


func page() -> Page:
	return _page


## Turns to `page`, at its top.
func show_page(page: Page) -> void:
	_page = page
	if _scroll != null:
		_scroll.scroll_vertical = 0
	_refresh()


## The page on show: the guide's, the chains' or the leaders' container.
func page_node() -> VBoxContainer:
	match _page:
		Page.GUIDE:
			return _guide_page
		Page.CHAINS:
			return _chains_page
	return _leaders_page


func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _page_box == null:
		return
	if _page == Page.GUIDE and _guide_page == null:
		_guide_page = _make_guide()
		_page_box.add_child(_guide_page)
	if _page == Page.CHAINS and _chains_page == null:
		_chains_page = _make_chains()
		_page_box.add_child(_chains_page)
	if _page == Page.LEADERS and _leaders_page == null:
		_leaders_page = _make_leaders()
		_page_box.add_child(_leaders_page)
	if _guide_page != null:
		_guide_page.visible = _page == Page.GUIDE
	if _chains_page != null:
		_chains_page.visible = _page == Page.CHAINS
	if _leaders_page != null:
		_leaders_page.visible = _page == Page.LEADERS
	_guide_tab.theme_type_variation = CURRENT_TAB if _page == Page.GUIDE else &""
	_chains_tab.theme_type_variation = CURRENT_TAB if _page == Page.CHAINS else &""
	_leaders_tab.theme_type_variation = CURRENT_TAB if _page == Page.LEADERS else &""


static func _make_guide() -> VBoxContainer:
	var page := _new_page()
	for index in RulesGuide.section_count():
		page.add_child(_heading(RulesGuide.heading(index)))
		page.add_child(_text(RulesGuide.body(index)))
	return page


## The intro, then the links opened in Age I, then Age II's. Age III cards
## open none: there is no age after it.
static func _make_chains() -> VBoxContainer:
	var page := _new_page()
	page.add_child(_text(RulesGuide.CHAINS_INTRO))
	var every := ChainList.all()
	for age: int in [1, 2]:
		var links := ChainList.from_age(every, age)
		if links.is_empty():
			continue
		page.add_child(_heading("From Age %s" % AGE_NAMES[age]))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override(&"h_separation", 24)
		flow.add_theme_constant_override(&"v_separation", 16)
		for link: ChainList.Link in links:
			flow.add_child(_link_row(link))
		page.add_child(flow)
	return page


## The Leaders expansion in short (LD8b2), then every Standard leader by name:
## its face, cost and words, read from its data.
static func _make_leaders() -> VBoxContainer:
	var page := _new_page()
	for index in RulesGuide.leaders_section_count():
		page.add_child(_heading(RulesGuide.leaders_heading(index)))
		page.add_child(_text(RulesGuide.leaders_body(index)))
	page.add_child(_heading("Every leader"))
	page.add_child(_text(RulesGuide.LEADERS_INTRO))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 24)
	flow.add_theme_constant_override(&"v_separation", 16)
	for leader in leaders_by_name():
		flow.add_child(_leader_row(leader))
	page.add_child(flow)
	return page


## Every Standard leader, by name.
static func leaders_by_name() -> Array[LeaderData]:
	var leaders := LeaderDeal.load_standard()
	leaders.sort_custom(func(a: LeaderData, b: LeaderData) -> bool: return a.title < b.title)
	return leaders


## One leader: its face, and beside it its name, cost and words.
static func _leader_row(leader: LeaderData) -> Control:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"InsetPanel"
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	var art := TextureRect.new()
	art.texture = leader.art
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = CHAIN_CARD_SIZE
	row.add_child(art)
	var words := VBoxContainer.new()
	words.custom_minimum_size = Vector2(LEADER_WORDS_WIDTH, 0)
	var title := _heading(leader.title)
	words.add_child(title)
	words.add_child(_text(CardDetailView.leader_cost_text(leader)))
	words.add_child(_text(" ".join(DisplayNames.effect_lines(leader.effects))))
	row.add_child(words)
	frame.add_child(row)
	return frame


## One link: the card that opens it, an arrow, every card it makes free.
static func _link_row(link: ChainList.Link) -> Control:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"InsetPanel"
	frame.tooltip_text = ChainList.link_text(link)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.add_child(_card(link.from))
	var arrow := ThemeIcon.new(&"chain")
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(arrow)
	for card: CardData in link.to:
		row.add_child(_card(card))
	frame.add_child(row)
	return frame


## A card's art at `CHAIN_CARD_SIZE`, its name under it.
static func _card(card: CardData) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4)
	var art := TextureRect.new()
	art.texture = card.art
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = CHAIN_CARD_SIZE
	column.add_child(art)
	var title := Label.new()
	title.text = card.title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(CHAIN_CARD_WIDTH, 0)
	column.add_child(title)
	return column


static func _new_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override(&"separation", 12)
	return page


static func _heading(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"ColumnHeader"
	label.text = text
	return label


static func _text(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


## A press that reached the root missed the panel: close. Only a real tap;
## a wheel turn passed up from a page at its end is not one.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and SeatPopup.is_tap(button):
		close()
		accept_event()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()
