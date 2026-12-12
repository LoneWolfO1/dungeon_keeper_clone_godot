extends Node

signal gold_changed(owner_id: int, amount: int)

var gold_owner: Dictionary = {}

func add_gold(owner_id, amount: int):
	gold_owner[owner_id] = gold_owner.get(owner_id, 0) + amount
	gold_changed.emit(owner_id,gold_owner[owner_id])

func get_gold(owner_id: int) -> int:
	return gold_owner.get(owner_id, 0)
