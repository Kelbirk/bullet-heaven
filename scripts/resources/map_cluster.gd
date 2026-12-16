class_name MapCluster
extends Resource
## A group of pictures on an ArenaMap (docs/design.md, "Gate maps"): a bandit camp, a campfire
## ringed by tents. Clusters stand far apart, so wide open ground lies between them.

## How many to place in one patch (fewer if there is no room left).
@export var count: int = 8
## The least distance in world pixels between two clusters' centers.
@export var spacing: float = 1000.0
## How far from its center a cluster's pictures may stand, in world pixels.
@export var radius: float = 260.0
## The kinds of picture, in the order they are placed. The first picture of the first piece
## stands at the cluster's center (the camp's fire); a cluster with no room for it is skipped.
@export var pieces: Array[MapScatter] = []
