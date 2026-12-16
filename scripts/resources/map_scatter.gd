class_name MapScatter
extends Resource
## One kind of picture in a MapCluster (docs/design.md, "Gate maps"): the bandit camp's tents or
## campfires. Pictures repeat with the map's patch and are walked over (scenery, not obstacles).

## The variants, one picked at random for each placed picture.
@export var textures: Array[Texture2D] = []
## How many to place in each cluster, picked at random between these (fewer if there is no room).
@export var count_min: int = 1
@export var count_max: int = 1
## World pixels per picture pixel (whole, so the pixel art stays crisp).
@export var scale: int = 2
## The grounds a picture may cover, every tile under it: 0 the bare base, 1 the first layer's
## terrain, 2 the second's, and so on.
@export var grounds: PackedInt32Array = [0]
## The least distance in world pixels between this picture's center and any placed one's.
@export var spacing: float = 150.0
