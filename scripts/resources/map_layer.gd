class_name MapLayer
extends Resource
## One terrain of an ArenaMap (docs/design.md, "Gate maps"): a BlobTiles sheet and how much of
## the ground it covers. The first layer lies over the bare base (the bandit camp's grass over
## dirt); each later one lies inside the layer before it (moss within the grass), since its
## sheet's base is that layer's terrain.

@export var tiles: BlobTiles
## The share of the cells open to it that start as this terrain, before smoothing.
@export_range(0.0, 1.0) var terrain_fill: float = 0.5
## Rounds of smoothing that grow the random cells into patches (more rounds, rounder patches).
@export var smoothing_passes: int = 4
