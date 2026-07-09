extends Control

## Onglet Boutique : échange de badges contre des récompenses réelles
## configurées manuellement (doc section 7.2).

const REWARD_CARD := preload("res://scenes/shop/RewardCard.tscn")

@onready var badge_counter: Label = $BadgeCounter
@onready var reward_list: VBoxContainer = $RewardList

func _ready() -> void:
	EventBus.badge_earned.connect(func(_id: String, _count: int) -> void: _refresh())
	EventBus.reward_redeemed.connect(func(_id: String) -> void: _refresh())
	_refresh()

func _refresh() -> void:
	badge_counter.text = "%d badges" % int(SaveManager.data["badge_currency"])

	for child in reward_list.get_children():
		child.queue_free()
	for reward in ContentDB.get_rewards():
		var card: PanelContainer = REWARD_CARD.instantiate()
		reward_list.add_child(card)
		card.set_reward(reward)
		card.redeem_requested.connect(_on_redeem_requested)

func _on_redeem_requested(reward_id: String) -> void:
	HabitService.redeem_reward(reward_id)
