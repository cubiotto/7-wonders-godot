class_name NetTest
extends RefCounted

## The pure parts of the connection layer (session ON4): the rate limit and
## the server's command line. The sockets themselves are checked by the
## loopback probe, `tools/net_probe.gd` -- the suite never opens a port.


func run(t) -> void:
	_test_the_rate_limit(t)
	_test_the_command_line(t)
	_test_the_limits_agree(t)


func _test_the_rate_limit(t) -> void:
	t.section("net: a connection may burst, but not flood")
	var rate := RateLimit.new(20.0, 10.0, 0.0)
	var allowed := 0
	for index in 30:
		allowed += 1 if rate.allow(0.0) else 0
	t.check(allowed == 20, "a burst of 30 at once: the first 20 pass (%d)" % allowed)
	t.check(not rate.allow(0.05), "and the bucket is dry a moment later")
	t.check(rate.allow(0.1), "a tenth of a second brings one back")
	t.check(not rate.allow(0.1), "only one")
	var steady := 0
	var now := 1.0
	for index in 100:
		now += 0.1
		steady += 1 if rate.allow(now) else 0
	t.check(steady == 100, "ten a second, steadily, always passes (%d of 100)" % steady)
	var idle := RateLimit.new(20.0, 10.0, 0.0)
	for index in 20:
		idle.allow(0.0)
	var after := 0
	for index in 30:
		after += 1 if idle.allow(3600.0) else 0
	t.check(after == 20, "an hour's rest refills the bucket to its ceiling, no higher (%d)" % after)
	var back := RateLimit.new(20.0, 10.0, 5.0)
	for index in 20:
		back.allow(5.0)
	t.check(not back.allow(4.0), "a clock that steps back refills nothing")

	# The strikes: 20 refusals in a row are allowed, the 21st cuts off -- and
	# any message that passes starts the count again.
	var strikes := RateLimit.new(20.0, 10.0, 0.0)
	for index in 20:
		strikes.check(0.0)
	var verdicts := {}
	for index in 20:
		var verdict := strikes.check(0.0)
		verdicts[verdict] = verdicts.get(verdict, 0) + 1
	t.check(verdicts == {RateLimit.Verdict.SLOW_DOWN: 20}, "twenty over the limit are told to slow down")
	t.check(strikes.check(0.0) == RateLimit.Verdict.CUT_OFF, "the twenty-first is cut off")
	var forgiven := RateLimit.new(20.0, 10.0, 0.0)
	for index in 35:
		forgiven.check(0.0)
	t.check(forgiven.check(1.0) == RateLimit.Verdict.PASS, "15 strikes, then a message a second later passes")
	var again := 0
	for index in 15:
		again += 1 if forgiven.check(1.0) == RateLimit.Verdict.CUT_OFF else 0
	for index in 10:
		forgiven.check(1.0)
	t.check(again == 0, "and the strikes start again from none, not from 15")


func _test_the_command_line(t) -> void:
	t.section("net: the server's command line")
	t.check(ServerMain.wants_server(PackedStringArray(["--server"])), "--server asks for the server")
	t.check(not ServerMain.wants_server(PackedStringArray(["--screen=2400x1080@400"])), "other arguments do not")
	t.check(ServerMain.port_from(PackedStringArray(["--server"])) == ServerMain.DEFAULT_PORT,
		"no port given: %d" % ServerMain.DEFAULT_PORT)
	t.check(ServerMain.port_from(PackedStringArray(["--server", "--port=24500"])) == 24500, "--port=24500")
	var bad := 0
	for arg in ["--port=", "--port=0", "--port=65536", "--port=abc", "--port=-5", "--port=80.5"]:
		bad += 1 if ServerMain.port_from(PackedStringArray([arg])) == -1 else 0
	t.check(bad == 6, "a port that is not one is refused (%d of 6)" % bad)


func _test_the_limits_agree(t) -> void:
	t.section("net: the connection's limits leave room for the protocol's")
	t.check(NetServer.INBOUND_BYTES > Protocol.MAX_PICK_BYTES,
		"the server's buffer holds any pick the protocol allows (%d > %d)" % [NetServer.INBOUND_BYTES, Protocol.MAX_PICK_BYTES])
	t.check(NetClient.INBOUND_BYTES > Protocol.MAX_VIEW_BYTES,
		"a device's buffer holds the largest view (%d > %d)" % [NetClient.INBOUND_BYTES, Protocol.MAX_VIEW_BYTES])
	t.check(NetServer.OUTBOUND_BYTES > Protocol.MAX_VIEW_BYTES, "and the server can send one")
