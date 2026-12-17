class_name CardData
extends RefCounted
## Pure value representation of a playing card with a globally unique instance_id across multi-deck games.

const RANK_NAMES: Dictionary = {
	1: "A",
	2: "2",
	3: "3",
	4: "4",
	5: "5",
	6: "6",
	7: "7",
	8: "8",
	9: "9",
	10: "10",
	11: "J",
	12: "Q",
	13: "K",
}

const SUIT_NAMES: Dictionary = {
	0: "Spades",
	1: "Hearts",
	2: "Diamonds",
	3: "Clubs",
}

var instance_id: int = 0
var rank: int = 1
var suit: int = 0


func _init(p_instance_id: int = 0, p_rank: int = 1, p_suit: int = 0) -> void:
	instance_id = p_instance_id
	rank = p_rank
	suit = p_suit


func to_dict() -> Dictionary:
	return {
		"instance_id": instance_id,
		"rank": rank,
		"suit": suit,
	}


static func rank_name(p_rank: int) -> String:
	return str(RANK_NAMES.get(p_rank, "?"))


static func suit_name(p_suit: int) -> String:
	return str(SUIT_NAMES.get(p_suit, "?"))
