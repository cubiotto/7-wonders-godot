extends SceneTree

## Headless test runner.
##
##   godot --headless --path <project> --script res://Tests/run_tests.gd
##
## Exits non-zero if anything fails, so it can gate a commit or CI later.
##
## Suites are listed by path, not by class name, and are instantiated only
## after being checked. Both of those are deliberate -- see below.

const SCRIPT_ROOTS := ["res://Scripts", "res://Tests", "res://Tools"]

const SUITES := [
	"res://Tests/Core/data_integrity_test.gd",
	"res://Tests/Core/leader_data_test.gd",
	"res://Tests/Core/cost_resolver_test.gd",
	"res://Tests/Core/seeded_rng_test.gd",
	"res://Tests/Core/wonder_progress_test.gd",
	"res://Tests/Core/city_test.gd",
	"res://Tests/Core/player_state_test.gd",
	"res://Tests/Core/game_state_test.gd",
	"res://Tests/Core/leader_state_test.gd",
	"res://Tests/Core/leader_draft_test.gd",
	"res://Tests/Core/recruit_test.gd",
	"res://Tests/Core/leader_effects_test.gd",
	"res://Tests/Core/leader_scoring_test.gd",
	"res://Tests/Core/leader_costs_test.gd",
	"res://Tests/Core/roma_test.gd",
	"res://Tests/Core/abu_simbel_test.gd",
	"res://Tests/Core/deck_builder_test.gd",
	"res://Tests/Core/game_event_test.gd",
	"res://Tests/Core/move_validator_test.gd",
	"res://Tests/Core/scope_counter_test.gd",
	"res://Tests/Core/turn_resolver_test.gd",
	"res://Tests/Core/conflict_resolver_test.gd",
	"res://Tests/Core/science_scorer_test.gd",
	"res://Tests/Core/scorer_test.gd",
	"res://Tests/Core/guild_scorer_test.gd",
	"res://Tests/Core/standings_test.gd",
	"res://Tests/Core/free_build_test.gd",
	"res://Tests/Core/olympia_waiver_test.gd",
	"res://Tests/Core/position_value_test.gd",
	"res://Tests/Core/ai_player_test.gd",
	"res://Tests/Core/leader_ai_test.gd",
	"res://Tests/Core/ai_strength_test.gd",
	"res://Tests/Core/leaders_strength_test.gd",
	"res://Tests/Core/full_game_test.gd",
	"res://Tests/Core/leaders_game_test.gd",
	"res://Tests/UI/logger_test.gd",
	"res://Tests/UI/main_menu_test.gd",
	"res://Tests/UI/card_view_test.gd",
	"res://Tests/UI/card_stack_test.gd",
	"res://Tests/UI/card_detail_view_test.gd",
	"res://Tests/UI/detail_popup_test.gd",
	"res://Tests/UI/wonder_board_view_test.gd",
	"res://Tests/UI/wonder_detail_view_test.gd",
	"res://Tests/UI/token_row_view_test.gd",
	"res://Tests/UI/display_names_test.gd",
	"res://Tests/UI/seat_snapshot_test.gd",
	"res://Tests/UI/player_area_view_test.gd",
	"res://Tests/UI/city_view_test.gd",
	"res://Tests/UI/player_strip_view_test.gd",
	"res://Tests/UI/seat_popup_test.gd",
	"res://Tests/UI/chain_list_test.gd",
	"res://Tests/UI/rules_book_view_test.gd",
	"res://Tests/UI/pick_change_test.gd",
	"res://Tests/UI/rematch_test.gd",
	"res://Tests/UI/table_view_test.gd",
	"res://Tests/UI/match_test.gd",
	"res://Tests/UI/match_table_test.gd",
	"res://Tests/UI/leaders_match_test.gd",
	"res://Tests/UI/seat_view_test.gd",
	"res://Tests/UI/leaders_view_test.gd",
	"res://Tests/UI/protocol_test.gd",
	"res://Tests/UI/table_protocol_test.gd",
	"res://Tests/UI/lobby_test.gd",
	"res://Tests/UI/leaders_lobby_test.gd",
	"res://Tests/UI/net_test.gd",
	"res://Tests/UI/online_game_test.gd",
	"res://Tests/UI/player_name_test.gd",
	"res://Tests/UI/rejoin_test.gd",
	"res://Tests/UI/reconnect_test.gd",
	"res://Tests/UI/hosting_test.gd",
	"res://Tests/UI/version_test.gd",
	"res://Tests/UI/hand_view_test.gd",
	"res://Tests/UI/game_controller_test.gd",
	"res://Tests/UI/leaders_screen_test.gd",
	"res://Tests/UI/leaders_table_test.gd",
	"res://Tests/UI/leaders_online_test.gd",
	"res://Tests/UI/new_game_screen_test.gd",
	"res://Tests/UI/dig_prompt_view_test.gd",
	"res://Tests/UI/seventh_prompt_view_test.gd",
	"res://Tests/UI/age_end_view_test.gd",
	"res://Tests/UI/notice_view_test.gd",
	"res://Tests/UI/score_view_test.gd",
	"res://Tests/UI/theme_test.gd",
	"res://Tests/UI/icon_count_test.gd",
	"res://Tests/UI/screen_fit_test.gd",
	"res://Tests/UI/saved_game_test.gd",
	"res://Tests/UI/leaders_save_test.gd",
	"res://Tests/UI/save_flow_test.gd",
	"res://Tests/UI/trade_choice_test.gd",
	"res://Tests/UI/settings_test.gd",
	"res://Tests/UI/city_tiles_test.gd",
	"res://Tests/UI/animation_test.gd",
	"res://Tests/UI/audio_test.gd",
]

