class_name HubWorld
extends Node2D
## The walkable hub's contents (docs/design.md, "The hub"), from a HubLayout: the floor (its
## tiled map, baked once by HubMap, and its live props, else a plain rect of the bounds), gate
## portals (the layout's looping gate_frames, else circles colored by rank) labeled in the rank's
## color with rank, name and Cleared or Locked, and characters (an
## idle animation from their HubNpc sprite_frames, else a colored circle) with their names and a ! while
## they have a scene not seen yet. Draws everything in one _draw(),
## plus an interact prompt under whatever is in reach (focus). Things are solid: push_out()
## keeps the player out of them. Rows in parallel arrays, like the run's managers.

enum Kind { GATE, NPC }

const GATE_RADIUS: float = 40.0
const NPC_RADIUS: float = 16.0
## How far past touching the player can be and still interact.
const INTERACT_REACH: float = 28.0
const FLOOR_COLOR: Color = Color(0.12, 0.12, 0.17)
const BORDER_COLOR: Color = Color(1.0, 1.0, 1.0, 0.3)
const BORDER_WIDTH: float = 3.0
const RANK_COLORS: Dictionary[StringName, Color] = {
	&"E": Color(0.55, 0.8, 0.55), &"D": Color(0.45, 0.65, 1.0), &"C": Color(0.75, 0.5, 1.0),
	&"B": Color(1.0, 0.7, 0.3), &"A": Color(1.0, 0.4, 0.35), &"S": Color(1.0, 0.9, 0.4),
}
const GATE_FILL_DARKEN: float = 0.6
const LOCKED_ALPHA: float = 0.3
const RING_WIDTH: float = 4.0
const ARC_POINTS: int = 48
const FOCUS_COLOR: Color = Color(1.0, 0.9, 0.4)
const FOCUS_WIDTH: float = 2.0
## Gap between the focus ring and the thing in reach.
const FOCUS_GAP: float = 6.0
const TEXT_COLOR: Color = Color.WHITE
const LABEL_FONT_SIZE: int = 16
const LABEL_WIDTH: float = 360.0
const LABEL_GAP: float = 10.0
const UNSEEN_MARK: String = "!"
## Seconds between neighbouring animated props' loops, so braziers do not flicker in step.
const ANIM_PHASE_STEP: float = 0.618034
const INTERACT_ACTION: StringName = &"interact"

var layout: HubLayout
## One row per gate or character: what it is, its gate or character id, where it stands, how
## big it is, and the HubNpc for characters (null for gates).
var kinds: PackedInt32Array = []
var ids: Array[StringName] = []
var positions: PackedVector2Array = []
var radii: PackedFloat32Array = []
var npcs: Array[HubNpc] = []
## The row in interact reach (set by the hub each step), or -1.
var focus: int = -1
## Seconds of idle animation so far; advance() moves it on.
var anim_time: float = 0.0
## The layout's tiled floor and props, baked by setup(), or null for a plain floor.
var map_texture: ImageTexture


## Fills the rows from a layout. Gates it places that ContentDB does not know are left out
## (validate_data.gd reports them).
func setup(next: HubLayout) -> void:
	layout = next
	map_texture = HubMap.bake(layout)
	kinds.clear()
	ids.clear()
	positions.clear()
	radii.clear()
	npcs.clear()
	focus = -1
	for i: int in mini(layout.gate_ids.size(), layout.gate_positions.size()):
		if ContentDB.gate(layout.gate_ids[i]) != null:
			_add(Kind.GATE, layout.gate_ids[i], layout.gate_positions[i], GATE_RADIUS, null)
	for npc: HubNpc in layout.npcs:
		_add(Kind.NPC, npc.character_id, npc.position, NPC_RADIUS, npc)
	queue_redraw()


## Moves character idle animations on by delta seconds.
func advance(delta: float) -> void:
	anim_time += delta


func count() -> int:
	return ids.size()


## The row of this gate or character, or -1.
func index_of(kind: Kind, id: StringName) -> int:
	for i: int in count():
		if kinds[i] == kind and ids[i] == id:
			return i
	return -1


## The closest row a body at pos (of this radius) can interact with, or -1.
func nearest(pos: Vector2, radius: float) -> int:
	var best: int = -1
	var best_gap: float = INTERACT_REACH
	for i: int in count():
		var gap: float = pos.distance_to(positions[i]) - radii[i] - radius
		if gap <= best_gap:
			best = i
			best_gap = gap
	return best


## pos moved out of every gate and character a body of this radius would overlap.
func push_out(pos: Vector2, radius: float) -> Vector2:
	var out: Vector2 = pos
	for i: int in count():
		var away: Vector2 = out - positions[i]
		var min_distance: float = radii[i] + radius
		if away.length() < min_distance:
			var direction: Vector2 = away.normalized() if not away.is_zero_approx() else Vector2.DOWN
			out = positions[i] + direction * min_distance
	return out


## A gate's label: rank, display name, and Cleared or Locked.
static func gate_label(gate: GateData) -> String:
	var status: String = ""
	if Meta.state.is_cleared(gate.id):
		status = SystemMessages.text(&"gate_status_cleared")
	elif not Meta.state.is_gate_available(gate):
		status = SystemMessages.text(&"gate_status_locked")
	return SystemMessages.text(&"gate_entry",
		{ "rank": gate.rank, "name": Meta.state.display_name(gate), "status": status })


