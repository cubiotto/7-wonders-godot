class_name StandingsTest
extends RefCounted

## Ranking, the coin tie-break, and shared wins.
##
## Positions here are built by setting coins and dropping blue cards into
## cities, because the categories themselves are already tested elsewhere.
## What this suite is about is the *comparison*: the order, where the
## tie-break applies, and — the one the rulebook is emphatic about — where it
## stops.

const WONDER_IDS := ["gizah_a", "rhodos_a", "alexandria_a", "babylon_b",
	"ephesos_a"]

## Blue cards, by the points they print. Civilian score is the cheapest way to
## give a seat an exact total.
const POINTS := {2: "age1/altar", 3: "age1/baths", 4: "age2/courthouse",
	5: "age2/aqueduct", 7: "age3/pantheon", 8: "age3/palace"}


func run(t) -> void:
	_test_plain_ranking(t)
	_test_coins_break_a_tie(t)
	_test_coins_not_treasury_points(t)
	_test_a_tie_on_coins_is_shared(t)
	_test_order_is_deterministic(t)


func _test_plain_ranking(t) -> void:
	t.section("standings: highest total first")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return
	# Every seat on 0 coins, so only the civilian cards separate them.
	_broke(state)
	_give_points(state, 0, 3)
	_give_points(state, 1, 8)
	_give_points(state, 2, 5)

	var table := Standings.of(state)
	t.check(table.ranked.size() == 3, "every seat is ranked")
	t.check(table.ranked[0].seat == 1 and table.ranked[1].seat == 2
			and table.ranked[2].seat == 0,
		"ranked 8, 5, 3 — seats 1, 2, 0 (got %d, %d, %d)"
			% [table.ranked[0].seat, table.ranked[1].seat, table.ranked[2].seat])
	t.check(table.first().seat == 1, "first() is the leader")
	t.check(table.winners == [1], "and seat 1 wins alone")
	t.check(not table.is_shared_win(), "which is not a shared win")


func _test_coins_break_a_tie(t) -> void:
	t.section("standings: a tie on points is broken by coins")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return
	_broke(state)
	# Seats 0 and 1 both score 5 from cards. Seat 1 holds 2 coins, which is
	# not enough for a treasury point, so the totals stay level at 5.
	_give_points(state, 0, 5)
	_give_points(state, 1, 5)
	state.seat_at(1).coins = 2
	_give_points(state, 2, 3)

	var table := Standings.of(state)
	t.check(table.ranked[0].total() == table.ranked[1].total(),
		"the top two really are level on points (%d and %d)"
			% [table.ranked[0].total(), table.ranked[1].total()])
	t.check(table.ranked[0].seat == 1, "and the richer seat ranks first")
	t.check(table.winners == [1], "winning outright, got %s" % str(table.winners))
	t.check(not table.is_shared_win(), "a broken tie is not a shared win")


## The trap in the rule: the tie-break is coins, not the points those coins
## scored. Treasury truncates, so two very different purses score the same.
func _test_coins_not_treasury_points(t) -> void:
	t.section("standings: the tie-break is coins, not treasury points")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return
	_broke(state)
	_give_points(state, 0, 5)
	_give_points(state, 1, 5)
	# 8 coins and 6 coins both score 2 treasury points, so the totals are
	# still level — but 8 beats 6 on the tie-break.
	state.seat_at(0).coins = 6
	state.seat_at(1).coins = 8

	var table := Standings.of(state)
	t.check(Scorer.treasury_points(6) == Scorer.treasury_points(8),
		"6 and 8 coins really do score the same")
	t.check(table.ranked[0].total() == table.ranked[1].total(),
		"so the two seats are still level on total")
	t.check(table.winners == [1],
		"and the seat with 8 coins wins, not a draw, got %s" % str(table.winners))


## Where the rulebook stops, and so does this.
func _test_a_tie_on_coins_is_shared(t) -> void:
	t.section("standings: a tie on points AND coins is a shared win")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return
	_broke(state)
	_give_points(state, 0, 7)
	_give_points(state, 1, 7)
	_give_points(state, 2, 3)
	state.seat_at(0).coins = 4
	state.seat_at(1).coins = 4

	var table := Standings.of(state)
	t.check(table.winners.size() == 2,
		"two seats share the win, got %d" % table.winners.size())
	t.check(table.winners == [0, 1],
		"seats 0 and 1, reported in seat order, got %s" % str(table.winners))
	t.check(table.is_shared_win(), "and it says so")
	t.check(not table.winners.has(2), "the third seat did not win")

	# Three-way, to check nothing assumes a tie is only ever between two.
	state = _table()
	if state == null:
		return
	_broke(state)
	for seat in range(3):
		_give_points(state, seat, 4)
	var three := Standings.of(state)
	t.check(three.winners.size() == 3, "all three can share it, got %d"
		% three.winners.size())


## Seats level on both total and coins are ordered by seat index.
##
## **This assertion cannot currently fail, and that is worth stating.** The
## comparator ends with `a.seat < b.seat` so the order is specified rather
## than incidental; deleting that line leaves the whole suite green. The
## reason is that Godot's `sort_custom()` falls back to insertion sort for
## small arrays, which is stable in practice, and 7 seats is small — measured
## at every size from 3 to 12, with full and partial ties, and nothing moved.
##
## The line stays anyway. `sort_custom()` is documented as *not* stable, so
## that behaviour is an implementation detail this project would rather not
## depend on. What is written below is the contract; the mutation surviving
## says the engine agrees with it today, not that it is unnecessary.
func _test_order_is_deterministic(t) -> void:
	t.section("standings: seats level on everything rank by seat index")
	var state := _table(5)
	if state == null:
		t.check(false, "the 5-player table loads")
		return
	_broke(state)
	# Five seats, identical in every respect that scoring can see.
	for seat in range(5):
		_give_points(state, seat, 4)

	var table := Standings.of(state)
	var order: Array[String] = []
	for entry in table.ranked:
		order.append(str(entry.seat))
	t.check(",".join(order) == "0,1,2,3,4",
		"ranked in seat order when nothing else separates them, got %s"
			% ",".join(order))
	t.check(table.winners.size() == 5,
		"and all five still share the win — the seat index settles the ORDER, "
		+ "never the tie")


# --- fixtures --------------------------------------------------------------

func _table(count: int = 3) -> GameState:
	var wonders: Array[WonderData] = []
	for index in range(count):
		var data: WonderData = load("res://Data/Wonders/%s.tres" % WONDER_IDS[index])
		if data == null:
			return null
		wonders.append(data)
	return GameState.create(wonders, SeededRng.new(7))


## Empties every treasury, so a position says exactly what it looks like.
## Seats otherwise start on 3 coins, which is a treasury point each.
func _broke(state: GameState) -> void:
	for seat in range(state.player_count()):
		state.seat_at(seat).coins = 0


## Gives a seat exactly `points` of civilian score.
func _give_points(state: GameState, seat: int, points: int) -> void:
	var card: CardData = load("res://Data/Cards/%s.tres" % POINTS[points])
	if card != null:
		state.seat_at(seat).city.add(card)
