class_name NetInputBuffer
extends RefCounted
## Host side jitter buffer for the input commands of one remote kart. Exactly one client tick is
## consumed per host physics tick, so the host simulates the same input sequence, tick by tick, that
## the client predicted with. Without it bursts and gaps on the line turn into position errors.
## The delay adapts: a dry buffer holds the clock (one tick more delay), and a buffer that never got
## close to empty for a while is shortened again.

const TARGET := 2            # commands kept waiting after a (re)start
const MAX_DEPTH := 12        # more than this waiting: jump forward (200 ms)
const WINDOW := 120          # ticks between checks whether the delay can shrink
const COAST_AFTER := 45      # ticks without any command until the kart lets go of the pedals

var play := 0                # last client tick that was consumed (acknowledged in the snapshots)
var dry_ticks := 0

var _started := false
var _newest := 0
var _cmds: Dictionary = {}   # tick -> InputCmd
var _low := MAX_DEPTH
var _window := 0


func push(cmd: NetCodec.InputCmd) -> void:
	if _started and cmd.tick <= play:
		return
	if not _cmds.has(cmd.tick):
		_cmds[cmd.tick] = cmd
	_newest = maxi(_newest, cmd.tick)


func depth() -> int:
	return maxi(0, _newest - play) if _started else 0


func should_coast() -> bool:
	return dry_ticks >= COAST_AFTER


## Advances one host tick. Returns the commands to apply, oldest first: normally one, none while the
## buffer is dry or the packet was lost (the kart keeps its last input), several after a jump.
func step() -> Array[NetCodec.InputCmd]:
	var out: Array[NetCodec.InputCmd] = []
	if not _started:
		if _cmds.is_empty():
			return out
		_started = true
		play = maxi(0, _newest - TARGET - 1)
	var waiting := _newest - play
	if waiting <= 0:
		dry_ticks += 1
		_low = 0
		return out
	dry_ticks = 0
	var take := 1
	_low = mini(_low, waiting - 1)
	_window += 1
	if waiting > MAX_DEPTH:
		take = waiting - TARGET
	elif _window >= WINDOW:
		if _low > 1:
			take = 2
		_window = 0
		_low = MAX_DEPTH
	if take > 1:
		# A jump may skip more ticks than were ever received; drop everything older in one go.
		var ticks := _cmds.keys()
		ticks.sort()
		for t: int in ticks:
			if t <= play + take:
				if t > play:
					out.append(_cmds[t])
				_cmds.erase(t)
		play += take
		return out
	play += 1
	if _cmds.has(play):
		out.append(_cmds[play])
		_cmds.erase(play)
	return out
