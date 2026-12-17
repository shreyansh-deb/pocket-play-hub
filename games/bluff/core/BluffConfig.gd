class_name BluffConfig
extends Resource
## Pure rule configuration Resource for Bluff matches (zero UI or Node dependencies).

enum RulePreset {
	INDIAN_FREE_RANK,
	SEQUENTIAL_A_TO_K,
	CUSTOM,
}

enum BluffCallerMode {
	ANYONE,
	NEXT_PLAYER_ONLY,
}

@export var rule_preset: RulePreset = RulePreset.INDIAN_FREE_RANK
@export_range(1, 4) var deck_count: int = 1
@export var bluff_caller_mode: BluffCallerMode = BluffCallerMode.ANYONE
@export var allow_pass: bool = true
@export var max_cards_per_turn: int = 4
@export var sequential_ranks: bool = false


func sanitized_deck_count() -> int:
	return clampi(deck_count, 1, 4)


func sanitized_max_cards_per_turn() -> int:
	return maxi(1, max_cards_per_turn)


func uses_sequential_ranks() -> bool:
	if rule_preset == RulePreset.SEQUENTIAL_A_TO_K:
		return true
	if rule_preset == RulePreset.CUSTOM:
		return sequential_ranks
	return false


func to_dict() -> Dictionary:
	return {
		"rule_preset": rule_preset,
		"deck_count": sanitized_deck_count(),
		"bluff_caller_mode": bluff_caller_mode,
		"allow_pass": allow_pass,
		"max_cards_per_turn": sanitized_max_cards_per_turn(),
		"sequential_ranks": uses_sequential_ranks(),
	}


static func preset_label(preset: RulePreset) -> String:
	match preset:
		RulePreset.INDIAN_FREE_RANK:
			return "Indian Free-Rank"
		RulePreset.SEQUENTIAL_A_TO_K:
			return "Sequential A-to-K"
		RulePreset.CUSTOM:
			return "Custom"
	return "Unknown"


static func create_indian_free_rank(
	p_deck_count: int = 1,
	p_caller_mode: BluffCallerMode = BluffCallerMode.ANYONE,
	p_max_cards: int = 4
) -> BluffConfig:
	var cfg := BluffConfig.new()
	cfg.rule_preset = RulePreset.INDIAN_FREE_RANK
	cfg.deck_count = clampi(p_deck_count, 1, 4)
	cfg.bluff_caller_mode = p_caller_mode
	cfg.allow_pass = true
	cfg.max_cards_per_turn = maxi(1, p_max_cards)
	cfg.sequential_ranks = false
	return cfg


static func create_sequential_a_to_k(
	p_deck_count: int = 1,
	p_caller_mode: BluffCallerMode = BluffCallerMode.ANYONE,
	p_allow_pass: bool = true,
	p_max_cards: int = 4
) -> BluffConfig:
	var cfg := BluffConfig.new()
	cfg.rule_preset = RulePreset.SEQUENTIAL_A_TO_K
	cfg.deck_count = clampi(p_deck_count, 1, 4)
	cfg.bluff_caller_mode = p_caller_mode
	cfg.allow_pass = p_allow_pass
	cfg.max_cards_per_turn = maxi(1, p_max_cards)
	cfg.sequential_ranks = true
	return cfg


static func create_custom(
	p_deck_count: int = 1,
	p_caller_mode: BluffCallerMode = BluffCallerMode.ANYONE,
	p_allow_pass: bool = true,
	p_max_cards: int = 4,
	p_sequential_ranks: bool = false
) -> BluffConfig:
	var cfg := BluffConfig.new()
	cfg.rule_preset = RulePreset.CUSTOM
	cfg.deck_count = clampi(p_deck_count, 1, 4)
	cfg.bluff_caller_mode = p_caller_mode
	cfg.allow_pass = p_allow_pass
	cfg.max_cards_per_turn = maxi(1, p_max_cards)
	cfg.sequential_ranks = p_sequential_ranks
	return cfg
