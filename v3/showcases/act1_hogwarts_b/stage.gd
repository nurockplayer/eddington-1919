extends Node3D

const Showcase := preload("act1_hogwarts_b_showcase.gd")


func _ready() -> void:
	add_child(Showcase.make_stage())
