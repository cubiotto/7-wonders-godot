class_name ConflictResolverTest
extends RefCounted

## Each seat fights both neighbours separately, which is the part that is
## easy to get wrong: it is not one comparison per pair, it is two, and a
## seat can win on one side and lose on the other in the same age.

const WONDER_IDS := ["gizah_a", "rhodos_a", "alexandria_a", "babylon_a",
	"ephesos_a", "olympia_a", "halikarnassos_a"]


func run(t) -> void:
	_test_token_values(t)
	_test_comparisons(t)
	_test_rulebook_example(t)
	_test_accumulation(t)
	_test_every_table_size(t)


func _test_token_values(t) -> void:
	t.section("war: token values")
	t.check(ConflictResolver.victory_token(1) == 1, "Age I victory is +1")
	t.check(ConflictResolver.victory_token(2) == 3, "Age II is +3")
	t.check(ConflictResolver.victory_token(3) == 5, "Age III is +5")
	t.check(ConflictResolver.DEFEAT_TOKEN == -1, "a defeat is -1 in every age")


func _test_comparisons(t) -> void:
	t.section("war: more, fewer, equal")

	# Seat 0 has a shield, its neighbours have none.
	var state := _table(3)
	if state == null:
		t.check(false, "a table can be built")
		return
	_arm(state, 0, 1)

	var events := ConflictResolver.resolve_age(state, 1)
	t.check(state.seat_at(0).military_score() == 2,
		"one shield beats two empty neighbours: +1 and +1")
	t.check(state.seat_at(0).conflict_tokens.size() == 2, "two tokens, one per side")
	t.check(state.seat_at(1).military_score() == -1, "each neighbour takes one defeat")
	t.check(state.seat_at(2).military_score() == -1, "on the side facing seat 0")
	t.check(state.seat_at(1).conflict_tokens.size() == 1,
		"and nothing at all against the other neighbour, which drew")

	var conflicts := 0
	var draws := 0
	for event in events:
		if event.kind == GameEvent.Kind.CONFLICT_RESOLVED:
			conflicts += 1
			if event.amount == 0:
				draws += 1
	t.check(conflicts == 6, "three seats fight twice each: 6 comparisons")
	t.check(draws == 2, "the two empty neighbours drew with each other")
	t.check(events[events.size() - 1].kind == GameEvent.Kind.AGE_ENDED,
		"and the age is closed off")

	# An all-square table awards nothing at all.
	var quiet := _table(4)
	if quiet != null:
		ConflictResolver.resolve_age(quiet, 2)
		for seat in range(4):
			t.check(quiet.seat_at(seat).conflict_tokens.is_empty(),
				"seat %d takes no token from a drawn age" % seat)


func _test_rulebook_example(t) -> void:
	t.section("war: the rulebook's own Age II example")

	# Alexandria on 3 shields, Rhodes on 5 to its left, Ephesus on 2 to its
	# right. Alexandria takes -1 on one side AND +3 on the other.
	var state := _table(3)
	if state == null:
		return
	_arm(state, 0, 3)   # Alexandria, seat 0
	_arm(state, 1, 5)   # Rhodes, seat 0's left neighbour
	_arm(state, 2, 2)   # Ephesus, seat 0's right neighbour

	ConflictResolver.resolve_age(state, 2)
	t.check(state.seat_at(0).military_score() == 2,
		"3 shields: -1 to the stronger neighbour, +3 over the weaker, net 2")
	var tokens := state.seat_at(0).conflict_tokens.duplicate()
	tokens.sort()
	t.check(tokens.size() == 2 and tokens[0] == -1 and tokens[1] == 3,
		"and they really are one of each, not a single net token")

	# Rhodes beats both; Ephesus loses to both.
	t.check(state.seat_at(1).military_score() == 6, "5 shields beats both: +3 and +3")
	t.check(state.seat_at(2).military_score() == -2, "2 shields loses both: -1 and -1")


func _test_accumulation(t) -> void:
	t.section("war: tokens accumulate and totals may go negative")
	var state := _table(3)
	if state == null:
		return
	_arm(state, 0, 1)

	ConflictResolver.resolve_age(state, 1)
	ConflictResolver.resolve_age(state, 2)
	ConflictResolver.resolve_age(state, 3)

	t.check(state.seat_at(0).military_score() == 2 + 6 + 10,
		"winner takes (1+1) + (3+3) + (5+5) across the three ages")
	t.check(state.seat_at(1).military_score() == -3,
		"and a loser accumulates -1 an age, whatever the age is worth")
	t.check(state.seat_at(1).conflict_tokens.size() == 3,
		"kept as three separate tokens, for the Strategists Guild to count")


func _test_every_table_size(t) -> void:
	t.section("war: every table size")
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		var state := _table(count)
		if state == null:
			t.check(false, "a %d player table can be built" % count)
			continue
		# A strictly increasing wall of shields round the table.
		for seat in range(count):
			_arm(state, seat, seat)

		var events := ConflictResolver.resolve_age(state, 3)
		var comparisons := 0
		for event in events:
			if event.kind == GameEvent.Kind.CONFLICT_RESOLVED:
				comparisons += 1
		t.check(comparisons == count * 2,
			"%dp: every seat fights both neighbours" % count)

		for seat in range(count):
			t.check(state.seat_at(seat).conflict_tokens.size() <= 2,
				"%dp: seat %d takes at most 2 tokens in an age" % [count, seat])

		# Every victory is somebody's defeat, so the values balance out only
		# when the token values match — they do not, so instead check that
		# the number of wins equals the number of losses.
		var wins := 0
		var losses := 0
		for event in events:
			if event.kind != GameEvent.Kind.CONFLICT_RESOLVED:
				continue
			if event.amount > 0:
				wins += 1
			elif event.amount < 0:
				losses += 1
		t.check(wins == losses,
			"%dp: %d victories and %d defeats must match" % [count, wins, losses])


# --- helpers ---------------------------------------------------------------

func _table(count: int) -> GameState:
	var wonders: Array[WonderData] = []
	for index in range(count):
		var data: WonderData = load("res://Data/Wonders/%s.tres" % WONDER_IDS[index])
		if data == null:
			return null
		wonders.append(data)
	return GameState.create(wonders, SeededRng.new(5))


## Gives a seat exactly `shields` shields.
##
## A synthetic card rather than real ones: making an arbitrary total out of
## the printed cards means juggling the no-duplicates rule, and conflict
## resolution does not care where a shield came from. Real military cards
## are exercised by the player-state and full-game suites.
func _arm(state: GameState, seat: int, shields: int) -> void:
	if shields <= 0:
		return
	var effect := ShieldEffect.new()
	effect.shields = shields
	var effects: Array[CardEffect] = []
	effects.append(effect)
	var card := CardData.new()
	card.id = StringName("test_fort_%d" % seat)
	card.title = "Test Fort"
	card.color = Enums.CardColor.RED
	card.effects = effects
	state.seat_at(seat).build_structure(card)
