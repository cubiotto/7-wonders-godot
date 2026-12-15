class_name GameEventTest
extends RefCounted

## GameEvent is a record, so there is little to get wrong beyond putting a
## value in the wrong field. The static constructors exist precisely because
## `amount` means something different per kind, and these check each one
## fills what its docstring says it fills.
##
## The real exercise comes in session E, when TurnResolver starts producing
## these for a whole turn.


func run(t) -> void:
	_test_construction(t)
	_test_descriptions(t)


func _test_construction(t) -> void:
	t.section("event: each kind fills its own fields")
	var card := _card("age1/lumber_yard")
	if card == null:
		t.check(false, "lumber_yard loads")
		return

	var built := GameEvent.card_built(2, card)
	t.check(built.kind == GameEvent.Kind.CARD_BUILT, "a build is a build")
	t.check(built.seat == 2 and built.card == card, "with the seat and the card")
	t.check(built.other_seat == GameEvent.NO_SEAT, "and nobody else involved")

	# The stage number is 1-based, as a player counts it off the board.
	var stage := GameEvent.wonder_stage_built(1, card, 2)
	t.check(stage.amount == 2, "a wonder stage carries its 1-based number")
	t.check(stage.card == card, "and the card spent as its marker")

	var discarded := GameEvent.card_discarded(0, card, 3)
	t.check(discarded.amount == 3, "a discard normally earns 3 coins")
	var sixth := GameEvent.card_discarded(0, card, 0)
	t.check(sixth.amount == 0, "but the 6th turn's leftover earns nothing")

	# Commerce money goes to a neighbour; construction money goes to the
	# bank. They are scored and animated differently, so they are separate.
	var paid := GameEvent.coins_paid(3, 4, 6)
	t.check(paid.seat == 3 and paid.other_seat == 4 and paid.amount == 6,
		"commerce names both the payer and the neighbour paid")
	var bank := GameEvent.coins_to_bank(3, 1)
	t.check(bank.other_seat == GameEvent.NO_SEAT, "a bank payment names no neighbour")
	t.check(GameEvent.coins_from_bank(3, 9).amount == 9, "bank income carries its total")

	# A seat fights each neighbour separately, so one age makes two of these.
	var win := GameEvent.conflict_resolved(0, 1, 3)
	t.check(win.seat == 0 and win.other_seat == 1 and win.amount == 3,
		"a conflict names both sides and the token")
	t.check(GameEvent.conflict_resolved(0, 2, -1).amount == -1,
		"a defeat token is -1 whatever the age")

	var ended := GameEvent.age_ended(2)
	t.check(ended.amount == 2, "an age end carries the age")
	t.check(ended.seat == GameEvent.NO_SEAT, "and belongs to no seat")


func _test_descriptions(t) -> void:
	t.section("event: descriptions")
	var card := _card("age1/lumber_yard")
	if card == null:
		return

	t.check(GameEvent.card_built(0, card).describe() == "seat 0 built Lumber Yard",
		"a build reads plainly")
	t.check(GameEvent.card_discarded(1, card, 3).describe()
			== "seat 1 discarded Lumber Yard for 3 coins",
		"so does a discard")
	t.check(GameEvent.card_discarded(1, card, 0).describe()
			== "seat 1 discarded Lumber Yard for nothing",
		"and the 6th-turn discard says so rather than claiming 0 coins")
	t.check(GameEvent.coins_paid(2, 3, 4).describe()
			== "seat 2 paid 4 coins to seat 3",
		"commerce names the neighbour")
	t.check(GameEvent.conflict_resolved(0, 1, 5).describe() == "seat 0 beat seat 1, +5",
		"a victory reads as a victory")
	t.check(GameEvent.conflict_resolved(0, 1, -1).describe() == "seat 0 lost to seat 1, -1",
		"and a defeat as a defeat")
	t.check(GameEvent.conflict_resolved(0, 1, 0).describe() == "seat 0 drew with seat 1",
		"an equal comparison awards nothing and says so")
	t.check(GameEvent.age_ended(3).describe() == "age 3 ended", "an age end reads plainly")

	# describe() must not crash on the kinds that carry no card.
	var cardless := GameEvent.coins_to_bank(0, 2)
	t.check(cardless.describe().length() > 0, "a cardless event still describes itself")
	t.check(GameEvent.wonder_stage_built(0, null, 1).describe().find("a card") >= 0,
		"and a missing card degrades rather than crashing")


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)
