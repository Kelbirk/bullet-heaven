class_name HubTiles
extends Resource
## A tileset a HubLayout's tile grid is built from (docs/design.md, "The hub"): which part of
## the sheet floors and walls repeat, and the outline and shadow drawn where walls meet the rest.
## HubMap bakes the grid with it; the colors come from the sheet's own hand-drawn edges.

## The sheet (assets/), in pixels of tile_size.
@export var texture: Texture2D
@export var tile_size: int = 16
## The region a floor tile repeats, and a wall tile, each a whole number of tiles so the grid
## steps through it: tile (column, row) takes the part at (column, row) modulo its size.
@export var floor_block: Rect2i = Rect2i(0, 0, 16, 16)
@export var wall_block: Rect2i = Rect2i(0, 0, 16, 16)
## A wall's 1-pixel edge on every side that does not meet another wall.
@export var outline_color: Color = Color.BLACK
## The shadow a wall casts on the floor below it and to its right, shadow_width pixels deep.
@export var shadow_color: Color = Color(0.0, 0.0, 0.0, 0.3)
@export var shadow_width: int = 3
