class_name AIProfile
extends Resource

@export var life_weight: float = 5.0
@export var board_weight: float = 2.0
@export var hand_weight: float = 1.0
@export var resource_weight: float = 3.0
@export var energy_weight: float = 0.5
@export_range(1, 3) var search_depth: int = 3
@export_range(1, 128) var search_budget: int = 128