## How many assertions a complete run makes. Bump it deliberately whenever
## tests are added or removed.
##
## It is a tripwire, not bookkeeping. A *runtime* script error skips the
## assertion it happens inside — the call returns null, execution carries on,
## and the run still ends "0 failed", just quieter than it should have been.
## The compile gate below cannot see that, because the script compiled fine.
## Comparing the total is the only thing that does.
const EXPECTED_CHECKS := 5479

## Where `Settings` reads and writes while the suite runs: never the player's
## own `user://settings.cfg`. Removed at the start, so every run begins
## from the defaults. `settings_test` checks the redirect happened.
const SETTINGS_SCRATCH := "user://test_scratch/settings.cfg"

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_use_scratch_settings()
	_use_no_built_in_server()
	_check_everything_compiles()
	for path: String in SUITES:
		_run_suite(path)

	var total := _passed + _failed
	if total != EXPECTED_CHECKS:
		_failed += 1
		print("")
		print("  FAIL  ran %d assertions, expected %d." % [total, EXPECTED_CHECKS])
		print("        Fewer means a runtime error skipped some silently.")
		print("        If tests were added or removed, update EXPECTED_CHECKS.")

	print("")
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


## By path, as the suites are, so a Settings that does not compile fails the
## compile check below instead of this file. It is redirected before any
## suite can read or write the real file.
func _use_scratch_settings() -> void:
	DirAccess.remove_absolute(SETTINGS_SCRATCH)
	var settings := load("res://Scripts/UI/settings.gd")
	if _is_usable(settings):
		(settings as GDScript).call("use_file", SETTINGS_SCRATCH)


## No test may reach the owner's real server: with its address built in
## (ON7b), an online screen opened in a test would connect to it. Tests that
## need a built-in server stand in their own (`hosting_test`). Loaded by path,
## as `Settings` is.
func _use_no_built_in_server() -> void:
	var address := load("res://Scripts/Game/server_address.gd")
	if _is_usable(address):
		(address as GDScript).set("built_in", "")


## A GDScript that fails to parse does not stop the program. Calls into it
## return null and carry on, so assertions downstream are silently skipped
## rather than failed -- and if the failing call is in _initialize() itself,
## the run never reaches quit() and the process hangs until something kills
## it. Both have happened here.
##
## `load()` is not enough to detect it: a broken script is still cached as a
## non-null GDScript. `can_instantiate()` is the reliable discriminator,
## verified against 4.7.2.
func _check_everything_compiles() -> void:
	section("compile: every script loads")
	for root: String in SCRIPT_ROOTS:
		for path in _scripts_under(root):
			check(_is_usable(load(path)), "%s did not compile" % path)


## Naming a suite by path rather than by class_name keeps a broken suite from
## taking the whole runner down: referencing a class that failed to parse is
## itself a parse error in this file.
func _run_suite(path: String) -> void:
	var script := load(path)
	if not _is_usable(script):
		check(false, "%s did not compile, so its tests did not run" % path)
		return
	var suite: Object = (script as GDScript).new()
	if not suite.has_method("run"):
		check(false, "%s has no run(t) method" % path)
		return
	suite.call("run", self)


func _is_usable(script: Variant) -> bool:
	return script is GDScript and (script as GDScript).can_instantiate()


func _scripts_under(dir_path: String) -> PackedStringArray:
	var found := PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		var full := dir_path.path_join(entry)
		if dir.current_is_dir():
			found.append_array(_scripts_under(full))
		elif entry.ends_with(".gd"):
			found.append(full)
		entry = dir.get_next()
	dir.list_dir_end()
	return found


func check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		print("  FAIL  " + label)


func note(label: String) -> void:
	print("  ....  " + label)


func section(label: String) -> void:
	print("")
	print(label)
