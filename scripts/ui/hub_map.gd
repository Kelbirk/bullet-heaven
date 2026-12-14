class_name HubMap
extends RefCounted
## Bakes a HubLayout's tile grid and props into one picture (docs/design.md, "The hub"), which
## HubWorld draws under everything at map_origin(). Floors and walls repeat their blocks of the
## tileset; walls get an outline on every side that does not meet another wall and cast a shadow
## on the floor below and to their right; then the still props are stamped on in order. Built at the
## sheet's own pixel size and enlarged by tile_scale without smoothing, so the art stays crisp.


## The layout's floor as a texture whose pixel (0, 0) is at map_origin(), or null without a grid.
static func bake(layout: HubLayout) -> ImageTexture:
	if not layout.has_map():
		return null
	var kit: HubTiles = layout.tiles
	var sheet: Image = layout.tiles.texture.get_image().duplicate() as Image  # may be the texture's own copy
	if sheet.is_compressed():
		sheet.decompress()
	sheet.convert(Image.FORMAT_RGBA8)
	var size: Vector2i = Vector2i(layout.tile_columns(), layout.tile_rows.size()) * kit.tile_size
	var image: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for row: int in layout.tile_rows.size():
		for column: int in layout.tile_columns():
			_place_tile(layout, sheet, image, column, row)
	for row: int in layout.tile_rows.size():
		for column: int in layout.tile_columns():
			_draw_edges(layout, image, column, row)
	for prop: HubProp in layout.props:
		if prop.is_live():
			continue  # HubWorld draws it
		var art: Image = prop.art_image()
		var at: Vector2 = (layout.prop_rect(prop).position - layout.map_origin()) / layout.tile_scale
		image.blend_rect(art, Rect2i(Vector2i.ZERO, art.get_size()), Vector2i(at.round()))
	image.resize(size.x * layout.tile_scale, size.y * layout.tile_scale, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)


## Copies a floor or wall tile from its block of the sheet.
static func _place_tile(layout: HubLayout, sheet: Image, image: Image, column: int, row: int) -> void:
	var block: Rect2i
	match layout.tile(column, row):
		HubLayout.FLOOR_TILE:
			block = layout.tiles.floor_block
		HubLayout.WALL_TILE:
			block = layout.tiles.wall_block
		_:
			return
	var ts: int = layout.tiles.tile_size
	var offset: Vector2i = Vector2i((column * ts) % block.size.x, (row * ts) % block.size.y)
	image.blit_rect(sheet, Rect2i(block.position + offset, Vector2i(ts, ts)), Vector2i(column, row) * ts)


## A wall's outline toward anything but wall; a floor's shadow from a wall above or to its left.
static func _draw_edges(layout: HubLayout, image: Image, column: int, row: int) -> void:
	var kit: HubTiles = layout.tiles
	var ts: int = kit.tile_size
	var corner: Vector2i = Vector2i(column, row) * ts
	var here: String = layout.tile(column, row)
	if here == HubLayout.WALL_TILE:
		for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if layout.tile(column + side.x, row + side.y) != HubLayout.WALL_TILE:
				image.fill_rect(_edge(corner, ts, side, 1), kit.outline_color)
	elif here == HubLayout.FLOOR_TILE:
		var above: bool = _is_wall(layout, column, row - 1)
		var left: bool = _is_wall(layout, column - 1, row)
		if above:
			image.fill_rect(_edge(corner, ts, Vector2i.UP, kit.shadow_width), kit.shadow_color)
		if left:
			image.fill_rect(_edge(corner, ts, Vector2i.LEFT, kit.shadow_width), kit.shadow_color)
		if not above and not left and _is_wall(layout, column - 1, row - 1):
			image.fill_rect(Rect2i(corner, Vector2i.ONE * kit.shadow_width), kit.shadow_color)


static func _is_wall(layout: HubLayout, column: int, row: int) -> bool:
	return layout.tile(column, row) == HubLayout.WALL_TILE


## The strip width pixels deep along one side of the tile whose corner is at corner.
static func _edge(corner: Vector2i, ts: int, side: Vector2i, width: int) -> Rect2i:
	if side == Vector2i.UP:
		return Rect2i(corner, Vector2i(ts, width))
	if side == Vector2i.DOWN:
		return Rect2i(corner + Vector2i(0, ts - width), Vector2i(ts, width))
	if side == Vector2i.LEFT:
		return Rect2i(corner, Vector2i(width, ts))
	return Rect2i(corner + Vector2i(ts - width, 0), Vector2i(width, ts))
