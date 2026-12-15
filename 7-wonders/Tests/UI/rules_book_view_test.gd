class_name RulesBookViewTest
extends RefCounted

## `RulesBookView` -- the rules book: *How to play* and *Chains*.

const BOOK_SCENE := preload("res://Scenes/UI/rules_book.tscn")


func run(t) -> void:
	_test_it_starts_closed(t)
	_test_the_guide(t)
	_test_the_chains(t)
	_test_turning_pages(t)
	_test_the_leaders(t)
	_test_closing(t)


func _test_it_starts_closed(t) -> void:
	t.section("rules book: closed until asked for, and over the whole screen")

	var book := _book()
	t.check(not book.is_open(), "closed")
	t.check(book.mouse_filter == Control.MOUSE_FILTER_STOP
			and (book.get_node("%Panel") as Control).mouse_filter == Control.MOUSE_FILTER_STOP,
		"the root catches a tap off the panel; the panel stops its own")
	t.check(book.anchor_right == 1.0 and book.anchor_bottom == 1.0, "the root covers the screen")
	for name: String in ["%GuideTab", "%ChainsTab", "%Close"]:
		var button: Button = book.get_node(name)
		t.check(button.custom_minimum_size.x >= 48.0 and button.custom_minimum_size.y >= 48.0,
			"%s is big enough to tap" % name)
	book.free()


func _test_the_guide(t) -> void:
	t.section("rules book: How to play is every section of the guide, in order")

	var book := _book()
	book.open()
	t.check(book.is_open() and book.page() == RulesBookView.Page.GUIDE, "it opens on How to play")
	t.check((book.get_node("%GuideTab") as Button).theme_type_variation == RulesBookView.CURRENT_TAB
			and (book.get_node("%ChainsTab") as Button).theme_type_variation == &"",
		"and its button shows it is the page on show")

	var labels := _labels(book.page_node())
	var expected := PackedStringArray()
	for index in RulesGuide.section_count():
		expected.append(RulesGuide.heading(index))
		expected.append(RulesGuide.body(index))
	t.check(labels == expected, "each heading, then its text")
	t.check(RulesGuide.section_count() >= 6, "the base game in its sections (%d)" % RulesGuide.section_count())
	var empty := PackedStringArray()
	for index in RulesGuide.section_count():
		if RulesGuide.heading(index).strip_edges().is_empty() or RulesGuide.body(index).length() < 80:
			empty.append(str(index))
	t.check(empty.is_empty(), "none is empty or a stub: %s" % ", ".join(empty))
	var wraps := true
	for child: Node in book.page_node().get_children():
		var label := child as Label
		if label != null and label.text.length() > 80:
			wraps = wraps and label.autowrap_mode != TextServer.AUTOWRAP_OFF
	t.check(wraps, "and every long text wraps to the page, rather than running off it")
	book.free()


func _test_the_chains(t) -> void:
	t.section("rules book: Chains shows every chain, as card art, by age")

	var book := _book()
	book.open(RulesBookView.Page.CHAINS)
	t.check(book.page() == RulesBookView.Page.CHAINS, "it opens on the page asked for")
	var page := book.page_node()
	t.check(page != null and page.visible, "the chains page is on show")

	var every := ChainList.all()
	var rows := page.find_children("*", "PanelContainer", true, false)
	t.check(rows.size() == every.size(), "one framed row per link (%d)" % rows.size())
	var matches := rows.size() == every.size()
	for index in mini(rows.size(), every.size()):
		var link := every[index]
		var art: Array[Texture2D] = []
		for rect: Node in rows[index].find_children("*", "TextureRect", true, false):
			if not rect is ThemeIcon:
				art.append((rect as TextureRect).texture)
		var expected: Array[Texture2D] = [link.from.art]
		for card: CardData in link.to:
			expected.append(card.art)
		var names := _labels(rows[index])
		var expected_names := PackedStringArray([link.from.title])
		for card: CardData in link.to:
			expected_names.append(card.title)
		matches = matches and art == expected and names == expected_names \
			and rows[index].find_children("*", "ThemeIcon", true, false).size() == 1
	t.check(matches, "each the opening card, an arrow, then every card it makes free, art and name")
	var sized := true
	for rect: Node in page.find_children("*", "TextureRect", true, false):
		if not rect is ThemeIcon:
			sized = sized and (rect as TextureRect).custom_minimum_size == RulesBookView.CHAIN_CARD_SIZE
	t.check(sized, "every card at the same size, the card's own shape")
	t.check(is_equal_approx(RulesBookView.CHAIN_CARD_SIZE.x / RulesBookView.CHAIN_CARD_SIZE.y, CardView.ASPECT),
		"which is 20:31")

	var labels := _labels(page)
	t.check(labels.size() > 0 and labels[0] == RulesGuide.CHAINS_INTRO, "the page starts by saying what a chain is")
	t.check(labels.has("From Age I") and labels.has("From Age II") and not labels.has("From Age III"),
		"and is split by the age of the opening card")
	book.free()


