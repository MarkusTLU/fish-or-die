extends RefCounted

const RARITY_DEPTH := 65.0
const VALUABLE_DEPTH := 24.0
const DEPTH_ZONES := [
	{"name": "SHALLOWS", "start": 0.0, "bite_multiplier": 1.5, "max_wait": 3.0},
	{"name": "MIDWATER", "start": 16.0, "bite_multiplier": 1.0, "max_wait": 4.0},
	{"name": "DEEP", "start": 24.0, "bite_multiplier": 0.65, "max_wait": 6.0},
	{"name": "TRENCH", "start": 41.0, "bite_multiplier": 0.45, "max_wait": 8.0},
]


static func depth_zone(depth: float) -> Dictionary:
	for index in range(DEPTH_ZONES.size() - 1, -1, -1):
		if depth >= DEPTH_ZONES[index]["start"]:
			return DEPTH_ZONES[index]
	return DEPTH_ZONES[0]

const SPECIES := [
	{"name": "SARDINE", "rarity": "COMMON", "tier": 0, "value": 5,
		"texture": preload("res://art/kalad/sardiin.png"), "shallow_weight": 85.0, "deep_weight": 40.0},
	{"name": "ORANGEFISH", "rarity": "UNCOMMON", "tier": 1, "value": 10,
		"texture": preload("res://art/kalad/oranz.png"), "shallow_weight": 13.0, "deep_weight": 35.0},
	{"name": "GOLDFISH", "rarity": "RARE", "tier": 2, "value": 25,
		"texture": preload("res://art/kalad/kuldne.png"), "shallow_weight": 2.0, "deep_weight": 25.0},
]


static func probabilities(depth: float, rarity_bonus: float = 0.0) -> Array[float]:
	# Absolute depth: buying a longer line never reduces odds at existing depths.
	var depth_factor := clampf(depth / RARITY_DEPTH, 0.0, 1.0)
	var weights: Array[float] = []
	var total := 0.0
	for species in SPECIES:
		var weight := lerpf(species["shallow_weight"], species["deep_weight"], depth_factor)
		# Deeper casts trade harder typing for a dependable 10-gold minimum.
		if depth >= VALUABLE_DEPTH and species["tier"] == 0:
			weight = 0.0
		weight *= 1.0 + maxf(0.0, rarity_bonus) * float(species["tier"]) / 2.0
		weights.append(weight)
		total += weight
	for index in range(weights.size()):
		weights[index] /= total
	return weights


static func roll_species(depth: float, rarity_bonus: float, roll: float) -> Dictionary:
	var odds := probabilities(depth, rarity_bonus)
	var cumulative := 0.0
	for index in range(SPECIES.size()):
		cumulative += odds[index]
		if roll < cumulative:
			return SPECIES[index]
	return SPECIES.back()


static func for_texture(texture: Texture2D) -> Dictionary:
	for species in SPECIES:
		if species["texture"] == texture:
			return species
	return SPECIES[0]
