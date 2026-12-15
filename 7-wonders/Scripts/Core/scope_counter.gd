class_name ScopeCounter
extends RefCounted

## Counts what a scoped effect looks at: cards by colour and wonder stages,
## across a seat and/or its two neighbours.
##
## Almost every conditional effect in the game is "N per X in these cities",
## and the only thing that varies is which cities and which X. Pulling the
## counting out here means the turn loop (commercial coins, paid on build) and
## the scorer (the same cards' victory points, and every guild) count the same
## way by construction rather than by coincidence.
##
## ## The scopes
##
##   SELF                 the seat alone
##   NEIGHBOURS           its two neighbours, and NOT itself
##   SELF_AND_NEIGHBOURS  all three
##
## `NEIGHBOURS` excluding the seat is the one that catches people out. Six of
## the ten guilds use it, and every one of them scores nothing for the owner's
## own cards.
##
## ## Cards, not production
##
## These count **cards**, never resources. A board that produces Stone is not a
## brown card, and a wonder stage that produces Glass is not a grey one — the
## rulebook is explicit: "Ressources produced by boards are NOT considered as
## cards (Vineyard, Bazar, Guilds, ...)". Counting production instead would
## quietly inflate half the yellow and purple cards in the game.


## Total cards of any of `colors`, across the cities in scope.
##
## Colours are counted independently and summed, which is right because a card
## has exactly one colour — the Shipowners Guild asks for brown, grey and
## purple and can never count one card twice.
static func count_colors(state: GameState, seat: int,
		colors: Array[Enums.CardColor], scope: Enums.Scope) -> int:
	var total := 0
	for other in _seats_in_scope(state, seat, scope):
		var city := state.seat_at(other).city
		for color in colors:
			total += city.count_of_color(color)
	return total


## Total wonder stages built, across the cities in scope.
static func count_stages(state: GameState, seat: int, scope: Enums.Scope) -> int:
	var total := 0
	for other in _seats_in_scope(state, seat, scope):
		total += state.seat_at(other).wonder.built_count
	return total


## The seats a scope covers. Never empty, and never contains a seat twice:
## with three players minimum, a seat's two neighbours are always distinct
## from each other and from the seat.
static func _seats_in_scope(state: GameState, seat: int,
		scope: Enums.Scope) -> Array[int]:
	var seats: Array[int] = []
	if scope == Enums.Scope.SELF or scope == Enums.Scope.SELF_AND_NEIGHBOURS:
		seats.append(seat)
	if scope == Enums.Scope.NEIGHBOURS or scope == Enums.Scope.SELF_AND_NEIGHBOURS:
		seats.append(state.left_of(seat))
		seats.append(state.right_of(seat))
	return seats
