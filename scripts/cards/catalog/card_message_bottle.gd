class_name CardMessageBottle
extends ActionCard

# Garrafa com Mensagem (Costa do Farol): compra 1 carta. Se ela era a única
# carta da mão, a garrafa traz duas.

func _init() -> void:
	id = "message_bottle"
	icon_path = "res://assets/sprites/cards/icons/message_bottle.png"
	name = "Garrafa com Mensagem"
	description = "Compra 1 carta. Se esta for a única carta na sua mão, compra 2."
	rarity = Rarity.COMMON
	target_type = TargetType.NONE

func can_play(_board: Board, _team: int, context: Dictionary = {}) -> bool:
	var deck_mgr = context.get("deck_mgr")
	return deck_mgr != null and not deck_mgr.draw_pile.is_empty()

func execute(_board: Board, _target_pos: Vector2i, _team: int, context: Dictionary = {}) -> void:
	var deck_mgr = context.get("deck_mgr")
	if deck_mgr == null:
		return
	var alone: bool = deck_mgr.hand.filter(func(c): return c != self).is_empty()
	var n: int = 2 if alone else 1
	deck_mgr.draw_cards(n)
	deck_mgr.hand_updated.emit()
	Sfx.play("agua_respingo")
	_pop_banner(context, "MENSAGEM! +%d" % n, Color(0.6, 0.9, 0.8))
