class_name WonderProgressTest
extends RefCounted

## Stages build strictly left to right, once each, and the number of them
## varies by board. Tested against the real generated wonder data rather than
## fixtures, because the stage counts are exactly what a fixture would get
## wrong.


func run(t) -> void:
	_test_ordering(t)
	_test_varying_stage_counts(t)
	_test_effects(t)
	_test_clone(t)


func _test_ordering(t) -> void:
	t.section("wonder: stages build in order, once each")

	var gizah: WonderData = load("res://Data/Wonders/gizah_a.tres")
	t.check(gizah != null, "gizah_a.tres loads")
	if gizah == null:
		return

	var progress := WonderProgress.new(gizah)
	t.check(progress.built_count == 0, "a wonder starts unbuilt")
	t.check(not progress.is_complete(), "and incomplete")
	t.check(progress.next_stage() == gizah.stages[0], "the first stage is next")
	t.check(progress.built_stages().is_empty(), "nothing is built yet")

	t.check(progress.build_next() == gizah.stages[0], "building returns the stage built")
	t.check(progress.built_count == 1, "the counter advances")
	t.check(progress.next_stage() == gizah.stages[1], "stage 2 is next, never stage 3")

	progress.build_next()
	progress.build_next()
	t.check(progress.is_complete(), "three stages completes Giza A")
	t.check(progress.next_stage() == null, "a finished wonder offers no next stage")

	# Overrunning must be impossible, not merely discouraged.
	t.check(progress.build_next() == null, "building past the end returns null")
	t.check(progress.built_count == gizah.stage_count(),
		"and does not advance the counter past the last stage")


func _test_varying_stage_counts(t) -> void:
	t.section("wonder: stage counts are not all 3")

	# The two boards that break the assumption, from the rulebook.
	_expect_completes_after(t, &"rhodos_b", 2)
	_expect_completes_after(t, &"gizah_b", 4)
	_expect_completes_after(t, &"babylon_a", 3)

	var empty := WonderProgress.new(null)
	t.check(empty.stage_count() == 0, "a null board reports no stages")
	t.check(empty.is_complete(), "and counts as complete rather than crashing")
	t.check(empty.next_stage() == null, "with nothing to build")


func _test_effects(t) -> void:
	t.section("wonder: only built stages do anything")

	var rhodos: WonderData = load("res://Data/Wonders/rhodos_a.tres")
	t.check(rhodos != null, "rhodos_a.tres loads")
	if rhodos == null:
		return

	var progress := WonderProgress.new(rhodos)
	t.check(progress.built_effects().is_empty(), "an unbuilt wonder grants nothing")

	progress.build_next()
	var after_one := progress.built_effects().size()
	t.check(after_one == rhodos.stages[0].effects.size(),
		"one built stage grants exactly its own effects")

	progress.build_next()
	t.check(progress.built_effects().size()
			== after_one + rhodos.stages[1].effects.size(),
		"effects accumulate as stages are built")

	# Rhodes A stage 2 is +2 shields. Getting this wrong quietly changes every
	# conflict that player fights.
	var shields := 0
	for effect in progress.built_effects():
		if effect is ShieldEffect:
			shields += (effect as ShieldEffect).shields
	t.check(shields == 2, "Rhodes A grants 2 shields once stage 2 is up, found %d" % shields)


func _test_clone(t) -> void:
	t.section("wonder: cloning")

	var gizah: WonderData = load("res://Data/Wonders/gizah_b.tres")
	if gizah == null:
		return
	var original := WonderProgress.new(gizah)
	original.build_next()

	var copy := original.clone()
	t.check(copy.built_count == 1, "a clone carries the progress across")
	t.check(copy.data == original.data, "and shares the immutable board data")

	copy.build_next()
	copy.build_next()
	t.check(original.built_count == 1,
		"building on a clone does not build on the original")


# --- helpers ---------------------------------------------------------------

func _expect_completes_after(t, id: StringName, stages: int) -> void:
	var data: WonderData = load("res://Data/Wonders/%s.tres" % id)
	if data == null:
		t.check(false, "%s.tres loads" % id)
		return
	var progress := WonderProgress.new(data)
	t.check(progress.stage_count() == stages,
		"%s should have %d stages, has %d" % [id, stages, progress.stage_count()])
	for i in range(stages):
		t.check(not progress.is_complete(),
			"%s is incomplete before stage %d" % [id, i + 1])
		progress.build_next()
	t.check(progress.is_complete(), "%s completes after %d stages" % [id, stages])