## Whether a character has a scene to say that the player has not seen.
static func has_unseen(npc: HubNpc) -> bool:
	var scene_id: StringName = Meta.state.talk_scene(npc)
	return scene_id != &"" and not Meta.state.has_seen(scene_id)


func _add(kind: Kind, id: StringName, pos: Vector2, radius: float, npc: HubNpc) -> void:
	kinds.append(kind)
	ids.append(id)
	positions.append(pos)
	radii.append(radius)
	npcs.append(npc)


func _draw() -> void:
	if layout == null:
		return
	_draw_floor()
	_draw_live_props()
	for i: int in count():
		if kinds[i] == Kind.GATE:
			_draw_gate(i)
		else:
			_draw_npc(i)
	if focus >= 0 and focus < count():
		var pos: Vector2 = positions[focus]
		if not _has_sprite(focus):  # a ring around a whole sprite would be huge; the prompt shows it
			draw_arc(pos, radii[focus] + FOCUS_GAP, 0.0, TAU, ARC_POINTS, FOCUS_COLOR, FOCUS_WIDTH)
		var prompt_id: StringName = &"prompt_gate" if kinds[focus] == Kind.GATE else &"prompt_talk"
		var prompt: String = SystemMessages.text(prompt_id,
			{ "key": MessagePanel.action_key_name(INTERACT_ACTION) })
		_label(pos + Vector2(0.0, _extent(focus) + LABEL_GAP + LABEL_FONT_SIZE * 2.0), prompt, FOCUS_COLOR)


func _draw_floor() -> void:
	if map_texture == null:
		draw_rect(layout.bounds, FLOOR_COLOR)
		draw_rect(layout.bounds, BORDER_COLOR, false, BORDER_WIDTH)
		return
	draw_texture(map_texture, layout.map_origin())


## The layout's live props (the baked map holds the rest); loops are each a phase step apart.
func _draw_live_props() -> void:
	for i: int in layout.props.size():
		var prop: HubProp = layout.props[i]
		if not prop.is_live():
			continue
		var texture: Texture2D = prop.frame_texture(anim_time + i * ANIM_PHASE_STEP)
		draw_set_transform(prop.position, 0.0,
			Vector2(-1.0 if prop.flip_h else 1.0, 1.0) * prop.draw_scale(layout.tile_scale))
		draw_texture(texture, -texture.get_size() * 0.5)
		draw_set_transform(Vector2.ZERO)


func _draw_gate(i: int) -> void:
	var gate: GateData = ContentDB.gate(ids[i])
	var color: Color = RANK_COLORS.get(gate.rank, TEXT_COLOR)
	var available: bool = Meta.state.is_gate_available(gate)
	if _has_sprite(i):
		var texture: Texture2D = layout.gate_texture(anim_time + i * ANIM_PHASE_STEP)
		draw_set_transform(positions[i], 0.0, Vector2.ONE * SpriteLoop.ART_SCALE)
		draw_texture(texture, -texture.get_size() * 0.5,
			Color(1.0, 1.0, 1.0, 1.0 if available else LOCKED_ALPHA))
		draw_set_transform(Vector2.ZERO)
	else:
		var ring: Color = color
		if not available:
			ring.a = LOCKED_ALPHA
		draw_circle(positions[i], radii[i], ring.darkened(GATE_FILL_DARKEN))
		draw_arc(positions[i], radii[i], 0.0, TAU, ARC_POINTS, ring, RING_WIDTH)
	_label(positions[i] - Vector2(0.0, _extent(i) + LABEL_GAP), gate_label(gate), color)


func _draw_npc(i: int) -> void:
	var character: StoryManager.Character = StoryManager.character(ids[i])
	if _has_sprite(i):
		_draw_sprite(i)
	else:
		var color: Color = character.color if character != null else StoryManager.FALLBACK_COLOR
		draw_circle(positions[i], radii[i], color)
	var name_text: String = character.display_name if character != null else String(ids[i])
	_label(positions[i] + Vector2(0.0, _extent(i) + LABEL_GAP + LABEL_FONT_SIZE), name_text, TEXT_COLOR)
	if has_unseen(npcs[i]):
		_label(positions[i] - Vector2(0.0, _extent(i) + LABEL_GAP), UNSEEN_MARK, FOCUS_COLOR)


## The current idle frame, centered on the character like the player's sprite.
func _draw_sprite(i: int) -> void:
	var npc: HubNpc = npcs[i]
	var texture: Texture2D = npc.frame_texture(anim_time)
	draw_set_transform(positions[i], 0.0,
		Vector2(-1.0 if npc.flip_h else 1.0, 1.0) * SpriteLoop.ART_SCALE)
	draw_texture(texture, -texture.get_size() * 0.5)
	draw_set_transform(Vector2.ZERO)


func _has_sprite(i: int) -> bool:
	if kinds[i] == Kind.GATE:
		return layout.gate_frames != null
	return npcs[i] != null and npcs[i].sprite_frames != null


## How far labels sit above and below a row's center: half the frame for a sprite, else the radius.
func _extent(i: int) -> float:
	if not _has_sprite(i):
		return radii[i]
	var frame: Texture2D = layout.gate_texture(0.0) if kinds[i] == Kind.GATE else npcs[i].frame_texture(0.0)
	return frame.get_height() * SpriteLoop.ART_SCALE * 0.5


## Text centered on x, with its baseline at y.
func _label(at: Vector2, text: String, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(at.x - LABEL_WIDTH * 0.5, at.y), text,
		HORIZONTAL_ALIGNMENT_CENTER, LABEL_WIDTH, LABEL_FONT_SIZE, color)
