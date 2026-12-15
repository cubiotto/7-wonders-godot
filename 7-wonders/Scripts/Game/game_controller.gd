class_name GameController
extends Control

## The game screen. Holds one `Match`, puts it on the table, turns the human's
## taps into moves and answers, and logs everything Core reports.
##
## It owns the game and nothing else does: when this node goes, the game goes
## with it. It is not an autoload, per CLAUDE.md section 6.
##
## Deliberately thin. Every rule and every turn-order decision is in `Match`,
## which is tested headless to the point of reproducing `AiArena` move for
## move. What is left here is plumbing: draw, listen, submit, log, redraw --
## and deciding which screen goes on top.
##
## ## What goes on top, and when
##
##   * **Halicarnassus' dig** -- asked once the turn that earned it has
##     resolved, because the cards discarded on that very turn are on offer.
##   * **Babylon Night's seventh card** -- asked on its own turn, after the
##     sixth has resolved and any dig is settled.
##   * **Olympia Night's notice** -- at the start of a first or sixth turn on
##     which the human's card builds free, once per such turn (the owner asked
##     for it: the free build is lost if the card is not built).
##   * **The age's end** -- after the sixth turn resolves, over a table that
##     already holds the next age's hand, and over the notice if both open.
##   * **The score** -- after Age III's end is dismissed.
##   * **Whom to buy from** (PL2b) -- when an action is pressed whose
##     resources both neighbours sell; over the seventh-card prompt too.
##
## Every one of them is modal: the hand under it cannot be touched, and none
## is dismissed by a tap outside it. Olympia Day's waiver needs no screen of its
## own -- the build is simply labelled "Build for free" in the hand.
##
## The *Menu* button (PL3) opens a small menu -- *Settings*, *Rules*, *Main
## menu* -- that a tap outside closes; the rules book and then the settings
## screen go over everything.
##
## ## Online (ON5)
##
## `join_online()` hands it a `RemoteMatch` instead: the same questions,
## answered from the server's latest view. A decision is sent and answered
## later, by `updated`, which is handled exactly as a local step's report.
## The status line adds the seconds left and whom the table waits for; a
## refused pick or a lost connection is told in a notice; *Main menu* leaves
## the table. Nothing is saved: the server keeps the game.

## A new game's screen is taking this one's place: *Play again*, or a rematch
## begun online (2026-10-26).
signal replaced(next: GameController)

const Log := preload("res://Scripts/Autoload/logger.gd")
## The sound autoload, by its script, as the Logger is (PL5).
const Audio := preload("res://Scripts/Autoload/audio_bus.gd")

## By path and loaded when needed, not preloaded: the menu preloads the screen
## that preloads this one, and preloading back would be a cycle.
const MAIN_MENU_PATH := "res://Scenes/Main/main_menu.tscn"
## Loaded by path, not preloaded: this script is the scene's own, so a preload
## would be a cycle. For *Play again* and a rematch (2026-10-26).
const GAME_SCENE_PATH := "res://Scenes/Game/game.tscn"

const PLAY_AGAIN := "Play again"
const REMATCH := "Rematch"

const ROMAN: PackedStringArray = ["", "I", "II", "III"]

@onready var _status: Label = %Status
@onready var _menu_button: Button = %MenuButton
@onready var _chains_button: Button = %ChainsButton
@onready var _scores_button: Button = %ScoresButton
@onready var _table: TableView = %Table
@onready var _seventh: SeventhPromptView = %SeventhPrompt
@onready var _dig: DigPromptView = %DigPrompt
@onready var _leader_prompt: LeaderPromptView = %LeaderPrompt
@onready var _leader_hand: LeaderPromptView = %LeaderHand
@onready var _leaders_button: Button = %LeadersButton
@onready var _leader_choice_button: Button = %LeaderChoiceButton
@onready var _trade_prompt: TradePromptView = %TradePrompt
@onready var _notice: NoticeView = %Notice
@onready var _age_end: AgeEndView = %AgeEnd
@onready var _score: ScoreView = %Score
@onready var _game_menu: GameMenuView = %GameMenu
@onready var _settings: SettingsView = %Settings
@onready var _rules: RulesBookView = %RulesBook
@onready var _animator: TableAnimator = %Animator

