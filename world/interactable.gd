class_name Interactable
extends Node3D
## Anything the player can USE (F / E / the USE touch button). The player picks the nearest
## enabled one within radius and shows its prompt; interact() emits interacted(by).

signal interacted(by: Node)

var prompt: String = "Interact"
var radius: float = 2.2
var enabled: bool = true


func _ready() -> void:
	add_to_group("interactable")


func interact(by: Node) -> void:
	if enabled:
		interacted.emit(by)