func _test_turning_pages(t) -> void:
	t.section("rules book: the page buttons turn the page, and each page is made once")

	var book := _book()
	book.open()
	var guide := book.page_node()
	(book.get_node("%ChainsTab") as Button).pressed.emit()
	var chains := book.page_node()
	t.check(book.page() == RulesBookView.Page.CHAINS and chains != guide, "Chains turns to the chains")
	t.check(chains.visible and not guide.visible, "and only that page shows")
	t.check((book.get_node("%ChainsTab") as Button).theme_type_variation == RulesBookView.CURRENT_TAB
			and (book.get_node("%GuideTab") as Button).theme_type_variation == &"",
		"its button now the marked one")
	(book.get_node("%GuideTab") as Button).pressed.emit()
	t.check(book.page() == RulesBookView.Page.GUIDE and book.page_node() == guide and guide.visible
			and not chains.visible, "How to play turns back, to the same page")
	(book.get_node("%ChainsTab") as Button).pressed.emit()
	t.check(book.page_node() == chains and (book.get_node("%Page") as Node).get_child_count() == 2,
		"and the chains are not made a second time")

	var scroll: ScrollContainer = book.get_node("%Scroll")
	t.check(scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
		"the page scrolls up and down only")
	book.free()


func _test_the_leaders(t) -> void:
	t.section("rules book: the Leaders page (LD8b2)")
	var book := _book()
	book.open()
	var guide := book.page_node()
	(book.get_node("%LeadersTab") as Button).pressed.emit()
	var page := book.page_node()
	t.check(book.page() == RulesBookView.Page.LEADERS and page != guide and page.visible and not guide.visible,
		"Leaders turns to its own page")
	t.check((book.get_node("%LeadersTab") as Button).theme_type_variation == RulesBookView.CURRENT_TAB,
		"its button now the marked one")
	var labels := _labels(page)
	var sections_shown := true
	for index in RulesGuide.leaders_section_count():
		sections_shown = sections_shown and labels.has(RulesGuide.leaders_heading(index)) \
			and labels.has(RulesGuide.leaders_body(index))
	t.check(sections_shown and RulesGuide.leaders_section_count() == 5, "the expansion in five short sections")
	var every := RulesBookView.leaders_by_name()
	t.check(every.size() == 34, "then every Standard leader")
	var sorted := true
	for index in every.size() - 1:
		sorted = sorted and every[index].title < every[index + 1].title
	t.check(sorted, "by name")
	var faces := []
	for node: Node in page.find_children("*", "TextureRect", true, false):
		faces.append((node as TextureRect).texture)
	var words_right := true
	for leader in every:
		words_right = words_right and faces.has(leader.art) and labels.has(leader.title) \
			and labels.has(" ".join(DisplayNames.effect_lines(leader.effects)))
	t.check(words_right and faces.size() == 34, "each with its face, name and words, read from its data")
	t.check(labels.has("Cost: 4 coins") and labels.has("Cost: 1 coin"), "and its cost")
	(book.get_node("%GuideTab") as Button).pressed.emit()
	t.check(guide.visible and not page.visible, "How to play hides it again")
	(book.get_node("%LeadersTab") as Button).pressed.emit()
	t.check(book.page_node() == page and (book.get_node("%Page") as Node).get_child_count() == 2,
		"made once, however often it is turned to")
	book.free()


func _test_closing(t) -> void:
	t.section("rules book: Close, a tap outside or cancel closes it; the wheel does not")

	var book := _book()
	var closes: Array[int] = [0]
	book.closed.connect(func() -> void: closes[0] += 1)
	book.open()
	(book.get_node("%Close") as Button).pressed.emit()
	t.check(not book.is_open() and closes[0] == 1, "Close closes, once")
	book.close()
	t.check(closes[0] == 1, "closing it again does nothing")

	book.open()
	for index: int in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = index
		wheel.pressed = true
		book._gui_input(wheel)
	t.check(book.is_open(), "the wheel, passed up from a page at its end, leaves it open")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	book._gui_input(press)
	t.check(not book.is_open() and closes[0] == 2, "a tap outside the panel closes it")

	book.open()
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	book._input(cancel)
	t.check(not book.is_open() and closes[0] == 3, "and so does Escape, or the back button")
	book.free()


# --- helpers ------------------------------------------------------------------

func _book() -> RulesBookView:
	var book: RulesBookView = BOOK_SCENE.instantiate()
	UiReady.new().make_ready(book)
	return book


## Every label's text under `root`, in tree order.
func _labels(root: Node) -> PackedStringArray:
	var texts := PackedStringArray()
	if root == null:
		return texts
	for node: Node in root.find_children("*", "Label", true, false):
		texts.append((node as Label).text)
	return texts