## Where the game saves itself after every decision (PL2). Empty, the
## default, saves nothing -- which is what the tests leave it at, so a test
## run can never overwrite the player's game. The menu and the new-game
## screen set it to `SaveStore.DEFAULT_DIR`.
var save_dir := ""

var _setup: MatchSetup = null
## Whether the game was over at the last redraw: online, a view of a game
## that is not, after one that was, is the rematch beginning.
var _was_over := false
var _match: Match = null
## Whom the human's moves pay, in words and as choices (PL2b).
var _trade: TradeChoices = null
## The [age, turn] whose notice was last shown, so it opens once a turn.
var _noticed: Array[int] = [0, 0]
## Online: the [age, turn, phase] last drawn, to close what a new one leaves stale.
var _decision_shown: Array[int] = []
## The leader question is put away to look at the table, until *Back to leaders*.
var _leader_prompt_away := false


## Sets up the game to play. Called before the node enters the tree; without
## it the screen starts a default game, so it can also be run on its own.
func configure(setup: MatchSetup) -> void:
	_setup = setup


## Carries on a game restored from its save, instead of starting one. Called
## before the node enters the tree, like `configure()`.
func resume(game_in_progress: Match) -> void:
	_match = game_in_progress


## Plays a game at an online table instead (ON5). Called before the node
## enters the tree, like `configure()`.
func join_online(remote: RemoteMatch) -> void:
	_match = remote


func game() -> Match:
	return _match


func _ready() -> void:
	if _match is RemoteMatch:
		var remote := _match as RemoteMatch
		Log.info("game: online at table %s, %d players, seat %d" % [remote.code(),
			remote.player_count(), remote.human_seat()])
		remote.updated.connect(_on_remote_updated)
		remote.table_changed.connect(_on_table_changed)
		remote.refused.connect(_on_refused)
		remote.closed.connect(_on_closed)
		_decision_shown = [remote.age(), remote.turn(), remote.phase()]
	elif _match != null:
		Log.info("game: resumed, %d players, human at seat %d, seed %d, %d decisions replayed" % [
			_match.player_count(), _match.human_seat(), _match.seed_value(), _match.decisions().size()])
	else:
		if _setup == null:
			_setup = MatchSetup.new()
		_match = _setup.create()
		if _match == null:
			Log.error("game: could not start a %d-player game" % _setup.player_count)
			return
		Log.info("game: %d players, human at seat %d, AI %s, seed %d" % [
			_match.player_count(), _match.human_seat(),
			AiPlayer.Difficulty.find_key(_setup.difficulty), _match.seed_value()])
	_trade = TradeChoices.new(_match)
	_table.set_trade(_trade)
	_trade_prompt.way_chosen.connect(_on_way_chosen)
	_trade_prompt.cancelled.connect(_trade_prompt.close)
	_menu_button.pressed.connect(_game_menu.open)
	_game_menu.settings_requested.connect(_settings.open)
	_game_menu.rules_requested.connect(_rules.open)
	_game_menu.main_menu_requested.connect(_on_menu_requested)
	_table.hand().move_chosen.connect(_on_move_chosen)
	_seventh.seventh_chosen.connect(_on_seventh_chosen)
	_dig.dig_chosen.connect(_on_dig_chosen)
	_leader_prompt.leader_chosen.connect(_on_leader_chosen)
	_leader_prompt.recruit_chosen.connect(_on_recruit_chosen)
	_leader_prompt.table_requested.connect(_on_leader_table_requested)
	_leader_choice_button.pressed.connect(_on_leader_choice_pressed)
	_age_end.dismissed.connect(_on_age_end_dismissed)
	_score.menu_requested.connect(_on_menu_requested)
	_score.table_requested.connect(_show_scores_button)
	_scores_button.pressed.connect(_on_scores_pressed)
	_score.again_requested.connect(_on_again_requested)
	# Chains in one tap from the table (2026-10-26): the rules book, open
	# on its Chains page.
	_chains_button.pressed.connect(_rules.open.bind(RulesBookView.Page.CHAINS))
	_leaders_button.pressed.connect(_on_leaders_pressed)
	if is_inside_tree():
		get_viewport().size_changed.connect(_fit_density)
		_fit_density()
	_save()
	_refresh()
	# A game saved while the human owed a dig or a seventh card opens on it.
	if _match.phase() == Match.Phase.AWAITING_SEVENTH:
		_seventh.open(_match.seventh_options(), _trade)
	elif _match.phase() == Match.Phase.AWAITING_DIG:
		_dig.open(_match.pending_dig().options)


