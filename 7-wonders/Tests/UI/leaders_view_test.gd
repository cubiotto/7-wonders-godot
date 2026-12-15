class_name LeadersViewTest
extends RefCounted

## LD7c (docs/19): what a seat may know of a Leaders game, and its text form.
##
## The leak search plays whole Leaders games, every seat stood in for, and
## after every decision builds every seat's view and its share of the events,
## turns them into JSON text, and searches that text for every leader the
## seat must not see: those in another seat's leader hand or draft hand, those
## another seat buried, and -- in the events -- those another seat sold,
## returned or tucked under its board.

const MEDIUM := AiPlayer.Difficulty.MEDIUM


func run(t) -> void:
	_test_nothing_leaks(t)
	_test_round_trip(t)
	_test_refusals(t)


func _test_nothing_leaks(t) -> void:
	t.section("leaders view: no seat sees another's face-down leaders")
	var searches := 0
	var found: Array[String] = []
	var hidden_events := 0
	for seed_value in [100, 101, 102]:
		var count := 7
		var game := Match.create_table(count, range(count), _levels(count), seed_value, true)
		var steps := 0
		while game.phase() != Match.Phase.FINISHED and steps < 600:
			steps += 1
			var owed := game.waiting_on()
			if owed.is_empty():
				break
			var report := game.act_for(owed[0], Match.Proxy.STAND_IN)
			var state := game.state()
			for seat in count:
				var events := SeatView.events_for(seat, report.events)
				var text := JSON.stringify(ViewCodec.view_to_dict(SeatView.of(game, seat))) \
					+ JSON.stringify(ViewCodec.events_to_list(events))
				for other in count:
					if other == seat:
						continue
					var p := state.seat_at(other)
					for leader: LeaderData in p.leader_hand + p.draft_hand + p.buried:
						searches += 1
						if text.contains("\"%s\"" % leader.id):
							found.append("seed %d step %d: seat %d sees %s of seat %d"
								% [seed_value, steps, seat, leader.id, other])
				for i in events.size():
					var original: GameEvent = report.events[i]
					if original.seat != seat and original.leader != null and original.kind != GameEvent.Kind.LEADER_RECRUITED:
						hidden_events += 1
						searches += 1
						if events[i].leader != null:
							found.append("seed %d: seat %d sees the face-down %s" % [seed_value, seat, original.leader.id])
	t.check(found.is_empty(), "%d searches, nothing found: %s" % [searches, "; ".join(found.slice(0, 3))])
	t.check(hidden_events > 0, "face-down leader events were met and hidden (%d)" % hidden_events)
	t.note("%d searches of every seat's text; %d face-down leader events hidden" % [searches, hidden_events])


func _test_round_trip(t) -> void:
	t.section("leaders view: through text and back")
	var game := Match.create_table(4, [0, 1], _levels(4), 31, true)
	var drafting := _through_text(SeatView.of(game, 0))
	t.check(drafting != null and drafting.leaders_on, "a Leaders view says so")
	t.check(drafting != null and drafting.draft_hand == game.draft_hand(0), "its draft hand comes back")
	for round in 4:
		game.act_for(0, Match.Proxy.STAND_IN)
		game.act_for(1, Match.Proxy.STAND_IN)
	var view := SeatView.of(game, 0)
	var back := _through_text(view)
	t.check(game.phase() == Match.Phase.AWAITING_RECRUIT and back != null, "a recruiting view reads back")
	if back != null:
		t.check(back.leader_hand == view.leader_hand and back.recruit_options.size() == view.recruit_options.size(),
			"the leader hand and every option come back")
		var same := true
		for i in view.recruit_options.size():
			var a: LeaderMove = view.recruit_options[i]
			var b: LeaderMove = back.recruit_options[i]
			same = same and a.leader == b.leader and a.action == b.action and a.status == b.status and a.coins == b.coins
		t.check(same, "each with its leader, action, status and coins")
	var plain := ViewCodec.view_to_dict(SeatView.of(Match.create_table(3, [0], _levels(3), 31), 0))
	t.check(not plain.has("leaders"), "a view without Leaders carries no leader fields")
	# A finished game: public leaders, buried counts and the leaders line.
	# Seed 105 reaches Roma Night's extra recruit (found by scanning), as 103 did not.
	var done := Match.create_table(7, range(7), _levels(7), 105, true)
	var steps := 0
	var extra_checked := 0
	var extra_right := true
	while done.phase() != Match.Phase.FINISHED and steps < 600:
		steps += 1
		# Roma Night's extra recruit: its options, priced by the server (LD8c).
		if done.phase() == Match.Phase.AWAITING_EXTRA_RECRUIT:
			var owed := done.waiting_on()[0]
			var asked := SeatView.of(done, owed)
			var read := _through_text(asked)
			extra_checked += 1
			extra_right = extra_right and read != null and not asked.extra_recruit_options.is_empty() \
				and read.extra_recruit_options.size() == done.extra_recruit_options(owed).size()
			for i in asked.extra_recruit_options.size():
				var a: LeaderMove = done.extra_recruit_options(owed)[i]
				var b: LeaderMove = read.extra_recruit_options[i] if read != null else null
				extra_right = extra_right and b != null and a.leader == b.leader and a.status == b.status and a.coins == b.coins
			var other := SeatView.of(done, (owed + 1) % 7)
			extra_right = extra_right and other.extra_recruit_options.is_empty()
		done.act_for(done.waiting_on()[0], Match.Proxy.STAND_IN)
	t.check(extra_checked > 0 and extra_right,
		"Roma's extra recruit options come back priced, to its seat alone (%d met)" % extra_checked)
	var end := _through_text(SeatView.of(done, 0))
	var match_up := end != null
	if end != null:
		for seat in 7:
			var s: SeatSnapshot = end.seats[seat]
			var p := done.state().seat_at(seat)
			match_up = match_up and s.leaders == p.leaders and s.buried_count == p.buried.size() \
				and s.score.leaders == Scorer.score_seat(done.state(), seat).leaders
	t.check(match_up, "every board's leaders, buried count and leaders line come back")
	# That game may bury nobody, so a count is checked where one is certain.
	var state := done.state().clone()
	state.seat_at(2).buried.append(LeaderDeal.load_standard()[0])
	t.check(SeatSnapshot.of(state, 2).buried_count == done.state().seat_at(2).buried.size() + 1,
		"a buried leader is counted on its board")


func _test_refusals(t) -> void:
	t.section("leaders view: an unknown leader makes the view unreadable")
	var game := Match.create_table(3, [0], _levels(3), 5, true)
	var data := ViewCodec.view_to_dict(SeatView.of(game, 0))
	data["leaders"]["draft"][0] = "../Leaders/pericles"
	t.check(ViewCodec.view_from_dict(JSON.parse_string(JSON.stringify(data))) == null, "a path is refused")
	data["leaders"]["draft"][0] = "nobody"
	t.check(ViewCodec.view_from_dict(JSON.parse_string(JSON.stringify(data))) == null, "and an unknown id")


func _through_text(view: SeatView) -> SeatView:
	return ViewCodec.view_from_dict(JSON.parse_string(JSON.stringify(ViewCodec.view_to_dict(view))))


func _levels(count: int) -> Array:
	var levels := []
	levels.resize(count)
	levels.fill(MEDIUM)
	return levels
