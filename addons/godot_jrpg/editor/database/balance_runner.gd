## Tries battles in the background, one request at a time. See [JRPGBalance].
@tool
extends Node

## In seconds.
const INTERVAL := 0.3
## Without a new result for this long, something is wrong with the game.
const PATIENCE := 90.0

## There are new results, or it started or ended.
signal changed

var process: int = -1
var results: Dictionary = {}
var total: int = 0
var done: int = 0
## When the current request started, in seconds since 1970.
var started: int = 0
## Without news, in seconds.
var waited: float = 0.0
## Why the last request ended early, or empty.
var problem: String = ""
var asked: Array = []
var timer: Timer

func _ready() -> void:
	results = JRPGBalance.read_results()
	timer = Timer.new()
	timer.wait_time = INTERVAL
	timer.timeout.connect(_on_timer_timeout)
	add_child(timer)

func _exit_tree() -> void:
	stop()

func is_running() -> bool:
	return process > 0

func start(requests: Array, is_wide: bool, team_skills: PackedStringArray) -> void:
	if is_running() or requests.is_empty():
		return
	asked = requests
	total = requests.size()
	done = 0
	waited = 0.0
	started = int(Time.get_unix_time_from_system())
	process = JRPGBalance.start(requests, is_wide, team_skills)
	problem = "" if is_running() else "The game couldn't be started."
	if is_running():
		timer.start()
	changed.emit()

func stop() -> void:
	if is_running() and OS.is_process_running(process):
		OS.kill(process)
	process = -1
	if timer:
		timer.stop()

func cancel() -> void:
	stop()
	changed.emit()

func _on_timer_timeout() -> void:
	# In this order, so the last results are never missed.
	var has_ended := not OS.is_process_running(process)
	var before := done
	results = JRPGBalance.read_results()
	done = asked.filter(func(request: Dictionary): return int(results.get(request.key, {}).get("time", 0)) >= started).size()
	waited = 0.0 if done > before else waited + INTERVAL
	if has_ended or waited > PATIENCE:
		stop()
		if done < total:
			problem = "The game stopped after %d of %d battles. Press F5 to look for an error." % [done, total]
		changed.emit()
	elif done > before:
		changed.emit()

## The result of a battle, by [method JRPGBalance.get_key], or an empty one.
func get_result(key: String) -> Dictionary:
	return results.get(key, {})