## The table's density follows the canvas width, which `ScreenFit` scales by
## physical size on a handheld. A desktop's canvas is never under 1920 wide,
## so a PC is always desktop unless it is simulating a phone or tablet.
func _fit_density() -> void:
	_table.set_density(ScreenFit.density_for(get_viewport().get_visible_rect().size.x))


## "Age II, turn 3 of 6".
static func status_text(age: int, turn: int) -> String:
	var roman := ROMAN[age] if age >= 0 and age < ROMAN.size() else str(age)
	return "Age %s, turn %d of %d" % [roman, turn, Enums.TURNS_PER_AGE]


## A move from the hand. When both neighbours sell what it needs, the human
## is asked whom to pay first (PL2b); otherwise it is played as it is.
func _on_move_chosen(move: Move) -> void:
	if _trade.has_choice(move):
		_trade_prompt.open(_trade.ways(move), _trade)
		return
	_handle(_match.submit(move))


## The seventh card's action -- asked whom to pay first, as in the hand. The
## prompt stays open under the choice, so *Back* returns to it.
func _on_seventh_chosen(move: Move) -> void:
	if move != null and _trade.has_choice(move):
		_trade_prompt.open(_trade.ways(move), _trade)
		return
	_play_seventh(move)


## The way to pay the human picked, for whichever question is waiting.
func _on_way_chosen(way: Move) -> void:
	_trade_prompt.close()
	if _match.phase() == Match.Phase.AWAITING_SEVENTH:
		_play_seventh(way)
	else:
		_handle(_match.submit(way))


func _play_seventh(move: Move) -> void:
	_seventh.close()
	Log.info("game: seventh card: " + (move.describe() if move != null else "left"))
	_handle(_match.complete_seventh(move))


func _on_dig_chosen(card: CardData) -> void:
	_dig.close()
	Log.info("game: dig: " + (card.title if card != null else "nothing taken"))
	_handle(_match.complete_dig(card))


func _handle(report: TurnReport) -> void:
	_close_what_the_turn_left_behind()
	if not report.ok:
		Log.warn("game: refused: " + ", ".join(report.errors))
		_refresh()
		return
	# Where your cards and coins are, before the redraw moves them (PL4).
	_animator.capture(_table)
	for event: GameEvent in report.events:
		Log.info("event: " + event.describe())
	_save()
	if report.is_awaiting_seventh:
		_seventh.open(_match.seventh_options(), _trade)
	elif report.is_awaiting_dig:
		_dig.open(_match.pending_dig().options)
	if report.age_ended > 0:
		Log.info("game: age %d ended" % report.age_ended)
		_age_end.open(report.age_ended, report.events, _match.snapshots(), _match.human_seat())
	if report.is_finished:
		Log.info("game: finished")
		if _match is RemoteMatch:
			# Nothing left to rejoin (ON6).
			var settings := Settings.current()
			settings.online_table = ""
			settings.save()
	_refresh()
	_animate(report)


## Online, the turn can move on while a card's large view or the choice of
## whom to pay is open -- the timer played this seat, or a view came late --
## and what they offer is then a card no longer held. Closed when the game
## reaches a new decision. Locally the turn only moves on the player's own
## tap, so nothing is ever left open.
func _close_what_the_turn_left_behind() -> void:
	if not _match is RemoteMatch:
		return
	var here: Array[int] = [_match.age(), _match.turn(), _match.phase()]
	if here == _decision_shown:
		return
	_decision_shown = here
	_table.detail().close()
	_trade_prompt.close()


func _on_age_end_dismissed() -> void:
	_age_end.close()
	if _match.phase() == Match.Phase.FINISHED:
		_score.open(_match.standings(), _match.snapshots(), _match.human_seat(), _match.leaders_on())
		_offer_again()
	_show_scores_button()


## The score, again, after *Look at the table* put it away (2026-10-26).
func _on_scores_pressed() -> void:
	_score.open(_match.standings(), _match.snapshots(), _match.human_seat(), _match.leaders_on())
	_offer_again()
	_show_scores_button()


