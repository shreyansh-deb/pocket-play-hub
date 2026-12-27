class_name UnoRuleset
extends Resource
## Pluggable UNO ruleset definition supporting UNO Classic (108 cards) and UNO Show 'Em No Mercy (168 cards)
## with clean extension hooks for Flip and Liar's UNO in later phases.

enum Preset {
	CLASSIC = 0,
	NO_MERCY = 1,
	FLIP = 2,
	LIARS = 3,
}

@export var preset: int = Preset.CLASSIC
@export var mode_id: String = "uno_classic"
@export var mode_title: String = "UNO Classic"
@export var deck_size: int = 108
@export var starting_hand_size: int = 7
@export var allow_stack_draw_two: bool = false
@export var allow_stack_draw_four: bool = false
@export var allow_stack_wild_draw: bool = false
@export var force_play_drawn_option: bool = true
@export var wild4_challenge_enabled: bool = true
@export var uno_penalty_cards: int = 2
@export var reverse_as_skip_2p: bool = true
@export var starting_card_must_be_number: bool = false
@export var mercy_hand_limit: int = 0 # 0 = disabled, 25 = official No Mercy knockout
@export var seven_swap_enabled: bool = false
@export var zero_pass_enabled: bool = false
@export var ko_bonus_points: int = 0
@export var target_score: int = 500


static func classic() -> UnoRuleset:
	var cfg := UnoRuleset.new()
	cfg.preset = Preset.CLASSIC
	cfg.mode_id = "uno_classic"
	cfg.mode_title = "UNO Classic"
	cfg.deck_size = 108
	cfg.starting_hand_size = 7
	cfg.allow_stack_draw_two = false
	cfg.allow_stack_draw_four = false
	cfg.allow_stack_wild_draw = false
	cfg.force_play_drawn_option = true
	cfg.wild4_challenge_enabled = true
	cfg.uno_penalty_cards = 2
	cfg.reverse_as_skip_2p = true
	cfg.starting_card_must_be_number = false
	cfg.mercy_hand_limit = 0
	cfg.seven_swap_enabled = false
	cfg.zero_pass_enabled = false
	cfg.ko_bonus_points = 0
	cfg.target_score = 500
	return cfg


static func no_mercy() -> UnoRuleset:
	var cfg := UnoRuleset.new()
	cfg.preset = Preset.NO_MERCY
	cfg.mode_id = "uno_no_mercy"
	cfg.mode_title = "UNO No Mercy"
	cfg.deck_size = 168
	cfg.starting_hand_size = 7
	cfg.allow_stack_draw_two = true
	cfg.allow_stack_draw_four = true
	cfg.allow_stack_wild_draw = true
	cfg.force_play_drawn_option = true
	cfg.wild4_challenge_enabled = false
	cfg.uno_penalty_cards = 2
	cfg.reverse_as_skip_2p = true
	cfg.starting_card_must_be_number = true
	cfg.mercy_hand_limit = 25
	cfg.seven_swap_enabled = true
	cfg.zero_pass_enabled = true
	cfg.ko_bonus_points = 250
	cfg.target_score = 1000
	return cfg


static func flip() -> UnoRuleset:
	var cfg := UnoRuleset.new()
	cfg.preset = Preset.FLIP
	cfg.mode_id = "uno_flip"
	cfg.mode_title = "UNO Flip"
	cfg.deck_size = 112
	cfg.starting_hand_size = 7
	cfg.allow_stack_draw_two = false
	cfg.allow_stack_draw_four = false
	cfg.allow_stack_wild_draw = false
	cfg.force_play_drawn_option = true
	cfg.wild4_challenge_enabled = true
	cfg.uno_penalty_cards = 2
	cfg.reverse_as_skip_2p = true
	cfg.starting_card_must_be_number = false
	cfg.mercy_hand_limit = 0
	cfg.seven_swap_enabled = false
	cfg.zero_pass_enabled = false
	cfg.ko_bonus_points = 0
	cfg.target_score = 500
	return cfg


static func liars() -> UnoRuleset:
	var cfg := UnoRuleset.new()
	cfg.preset = Preset.LIARS
	cfg.mode_id = "uno_liars"
	cfg.mode_title = "Liar's UNO"
	cfg.deck_size = 112
	cfg.starting_hand_size = 7
	cfg.allow_stack_draw_two = false
	cfg.allow_stack_draw_four = false
	cfg.allow_stack_wild_draw = false
	cfg.force_play_drawn_option = true
	cfg.wild4_challenge_enabled = true
	cfg.uno_penalty_cards = 2
	cfg.reverse_as_skip_2p = true
	cfg.starting_card_must_be_number = false
	cfg.mercy_hand_limit = 0
	cfg.seven_swap_enabled = false
	cfg.zero_pass_enabled = false
	cfg.ko_bonus_points = 0
	cfg.target_score = 500
	return cfg


static func from_mode_id(p_mode_id: String) -> UnoRuleset:
	match p_mode_id:
		"uno_no_mercy":
			return no_mercy()
		"uno_flip":
			return flip()
		"uno_liars", "liars_uno":
			return liars()
		"uno_classic", _:
			return classic()


static func get_catalog_modes() -> Array[Dictionary]:
	return [
		{
			"id": "uno_classic",
			"title": "UNO Classic",
			"subtitle": "108 cards · Official",
			"accent": Color("#ED1C24"),
			"playable": true,
			"preset": Preset.CLASSIC,
		},
		{
			"id": "uno_no_mercy",
			"title": "UNO No Mercy",
			"subtitle": "168 cards · Stacking & Mercy",
			"accent": Color("#B80F2E"),
			"playable": true,
			"preset": Preset.NO_MERCY,
		},
		{
			"id": "uno_flip",
			"title": "UNO Flip",
			"subtitle": "112 cards · Light & Dark",
			"accent": Color("#00897B"),
			"playable": true,
			"preset": Preset.FLIP,
		},
		{
			"id": "uno_liars",
			"title": "Liar's UNO",
			"subtitle": "112 cards · Bluff & challenge",
			"accent": Color("#F5A623"),
			"playable": true,
			"preset": Preset.LIARS,
		},
	]
