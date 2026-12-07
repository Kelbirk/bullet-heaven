class_name SystemMessages
extends RefCounted
## System message text and the pop-up queue (docs/design.md, "Defaults to tune"). Templates come
## from data/story/system_messages.json (id → string), loaded once; text() fills their {name}
## fields. An instance is a queue: post() adds a message, at most MAX_VISIBLE are on screen in
## posting order, and each stays until the player presses dismiss_message (F, gamepad Y), which
## removes the oldest. Level-ups post nothing: the upgrade menu already says so. Nothing here
## pauses or reads input: the message panel (scripts/ui/message_panel.gd) draws a queue and calls
## dismiss().

const MESSAGES_PATH: String = "res://data/story/system_messages.json"
## Messages on screen at once; later posts wait their turn.
const MAX_VISIBLE: int = 4
## Pop-ups: posted to the queue, so they use the bracketed System style.
const POPUP_IDS: Array[StringName] = [
	&"boss_spawn", &"gate_cleared", &"defeat", &"stat_up", &"skill_unlocked",
	&"rank_up", &"gate_left", &"gate_locked",
]
## Every id the code asks for; validate_data.gd checks each exists in the JSON. stat_up is for
## stat changes the player did not make (spending a point posts nothing); none exist yet.
const REQUIRED_IDS: Array[StringName] = [
	&"boss_spawn", &"gate_cleared", &"defeat", &"stat_up", &"skill_unlocked",
	&"rank_up", &"gate_left", &"gate_locked",
	&"status_title", &"upgrade_title", &"results_defeat", &"results_clear", &"results_left",
	&"results_skill", &"pause_title", &"resume", &"leave_gate",
	&"gate_entry", &"gate_status_cleared", &"gate_status_locked",
	&"dismiss_hint", &"more_waiting",
	&"game_title", &"new_game", &"continue", &"confirm_overwrite", &"confirm_yes", &"confirm_no",
	&"dialogue_next", &"dialogue_skip", &"talk_status",
	&"prompt_talk", &"prompt_gate", &"gate_reward_first", &"gate_reward_skill", &"gate_reward_repeat",
	&"gate_enter", &"gate_cancel", &"status_close", &"hub_menu_title", &"return_to_title", &"quit_game",
]


## id → template text.
static var templates: Dictionary[StringName, String] = {}
static var _loaded: bool = false

## The text of every posted message not yet dismissed, oldest first. The first MAX_VISIBLE are
## on screen.
var _queue: Array[String] = []


## Loads the templates once. Safe to call repeatedly.
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var raw: Dictionary = read_file(MESSAGES_PATH)
	for key: Variant in raw:
		var id: StringName = StringName(str(key))
		templates[id] = str(raw[key])


## The JSON object in a file, or an empty dictionary if it cannot be read.
static func read_file(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("SystemMessages: %s is not a JSON object" % path)
		return {}
	return parsed


## The text for a message id with its {name} fields filled from args. An unknown id reports an
## error and shows the bare id, so a missing template is visible but not fatal.
static func text(id: StringName, args: Dictionary = {}) -> String:
	ensure_loaded()
	if not templates.has(id):
		push_error("SystemMessages: no template for %s" % id)
		return String(id)
	return templates[id].format(args)


## Queues the message for this id. Never pauses the tree.
func post(id: StringName, args: Dictionary = {}) -> void:
	_queue.append(text(id, args))


## The player's dismiss: removes the oldest message. Returns false if there was none.
func dismiss() -> bool:
	if _queue.is_empty():
		return false
	_queue.remove_at(0)
	return true


## The text of the messages on screen, oldest first.
func shown() -> Array[String]:
	return _queue.slice(0, MAX_VISIBLE)


## How many messages wait for a free slot.
func waiting_count() -> int:
	return maxi(_queue.size() - MAX_VISIBLE, 0)


func clear() -> void:
	_queue.clear()