## *Scores* is there once the game is over and its score is put away,
## so the finished table can be looked at -- every board still opens
## its seat view -- and the score brought back.
func _show_scores_button() -> void:
	_scores_button.visible = _match.phase() == Match.Phase.FINISHED and not _score.is_open() \
		and not _age_end.is_open()


func _refresh() -> void:
	var human := _match.human_seat()
	_table.show_table(_match.snapshots(), human)
	# Who has picked, and this seat's own pick while it may still change it
	# (2026-10-25). Alone against the AI neither ever shows: the turn plays
	# as the pick is made.
	_table.show_decisions(DecisionMark.states_for(_match.player_count(), _match.human_seats(),
		_match.waiting_on(), _match.phase()))
	_table.hand().show_options(_match.human_options(), _match.pick_of())
	_show_status()
	_show_notice_once()
	_show_scores_button()
	_was_over = _match.phase() == Match.Phase.FINISHED
	_show_leader_prompt()
	_show_leaders_button()


func _show_status() -> void:
	match _match.phase():
		Match.Phase.FINISHED:
			_status.text = "Game over"
		Match.Phase.AWAITING_SEVENTH:
			_status.text = status_text(_match.age(), _match.turn()) + " -- Babylon's seventh card"
		Match.Phase.AWAITING_DIG:
			_status.text = status_text(_match.age(), _match.turn()) + " -- Halicarnassus digs"
		Match.Phase.AWAITING_DRAFT:
			_status.text = "Choosing leaders -- %d to go" % _match.draft_hand().size()
		Match.Phase.AWAITING_RECRUIT:
			_status.text = status_text(_match.age(), _match.turn()) + " -- recruiting leaders"
		Match.Phase.AWAITING_EXTRA_RECRUIT:
			_status.text = status_text(_match.age(), _match.turn()) + " -- Roma recruits"
		Match.Phase.AWAITING_BURIAL:
			_status.text = status_text(_match.age(), _match.turn()) + " -- Abu Simbel buries"
		_:
			_status.text = status_text(_match.age(), _match.turn())
	if _match is RemoteMatch and _match.phase() != Match.Phase.FINISHED:
		var remote := _match as RemoteMatch
		_status.text += online_status(remote.seconds_left(_now()), remote.waiting_for(), remote.is_closed(),
			remote.is_reconnecting())


## What an online game adds to the status line: the seconds left to decide,
## or whom the table waits for once this seat has decided; while the
## connection is being made again (ON6), only that.
static func online_status(seconds_left: int, waiting_for: int, is_closed: bool,
		is_reconnecting := false) -> String:
	if is_closed:
		return " -- disconnected"
	if is_reconnecting:
		return " -- reconnecting..."
	var text := ""
	if waiting_for > 0:
		text += " -- waiting for %d %s" % [waiting_for, "player" if waiting_for == 1 else "players"]
	if seconds_left >= 0:
		text += " -- %d:%02d left" % [seconds_left / 60, seconds_left % 60]
	return text


## An online game reads its connection every frame, and keeps the countdown
## in the status line current.
func _process(_delta: float) -> void:
	if not _match is RemoteMatch:
		return
	(_match as RemoteMatch).poll(_now())
	_show_status()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## The server turned a decision down: said, and asked again.
func _on_refused(reason: String) -> void:
	Log.warn("game: the server refused: " + reason)
	_notice.open("Not played", sentence(reason))
	_refresh()


## The table closed or the connection dropped.
func _on_closed(reason: String) -> void:
	Log.warn("game: online game ended: " + reason)
	_notice.open("Disconnected", sentence(reason) + ". Use Menu to go back.")
	_show_status()


## Olympia Night's free first or sixth turn, told once per turn it applies.
func _show_notice_once() -> void:
	var text := _match.free_build_notice()
	var here: Array[int] = [_match.age(), _match.turn()]
	if text.is_empty() or here == _noticed:
		return
	_noticed = here
	_notice.open("A free build this turn", text)


## The game as it stands, to disk -- or, once it is over, off it: a finished
## game has nothing to continue.
func _save() -> void:
	if save_dir.is_empty():
		return
	if _match.phase() == Match.Phase.FINISHED:
		SaveStore.delete(save_dir)
	elif not SaveStore.write(SavedGame.of(_match), save_dir):
		Log.warn("game: could not save to " + SaveStore.path(save_dir))


