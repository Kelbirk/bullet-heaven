class_name SystemMessages
extends RefCounted
## System message text and the pop-up queue (docs/design.md, "Defaults to tune"). Templates come
## from data/story/system_messages.json, loaded once; text() fills their {name} fields. A
## template is a string, or { "text": ..., "closes_on": ... } to say how its pop-up leaves:
##   "dismiss" (the default): status updates, quests and the like stay until the player presses
##     dismiss_message (F, gamepad Y).
##   "level_picked": a level-up stays until that level's upgrade pick is made.
## An instance is a queue: post() adds a message, at most MAX_VISIBLE are on screen in posting
## order, dismiss() and close() remove one. Nothing here pauses or reads input: the message
## panel (scripts/ui/message_panel.gd) draws a queue and calls dismiss(); game.gd calls close().

const MESSAGES_PATH: String = "res://data/story/system_messages.json"
## Messages on screen at once; later posts wait their turn.
const MAX_VISIBLE: int = 4
const CLOSE_DISMISS: StringName = &"dismiss"
const CLOSE_LEVEL_PICKED: StringName = &"level_picked"
const CLOSE_RULES: Array[StringName] = [CLOSE_DISMISS, CLOSE_LEVEL_PICKED]
const TEXT_KEY: String = "text"
const CLOSES_ON_KEY: String = "closes_on"
## Pop-ups: posted to the queue, so they use the bracketed System style.
const POPUP_IDS: Array[StringName] = [
	&"level_up", &"boss_spawn", &"gate_cleared", &"defeat", &"stat_up", &"skill_unlocked",
	&"rank_up", &"gate_left", &"gate_locked",
]
## Every id the code asks for; validate_data.gd checks each exists in the JSON.
const REQUIRED_IDS: Array[StringName] = [
	&"level_up", &"boss_spawn", &"gate_cleared", &"defeat", &"stat_up", &"skill_unlocked",
	&"rank_up", &"gate_left", &"gate_locked",
	&"status_title", &"upgrade_title", &"results_defeat", &"results_clear", &"results_left",
	&"results_skill", &"pause_title", &"resume", &"leave_gate",
	&"gate_entry", &"gate_status_cleared", &"gate_status_locked",
	&"dismiss_hint", &"more_waiting",
	&"game_title", &"new_game", &"continue", &"confirm_overwrite", &"confirm_yes", &"confirm_no",
	&"dialogue_next", &"dialogue_skip",
	&"prompt_talk", &"prompt_gate", &"gate_reward_first", &"gate_reward_skill", &"gate_reward_repeat",
	&"gate_enter", &"gate_cancel", &"status_close", &"hub_menu_title", &"return_to_title", &"quit_game",
]


## One queued pop-up.
class Message:
	var id: StringName
	var text: String
	var closes_on: StringName

	func _init(message_id: StringName, message_text: String, rule: StringName) -> void:
		id = message_id
		text = message_text
		closes_on = rule


## id → template text.
static var templates: Dictionary[StringName, String] = {}
## id → close rule, for templates given as objects; every other id closes on CLOSE_DISMISS.
static var close_rules: Dictionary[StringName, StringName] = {}
static var _loaded: bool = false

## Every posted message not yet closed, oldest first. The first MAX_VISIBLE are on screen.
var _queue: Array[Message] = []


## Loads the templates once. Safe to call repeatedly.
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var raw: Dictionary = read_file(MESSAGES_PATH)
	for key: Variant in raw:
		var id: StringName = StringName(str(key))
		templates[id] = entry_text(raw[key])
		close_rules[id] = entry_rule(raw[key])


## The JSON object in a file, or an empty dictionary if it cannot be read.
static func read_file(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("SystemMessages: %s is not a JSON object" % path)
		return {}
	return parsed


## The text of one JSON entry: the string itself, or an object's "text".
static func entry_text(entry: Variant) -> String:
	if entry is Dictionary:
		return str((entry as Dictionary).get(TEXT_KEY, ""))
	return str(entry)


## The close rule of one JSON entry: an object's "closes_on", else CLOSE_DISMISS.
static func entry_rule(entry: Variant) -> StringName:
	if entry is Dictionary:
		return StringName(str((entry as Dictionary).get(CLOSES_ON_KEY, CLOSE_DISMISS)))
	return CLOSE_DISMISS


## The text for a message id with its {name} fields filled from args. An unknown id reports an
## error and shows the bare id, so a missing template is visible but not fatal.
static func text(id: StringName, args: Dictionary = {}) -> String:
	ensure_loaded()
	if not templates.has(id):
		push_error("SystemMessages: no template for %s" % id)
		return String(id)
	return templates[id].format(args)


## How a pop-up with this id leaves the screen (one of CLOSE_RULES).
static func closes_on(id: StringName) -> StringName:
	ensure_loaded()
	return close_rules.get(id, CLOSE_DISMISS)


## Queues the message for this id. Never pauses the tree.
func post(id: StringName, args: Dictionary = {}) -> void:
	_queue.append(Message.new(id, text(id, args), closes_on(id)))


## The player's dismiss: removes the oldest message on screen that closes on CLOSE_DISMISS.
## Returns false if there was none.
func dismiss() -> bool:
	var count: int = mini(_queue.size(), MAX_VISIBLE)
	for i: int in count:
		if _queue[i].closes_on == CLOSE_DISMISS:
			_queue.remove_at(i)
			return true
	return false


## Removes the oldest message, on screen or waiting, that closes on this rule (e.g. a level
## pick). Returns false if there was none.
func close(rule: StringName) -> bool:
	for i: int in _queue.size():
		if _queue[i].closes_on == rule:
			_queue.remove_at(i)
			return true
	return false


## The messages on screen, oldest first.
func shown_messages() -> Array[Message]:
	return _queue.slice(0, MAX_VISIBLE)


## The text of the messages on screen, oldest first.
func shown() -> Array[String]:
	var out: Array[String] = []
	for message: Message in shown_messages():
		out.append(message.text)
	return out


## How many messages wait for a free slot.
func waiting_count() -> int:
	return maxi(_queue.size() - MAX_VISIBLE, 0)


func clear() -> void:
	_queue.clear()
