class_name RateLimit
extends RefCounted

## How many messages one connection may send, as a bucket of tokens (session
## ON4): each message spends one, and they come back at a steady rate up to a
## ceiling. A burst -- a player clicking fast, or a device catching up after
## a stall -- is fine; a steady flood runs the bucket dry and is refused.
##
## Pure, with the time handed in, so it is tested in the suite.

## What to do with a message: read it; refuse it, asking the sender to slow
## down; or close the connection, after `MAX_STRIKES` refusals in a row. A
## message that passes clears the strikes, so a player who bursts now and
## then over an evening is never cut off for it.
enum Verdict { PASS, SLOW_DOWN, CUT_OFF }

const MAX_STRIKES := 20

var capacity := 20.0
var per_second := 10.0

var _tokens := 0.0
var _last := 0.0
var _strikes := 0


func _init(p_capacity := 20.0, p_per_second := 10.0, now := 0.0) -> void:
	capacity = p_capacity
	per_second = p_per_second
	_tokens = capacity
	_last = now


## The verdict on a message arriving at `now`.
func check(now: float) -> Verdict:
	if allow(now):
		_strikes = 0
		return Verdict.PASS
	_strikes += 1
	return Verdict.CUT_OFF if _strikes > MAX_STRIKES else Verdict.SLOW_DOWN


## Whether a message arriving at `now` may be read; spends a token if so.
func allow(now: float) -> bool:
	_tokens = minf(capacity, _tokens + maxf(0.0, now - _last) * per_second)
	_last = now
	if _tokens < 1.0:
		return false
	_tokens -= 1.0
	return true