## Back to the menu. Nothing is lost: the game was saved after the last
## decision, and *Continue* picks it up.
## The score's *Play again* or *Rematch* (2026-10-26), with who has asked.
func _offer_again() -> void:
	if not _match is RemoteMatch:
		_score.offer_again(PLAY_AGAIN)
		return
	var remote := _match as RemoteMatch
	var seats: Array = remote.table_info().get("seats", [])
	var own := remote.human_seat()
	var asked: bool = own < seats.size() and (seats[own] as Dictionary).get("rematch", false)
	_score.offer_again(REMATCH, asked)
	_score.show_rematch(ScoreView.rematch_text(seats, own))


func _on_table_changed(_table_info: Dictionary) -> void:
	if _match.phase() == Match.Phase.FINISHED:
		_offer_again()


## Alone: a new game at once -- the same table size, seat and AI level, new
## wonders and cards. Online: this seat asks the table for a rematch, which
## starts when everyone still there has.
func _on_again_requested() -> void:
	if _match is RemoteMatch:
		if (_match as RemoteMatch).ask_rematch():
			Log.info("game: asked for a rematch")
			_score.offer_again(REMATCH, true)
		return
	var setup := MatchSetup.new()
	setup.player_count = _match.player_count()
	setup.human_seat = _match.human_seat()
	setup.difficulty = _setup.difficulty if _setup != null else _ai_level()
	setup.leaders = _match.leaders_on()
	Log.info("game: play again, %d players" % setup.player_count)
	var next: GameController = load(GAME_SCENE_PATH).instantiate()
	next.configure(setup)
	next.save_dir = save_dir
	_replace_with(next)


## The AI's level in a game resumed from its save, which keeps no setup.
func _ai_level() -> AiPlayer.Difficulty:
	var levels := _match.levels()
	for seat in levels.size():
		if seat != _match.human_seat():
			return levels[seat]
	return AiPlayer.Difficulty.MEDIUM


## Online, a view of a game that is not over, after this one was: the
## rematch has begun. It gets a fresh screen on the same connection, and the
## table is remembered again for a rejoin after a restart.
func _on_remote_updated(report: TurnReport) -> void:
	if _was_over and _match.phase() != Match.Phase.FINISHED:
		var remote := _match as RemoteMatch
		Log.info("game: the rematch at table %s began" % remote.code())
		var settings := Settings.current()
		settings.online_table = remote.code()
		settings.save()
		remote.updated.disconnect(_on_remote_updated)
		remote.table_changed.disconnect(_on_table_changed)
		remote.refused.disconnect(_on_refused)
		remote.closed.disconnect(_on_closed)
		var next: GameController = load(GAME_SCENE_PATH).instantiate()
		next.join_online(remote)
		_replace_with(next)
		return
	_handle(report)


## This screen gives way to `next`, a new game's: in a tree, swapped in as
## the current scene; out of one (the tests), only announced.
func _replace_with(next: GameController) -> void:
	replaced.emit(next)
	if not is_inside_tree():
		return
	var tree := get_tree()
	tree.root.add_child(next)
	tree.current_scene = next
	queue_free()


func _on_menu_requested() -> void:
	# Online, the seat is left -- the stand-in plays it from here (ON3).
	if _match is RemoteMatch and not (_match as RemoteMatch).is_closed():
		(_match as RemoteMatch).leave()
	get_tree().change_scene_to_packed.call_deferred(load(MAIN_MENU_PATH))


## The turn just redrawn, animated over the table at the player's speed (PL4)
## and heard (PL5):
## your card's flight and your coins, the others' new cards, and at an age's
## end the war tokens appearing row by row. Nothing waits for it; out of a tree
## -- in every test -- nothing is made at all.
func _animate(report: TurnReport) -> void:
	var speed := Settings.current().animation_speed
	var own := _table.own_snapshot()
	var coins_after := own.coins if own != null else _animator.coins_before()
	_animator.play(AnimationPlan.steps(report.events, _match.human_seat(),
		_animator.coins_before(), coins_after, speed), _table)
	# The same turn heard, in time with what is seen (PL5): nothing is heard
	# out of the running game -- the autoload is not there in a test.
	Audio.play_cues(SoundPlan.cues(report.events, _match.human_seat(),
		coins_after != _animator.coins_before(), speed))
	if report.age_ended > 0:
		_animator.reveal(_age_end.result_rows(), speed)


