extends Label

@export var owner_id: int = 0

func _ready() -> void:
	text = "Gold : " + str(GameState.get_gold(owner_id))
	GameState.gold_changed.connect(_on_gold_changed)

func _on_gold_changed(changed_owner,amount):
	if changed_owner == owner_id:
		text = "Gold : " + str(amount)
