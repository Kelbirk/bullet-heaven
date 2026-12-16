class_name BlobTiles
extends Resource
## A blob terrain sheet (docs/design.md, "Gate maps"): one terrain (the bandit camp's grass)
## drawn over a base (its trampled dirt), with a tile for each of the 47 ways a cell's eight
## neighbours can hold the terrain. ArenaMapBaker picks a terrain cell's tile by that neighbour
## mask; a shape the sheet lacks is put together from the quarters of tiles that have it.

## Neighbour bits of a mask, clockwise from north. A corner counts only when both sides beside
## it hold the terrain too (canonical()), which is what leaves 47 shapes out of 256.
const N: int = 1
const NE: int = 2
const E: int = 4
const SE: int = 8
const S: int = 16
const SW: int = 32
const W: int = 64
const NW: int = 128
const ALL_NEIGHBOURS: int = 255
## Each corner bit and the two side bits it needs.
const CORNERS: PackedInt32Array = [NE, SE, SW, NW]
const CORNER_SIDES: PackedInt32Array = [N | E, S | E, S | W, N | W]
## A slot's mask when it holds the plain base (no terrain at all).
const BASE_SLOT: int = -1
## A slot's mask when it holds nothing to use.
const UNUSED_SLOT: int = -2
## The neighbour bits each quarter of a tile shows, and where that quarter sits, in halves of a
## tile: top left, top right, bottom left, bottom right.
const QUARTER_BITS: PackedInt32Array = [N | W | NW, N | E | NE, S | W | SW, S | E | SE]
const QUARTER_CORNERS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]

## The sheet (assets/Maps/), a grid of tile_size squares.
@export var texture: Texture2D
@export var tile_size: int = 64
## One mask per slot of the sheet, in reading order: its canonical neighbour mask, BASE_SLOT or
## UNUSED_SLOT. Slots that share a mask are variants, picked at random per cell.
@export var slot_masks: PackedInt32Array = []


## mask with every corner bit dropped whose two sides are not both set.
static func canonical(mask: int) -> int:
	var result: int = mask & (N | E | S | W)
	for i: int in CORNERS.size():
		if mask & CORNERS[i] and (mask & CORNER_SIDES[i]) == CORNER_SIDES[i]:
			result |= CORNERS[i]
	return result


## The 47 canonical masks.
static func all_masks() -> PackedInt32Array:
	var masks: PackedInt32Array = []
	for mask: int in ALL_NEIGHBOURS + 1:
		if canonical(mask) == mask:
			masks.append(mask)
	return masks


## The sheet's slots per row.
func columns() -> int:
	return (Vector2i(texture.get_size()) / tile_size).x


## The part of the sheet slot covers.
func slot_rect(slot: int) -> Rect2i:
	return Rect2i(Vector2i(slot % columns(), floori(float(slot) / columns())) * tile_size, Vector2i.ONE * tile_size)


## Every slot drawn for mask (a canonical mask or BASE_SLOT).
func slots_for(mask: int) -> PackedInt32Array:
	var slots: PackedInt32Array = []
	for slot: int in slot_masks.size():
		if slot_masks[slot] == mask:
			slots.append(slot)
	return slots


## A terrain slot whose quarter (0 to 3, as QUARTER_BITS) looks the way mask's does, or -1.
func quarter_slot(mask: int, quarter: int) -> int:
	var bits: int = QUARTER_BITS[quarter]
	for slot: int in slot_masks.size():
		if slot_masks[slot] >= 0 and (slot_masks[slot] & bits) == (mask & bits):
			return slot
	return -1


## What is wrong with the sheet, if anything (validate_data and the map tests read this).
func problems() -> PackedStringArray:
	var found: PackedStringArray = []
	if texture == null or tile_size <= 0:
		found.append("needs a texture and a tile_size > 0")
		return found
	var grid: Vector2i = Vector2i(texture.get_size()) / tile_size
	if Vector2i(texture.get_size()) != grid * tile_size:
		found.append("texture size %s is not whole tiles of %d" % [texture.get_size(), tile_size])
	if slot_masks.size() != grid.x * grid.y:
		found.append("%d slot_masks for %d slots" % [slot_masks.size(), grid.x * grid.y])
	if slots_for(BASE_SLOT).is_empty():
		found.append("no BASE_SLOT")
	for mask: int in slot_masks:
		if mask < UNUSED_SLOT or (mask >= 0 and canonical(mask) != mask):
			found.append("mask %d is not canonical" % mask)
	for mask: int in all_masks():
		if not slots_for(mask).is_empty():
			continue
		for quarter: int in QUARTER_BITS.size():
			if quarter_slot(mask, quarter) < 0:
				found.append("no tile shows quarter %d of mask %d" % [quarter, mask])
	return found
