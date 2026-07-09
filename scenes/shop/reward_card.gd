extends PanelContainer

signal redeem_requested(reward_id: String)

@onready var name_label: Label = $VBox/NameLabel
@onready var cost_label: Label = $VBox/CostLabel
@onready var redeem_button: Button = $VBox/RedeemButton

var _reward_id: String = ""

func set_reward(reward: RewardDef) -> void:
	_reward_id = reward.id
	name_label.text = reward.display_name
	cost_label.text = "%d badges" % reward.badge_cost

func _on_redeem_button_pressed() -> void:
	redeem_requested.emit(_reward_id)