## `text` as a sentence: its first letter a capital. The server's reasons
## are written to follow a colon, in lower case.
static func sentence(text: String) -> String:
	return text if text.is_empty() else text[0].to_upper() + text.substr(1)


# --- the Leaders expansion (LD8a) ---------------------------------------------

## Opens the leader prompt while this seat owes a leader decision, and closes
## it otherwise. Called on every redraw, so a game reopened on a leader
## decision opens on it too. Put away to look at the table, it stays away
## until *Back to leaders*, or until the question is no longer this seat's.
func _show_leader_prompt() -> void:
	var seat := _match.human_seat()
	var asked := _match.leaders_on() and _match.waiting_on().has(seat) and _match.phase() in [
		Match.Phase.AWAITING_DRAFT, Match.Phase.AWAITING_RECRUIT,
		Match.Phase.AWAITING_EXTRA_RECRUIT, Match.Phase.AWAITING_BURIAL]
	if not asked:
		_leader_prompt_away = false
	_leader_choice_button.visible = _leader_prompt_away
	if not asked or _leader_prompt_away:
		_leader_prompt.close()
		return
	match _match.phase():
		Match.Phase.AWAITING_DRAFT:
			_leader_prompt.open(LeaderPromptView.Mode.DRAFT, _match.draft_hand())
		Match.Phase.AWAITING_RECRUIT:
			_leader_prompt.open(LeaderPromptView.Mode.RECRUIT, [] as Array[LeaderData], _match.recruit_options())
		Match.Phase.AWAITING_EXTRA_RECRUIT:
			_leader_prompt.open(LeaderPromptView.Mode.EXTRA, [] as Array[LeaderData], _match.extra_recruit_options())
		Match.Phase.AWAITING_BURIAL:
			_leader_prompt.open(LeaderPromptView.Mode.BURIAL, _match.snapshots()[seat].leaders.duplicate())
		_:
			_leader_prompt.close()


## A leader kept in the draft, Roma's extra recruit (null: nobody), or the
## leader Abu Simbel buries -- whichever is being asked.
func _on_leader_chosen(leader: LeaderData) -> void:
	_leader_prompt.close()
	Log.info("game: leader: " + (leader.title if leader != null else "none"))
	match _match.phase():
		Match.Phase.AWAITING_DRAFT:
			_handle(_match.draft_pick(leader))
		Match.Phase.AWAITING_EXTRA_RECRUIT:
			_handle(_match.complete_extra_recruit(leader))
		Match.Phase.AWAITING_BURIAL:
			_handle(_match.complete_burial(leader))


## *Look at the table* from a leader question (2026-11-02, the owner's ask):
## the boards are free to open, and the top bar's *Back to leaders* returns.
func _on_leader_table_requested() -> void:
	_leader_prompt_away = true
	_leader_choice_button.visible = true


func _on_leader_choice_pressed() -> void:
	_leader_prompt_away = false
	_leader_choice_button.visible = false
	_leader_hand.close()
	_leader_prompt.show_again()


func _on_recruit_chosen(move: LeaderMove) -> void:
	_leader_prompt.close()
	Log.info("game: recruitment: " + move.describe())
	_handle(_match.recruit(move))


## The top bar's *Leaders (N)* while this seat holds leaders not yet played
## (2026-11-01, the owner's ask): a look at them between the questions. A
## question the rules ask puts the look away.
func _show_leaders_button() -> void:
	var held: Array[LeaderData] = []
	if _match.leaders_on():
		held = _match.leader_hand_of(_match.human_seat())
	_leaders_button.visible = not held.is_empty() and _match.phase() != Match.Phase.FINISHED
	_leaders_button.text = "Leaders (%d)" % held.size()
	if held.is_empty() or _leader_prompt.is_open():
		_leader_hand.close()


func _on_leaders_pressed() -> void:
	_leader_hand.open(LeaderPromptView.Mode.LOOK, _match.leader_hand_of(_match.human_seat()))
