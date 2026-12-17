extends RefCounted
## All game content lives here: resources, biomes, rocks, upgrades, story.
## Effects are lists of [stat, op, value]: op "+" adds per level, "%" adds percent
## per level, "x" multiplies by value per level (compounding), "=" sets a flag.

const RES := [
	{"id": "ore", "name": "Ore", "col": "ffd45a", "w": 1.0},
	{"id": "iron", "name": "Iron", "col": "e0a27c", "w": 40.0},
	{"id": "crystal", "name": "Crystal", "col": "c9a8ff", "w": 400.0},
	{"id": "ember", "name": "Ember", "col": "ff7a3d", "w": 4000.0},
	{"id": "frost", "name": "Frost", "col": "8fe3ff", "w": 40000.0},
	{"id": "spore", "name": "Spore", "col": "b8e05a", "w": 400000.0},
	{"id": "relic", "name": "Relic", "col": "f2d9a0", "w": 4000000.0},
	{"id": "heart", "name": "Heartshard", "col": "ff4d6d", "w": 2000000.0},
	{"id": "echo", "name": "Echo", "col": "6ff7e8", "w": 0.0},
]

# bg: [top, deep, band, speck]; rocks: [type, weight]
const BIOMES := [
	{"name": "The Crust", "res": "ore", "sub": "Loose stone and copper seams.", "bg": ["3b2418", "1f120c", "4a2f22", "6b4632"], "accent": "ffd45a",
		"rocks": [["stone", 70], ["copper", 30]], "hp": 1.0, "goal": 45.0, "boss": "warden"},
	{"name": "Rustveins", "res": "iron", "sub": "Iron, magnetite and old machinery.", "bg": ["3a2622", "1d1311", "54362c", "8a5a46"], "accent": "e0a27c",
		"rocks": [["stone", 15], ["copper", 25], ["iron", 45], ["magnetite", 15]], "hp": 7.0, "goal": 70.0, "boss": "colossus"},
	{"name": "Crystal Grotto", "res": "crystal", "sub": "Humming crystals that glow in the dark.", "bg": ["2a2140", "120d22", "3d2f5c", "7a62b8"], "accent": "c9a8ff",
		"rocks": [["iron", 20], ["quartz", 25], ["crystal", 45], ["geode", 10]], "hp": 55.0, "goal": 90.0, "boss": "matriarch"},
	{"name": "Magma Vents", "res": "ember", "sub": "Volatile magma that bursts when broken.", "bg": ["3d1410", "1a0605", "5c1f12", "c2411f"], "accent": "ff7a3d",
		"rocks": [["basalt", 35], ["ember", 40], ["magma", 25]], "hp": 450.0, "goal": 110.0, "boss": "maw"},
	{"name": "Frozen Aquifer", "res": "frost", "sub": "Armoured ice. Critical hits crack it.", "bg": ["13283a", "07121c", "1f3d57", "5aa7cf"], "accent": "8fe3ff",
		"rocks": [["ice", 35], ["frost", 45], ["glacite", 20]], "hp": 4000.0, "goal": 130.0, "boss": "glacier"},
	{"name": "Fungal Hollows", "res": "spore", "sub": "Puffballs that burst into sporelings.", "bg": ["1d2a17", "0b1208", "2d4022", "6f9a45"], "accent": "b8e05a",
		"rocks": [["mycel", 40], ["spore", 40], ["puffball", 20]], "hp": 35000.0, "goal": 150.0, "boss": "queen"},
	{"name": "Sunken Ruins", "res": "relic", "sub": "A buried city. Its statues mend themselves.", "bg": ["2a2a22", "12120b", "3d3b2c", "8f8a63"], "accent": "f2d9a0",
		"rocks": [["masonry", 45], ["relic", 35], ["statue", 20]], "hp": 320000.0, "goal": 170.0, "boss": "sentinel"},
	{"name": "The Heart", "res": "heart", "sub": "The planet's core. It beats.", "bg": ["3a0f1c", "17040a", "5a1830", "c23b5c"], "accent": "ff4d6d",
		"rocks": [["heartstone", 55], ["vein", 45]], "hp": 3000000.0, "goal": 190.0, "boss": "heart"},
	{"name": "The Abyss", "res": "echo", "sub": "Endless. It only gets deeper.", "bg": ["15152a", "05050c", "22223f", "5d5da8"], "accent": "6ff7e8",
		"rocks": [["basalt", 10], ["glacite", 15], ["puffball", 15], ["statue", 15], ["heartstone", 25], ["vein", 20]], "hp": 30000000.0, "goal": 150.0, "boss": "abyss"},
]

# shape: rock, hex, shard, orb, block, mush, cell, capsule
const ROCKS := {
	"stone": {"hp": 3.0, "drop": {"ore": 1.0}, "c": "8f7766", "h": "c2a690", "r": [13, 19], "shape": "rock"},
	"copper": {"hp": 8.0, "drop": {"ore": 4.0}, "c": "9a5a35", "h": "e08b4e", "f": "ffb070", "r": [14, 20], "shape": "rock"},
	"iron": {"hp": 4.0, "drop": {"iron": 1.0, "ore": 6.0}, "c": "6b5850", "h": "a88c7e", "f": "ecc3a6", "r": [15, 21], "shape": "rock"},
	"magnetite": {"hp": 9.0, "drop": {"iron": 4.0, "ore": 20.0}, "c": "3d3a42", "h": "77738a", "f": "e0a27c", "r": [18, 23], "shape": "hex"},
	"quartz": {"hp": 3.0, "drop": {"ore": 120.0, "iron": 2.0}, "c": "a99fb8", "h": "e8e2f2", "r": [14, 19], "shape": "shard"},
	"crystal": {"hp": 5.0, "drop": {"crystal": 1.0}, "c": "6a48b8", "h": "e2d1ff", "r": [14, 18], "shape": "shard"},
	"geode": {"hp": 16.0, "drop": {"crystal": 7.0}, "c": "4f4360", "h": "8b7aa6", "f": "d8b8ff", "r": [24, 28], "shape": "orb"},
	"basalt": {"hp": 4.0, "drop": {"ore": 900.0, "iron": 12.0}, "c": "2f2a2c", "h": "5a5052", "r": [15, 21], "shape": "hex"},
	"ember": {"hp": 5.0, "drop": {"ember": 1.0}, "c": "8a2a14", "h": "ff8a4a", "f": "ffd27a", "r": [14, 19], "shape": "rock"},
	"magma": {"hp": 3.0, "drop": {"ember": 0.6, "crystal": 3.0}, "c": "c2411f", "h": "ffb35a", "r": [15, 19], "shape": "orb", "explode": 1},
	"ice": {"hp": 5.0, "drop": {"crystal": 12.0, "ember": 1.0}, "c": "6fa9c9", "h": "e6f8ff", "r": [15, 20], "shape": "hex", "armor": 0.6},
	"frost": {"hp": 5.0, "drop": {"frost": 1.0}, "c": "3f7fa8", "h": "c8f1ff", "f": "ffffff", "r": [14, 18], "shape": "shard"},
	"glacite": {"hp": 14.0, "drop": {"frost": 4.0, "crystal": 30.0}, "c": "2c5f80", "h": "9fdcff", "r": [21, 25], "shape": "hex", "armor": 0.75},
	"mycel": {"hp": 4.0, "drop": {"ember": 8.0, "iron": 300.0}, "c": "5e4a3a", "h": "a68b6a", "f": "d8e8a0", "r": [15, 20], "shape": "mush"},
	"spore": {"hp": 5.0, "drop": {"spore": 1.0}, "c": "4f7a2a", "h": "c6ec7a", "r": [14, 18], "shape": "orb"},
	"puffball": {"hp": 7.0, "drop": {"spore": 0.5}, "c": "7a8a3a", "h": "e2f0a0", "r": [20, 24], "shape": "mush", "split": 3},
	"sporeling": {"hp": 1.5, "drop": {"spore": 0.4}, "c": "9ac24a", "h": "e8ffb0", "r": [8, 10], "shape": "orb"},
	"masonry": {"hp": 4.0, "drop": {"frost": 6.0, "ember": 40.0}, "c": "6f6a55", "h": "b0a983", "r": [16, 21], "shape": "block"},
	"relic": {"hp": 5.0, "drop": {"relic": 1.0}, "c": "8a6f3a", "h": "f2d9a0", "f": "fff2c8", "r": [15, 19], "shape": "block"},
	"statue": {"hp": 12.0, "drop": {"relic": 3.0, "spore": 6.0}, "c": "57574a", "h": "a3a38a", "r": [22, 26], "shape": "block", "regen": 0.12},
	"heartstone": {"hp": 5.0, "drop": {"heart": 0.15, "relic": 4.0}, "c": "7a1530", "h": "ff6b8a", "f": "ffc2d0", "r": [15, 20], "shape": "orb"},
	"vein": {"hp": 3.0, "drop": {"spore": 30.0, "frost": 60.0}, "c": "5a1a2a", "h": "c2405e", "r": [14, 19], "shape": "rock"},
	"cell": {"hp": 2.0, "drop": {}, "c": "6fbf3f", "h": "c4f598", "r": [12, 13], "shape": "cell", "cell": 1},
	"capsule": {"hp": 1.0, "drop": {}, "c": "46e0cf", "h": "d2fffa", "r": [13, 13], "shape": "capsule", "power": 1},
}

const BOSSES := {
	"warden": {"name": "Bedrock Warden", "hp": 160.0, "r": 70, "c": "6b5544", "h": "b89a80", "line": "Something huge is waking up in the stone.", "reward": 1.0},
	"colossus": {"name": "Rust Colossus", "hp": 260.0, "r": 76, "c": "5a3c30", "h": "c98f6a", "line": "Iron plates are grinding together. Break the plates first.", "reward": 2.0},
	"matriarch": {"name": "Prism Matriarch", "hp": 380.0, "r": 66, "c": "5b3ea0", "h": "e2d1ff", "line": "The crystals sing. She flickers when struck.", "reward": 3.0},
	"maw": {"name": "Cinder Maw", "hp": 520.0, "r": 74, "c": "8a2210", "h": "ffb35a", "line": "Heat is rising. Stay out of the blast rings.", "reward": 4.0},
	"glacier": {"name": "Glacier Heart", "hp": 700.0, "r": 72, "c": "2c5f80", "h": "e6f8ff", "line": "The cold is alive. It heals unless it burns.", "reward": 5.0},
	"queen": {"name": "Mycel Queen", "hp": 900.0, "r": 70, "c": "4f6a2a", "h": "e2f0a0", "line": "Her spores shield her. Clear them out.", "reward": 6.0},
	"sentinel": {"name": "The Sentinel", "hp": 1200.0, "r": 78, "c": "57574a", "h": "f2d9a0", "line": "A shield turns with it. Strike the open side.", "reward": 8.0},
	"heart": {"name": "The Heart", "hp": 1800.0, "r": 92, "c": "a0183a", "h": "ff8aa6", "line": "The core itself. It is not a stone.", "reward": 12.0},
	"abyss": {"name": "Abyssal Horror", "hp": 900.0, "r": 84, "c": "26264a", "h": "8f8fff", "line": "Something older than the Kindlers.", "reward": 10.0},
}

const POWERS := {
	"overclock": {"name": "Overclock", "desc": "Double hit speed", "dur": 6.0, "c": "46e0cf"},
	"megabit": {"name": "Mega Bit", "desc": "Huge drill", "dur": 6.0, "c": "ffd45a"},
	"goldrush": {"name": "Gold Rush", "desc": "Triple drops", "dur": 8.0, "c": "ffb84a"},
	"warp": {"name": "Time Warp", "desc": "Battery frozen", "dur": 5.0, "c": "c4f598"},
	"shock": {"name": "Shockwave", "desc": "Hits every rock", "dur": 0.0, "c": "ff7a3d"},
	"swarm": {"name": "Swarm", "desc": "Extra drones", "dur": 10.0, "c": "c9a8ff"},
	"nova": {"name": "Nova", "desc": "Every hit crits", "dur": 6.0, "c": "ff4d6d"},
}

# Upgrade tree. x,y are grid cells; b = biome that must be unlocked to show it.
const TREE := [
	{"id": "core", "n": "Drill Core", "d": "+1 damage per level.", "x": 0, "y": 0, "p": "", "m": 25, "c": {"ore": 5.0}, "g": 1.42, "fx": [["dmg", "+", 1.0]], "i": "drill"},
	# Damage branch (up)
	{"id": "rad", "n": "Wider Bit", "d": "+5 drill radius per level.", "x": 0, "y": -1, "p": "core", "m": 10, "c": {"ore": 15.0}, "g": 1.6, "fx": [["rad", "+", 5.0]], "i": "ring"},
	{"id": "tung", "n": "Tungsten Teeth", "d": "+20% damage per level.", "x": 0, "y": -2, "p": "rad", "m": 15, "c": {"ore": 60.0}, "g": 1.5, "fx": [["dmg", "%", 20.0]], "i": "teeth"},
	{"id": "spin", "n": "Faster Spin", "d": "+8% hit speed per level.", "x": -1, "y": -3, "p": "tung", "m": 10, "c": {"ore": 150.0}, "g": 1.62, "fx": [["speed", "%", 8.0]], "i": "spin"},
	{"id": "crit", "n": "Hardened Teeth", "d": "+4% critical hit chance per level.", "x": 1, "y": -3, "p": "tung", "m": 10, "c": {"ore": 300.0}, "g": 1.65, "fx": [["crit", "+", 4.0]], "i": "star"},
	{"id": "seismic", "n": "Seismic Charge", "d": "Unlocks the Seismic Charge ability: a huge blast around the drill.", "x": 0, "y": -3, "p": "tung", "m": 1, "c": {"iron": 15.0}, "g": 1.0, "fx": [["ab_seismic", "=", 1.0]], "i": "bomb", "b": 1},
	{"id": "arc", "n": "Arc Discharge", "d": "Broken rocks zap a nearby rock for +30% of your damage per level.", "x": -2, "y": -4, "p": "spin", "m": 8, "c": {"iron": 8.0}, "g": 1.7, "fx": [["chain", "+", 30.0]], "i": "bolt", "b": 1},
	{"id": "fracture", "n": "Fracture Point", "d": "+0.5x critical damage per level.", "x": 2, "y": -4, "p": "crit", "m": 8, "c": {"iron": 20.0}, "g": 1.75, "fx": [["critm", "+", 0.5]], "i": "crack", "b": 1},
	{"id": "charge", "n": "Shaped Charges", "d": "+50% Seismic Charge damage per level.", "x": 0, "y": -4, "p": "seismic", "m": 10, "c": {"iron": 30.0}, "g": 1.65, "fx": [["seismic", "%", 50.0]], "i": "bomb", "b": 1},
	{"id": "fork", "n": "Forked Arc", "d": "Arcs jump to one more rock per level.", "x": -3, "y": -5, "p": "arc", "m": 4, "c": {"crystal": 12.0}, "g": 2.3, "fx": [["chain_n", "+", 1.0]], "i": "fork", "b": 2},
	{"id": "overdrive", "n": "Overdrive", "d": "Unlocks the Overdrive ability: a burst of hit speed.", "x": 2, "y": -5, "p": "fracture", "m": 1, "c": {"crystal": 25.0}, "g": 1.0, "fx": [["ab_overdrive", "=", 1.0]], "i": "spin", "b": 2},
	{"id": "lattice", "n": "Diamond Lattice", "d": "x1.3 damage per level.", "x": 0, "y": -5, "p": "charge", "m": 10, "c": {"crystal": 20.0}, "g": 1.9, "fx": [["dmg", "x", 1.3]], "i": "gem", "b": 2},
	{"id": "tuning", "n": "Overdrive Tuning", "d": "Overdrive lasts 1 second longer per level.", "x": 3, "y": -6, "p": "overdrive", "m": 5, "c": {"crystal": 40.0}, "g": 1.8, "fx": [["od_t", "+", 1.0]], "i": "clock", "b": 2},
	{"id": "storm", "n": "Storm Conductors", "d": "+40% arc damage per level.", "x": -3, "y": -6, "p": "fork", "m": 10, "c": {"frost": 12.0}, "g": 1.8, "fx": [["chain", "+", 40.0]], "i": "bolt", "b": 4},
	{"id": "emberedge", "n": "Ember Edge", "d": "Hits set rocks burning for +20% of your damage each second, per level.", "x": 0, "y": -6, "p": "lattice", "m": 10, "c": {"ember": 12.0}, "g": 1.75, "fx": [["burn", "+", 20.0]], "i": "flame", "b": 3},
	{"id": "lance", "n": "Thermal Lance", "d": "Burning lasts 1 second longer per level.", "x": -1, "y": -7, "p": "emberedge", "m": 5, "c": {"ember": 35.0}, "g": 1.9, "fx": [["burn_t", "+", 1.0]], "i": "flame", "b": 3},
	{"id": "shatter", "n": "Shatterpoint", "d": "Ignore 12% of rock armour per level.", "x": 1, "y": -7, "p": "emberedge", "m": 5, "c": {"frost": 15.0}, "g": 1.9, "fx": [["pierce", "+", 12.0]], "i": "crack", "b": 4},
	{"id": "ion", "n": "Ion Storm", "d": "Unlocks the Ion Storm ability: lightning strikes rocks all over the cave.", "x": 0, "y": -8, "p": "lance", "m": 1, "c": {"spore": 20.0}, "g": 1.0, "fx": [["ab_ion", "=", 1.0]], "i": "bolt", "b": 5},
	{"id": "ionplus", "n": "Ion Saturation", "d": "Ion Storm strikes 4 more rocks per level.", "x": 0, "y": -9, "p": "ion", "m": 5, "c": {"spore": 30.0}, "g": 1.8, "fx": [["ion_n", "+", 4.0]], "i": "fork", "b": 5},
	{"id": "kindler", "n": "Kindler Bit", "d": "x2 damage per level. Ancient tooling.", "x": 0, "y": -10, "p": "ionplus", "m": 5, "c": {"relic": 10.0}, "g": 2.2, "fx": [["dmg", "x", 2.0]], "i": "drill", "b": 6},
	{"id": "heartbit", "n": "Heartfire Bit", "d": "x3 damage per level.", "x": 0, "y": -11, "p": "kindler", "m": 3, "c": {"heart": 25.0}, "g": 2.5, "fx": [["dmg", "x", 3.0]], "i": "heart", "b": 7},
	# Economy branch (left)
	{"id": "val", "n": "Purer Ore", "d": "+25% of every resource per level.", "x": -1, "y": 0, "p": "core", "m": 10, "c": {"ore": 20.0}, "g": 1.6, "fx": [["res", "%", 25.0]], "i": "coin"},
	{"id": "prospect", "n": "Prospecting", "d": "Rich rocks appear 10% more often per level.", "x": -2, "y": 0, "p": "val", "m": 10, "c": {"ore": 80.0}, "g": 1.65, "fx": [["luck", "+", 10.0]], "i": "eye"},
	{"id": "momentum", "n": "Momentum", "d": "Each combo step adds 0.5% to drops, up to +50%. More levels raise the cap.", "x": -2, "y": 1, "p": "prospect", "m": 10, "c": {"ore": 250.0}, "g": 1.7, "fx": [["combo", "+", 50.0]], "i": "arrow"},
	{"id": "bounty", "n": "Bounty Hunter", "d": "+50% boss rewards per level.", "x": -2, "y": -1, "p": "prospect", "m": 5, "c": {"iron": 25.0}, "g": 2.0, "fx": [["bounty", "%", 50.0]], "i": "skull", "b": 1},
	{"id": "refinery", "n": "Refinery", "d": "Unlocks the Refinery in the Forge. Turn old resources into new ones.", "x": -3, "y": 0, "p": "prospect", "m": 1, "c": {"iron": 5.0}, "g": 1.0, "fx": [["refinery", "=", 1.0]], "i": "flask", "b": 1},
	{"id": "smelt", "n": "Efficient Smelting", "d": "Refining costs 8% less per level.", "x": -4, "y": 0, "p": "refinery", "m": 10, "c": {"crystal": 10.0}, "g": 1.7, "fx": [["refine", "x", 0.92]], "i": "flask", "b": 2},
	{"id": "autominer", "n": "Auto-Miner", "d": "Earns resources while you're away, based on your best dig. More levels earn more.", "x": -3, "y": 1, "p": "refinery", "m": 10, "c": {"iron": 20.0}, "g": 1.85, "fx": [["offline", "+", 1.0]], "i": "drone", "b": 1},
	{"id": "survey", "n": "Deep Survey", "d": "+15% of every resource per level.", "x": -4, "y": 1, "p": "autominer", "m": 10, "c": {"crystal": 18.0}, "g": 1.8, "fx": [["res", "%", 15.0]], "i": "eye", "b": 2},
	{"id": "rack1", "n": "Module Rack", "d": "+1 module slot.", "x": -5, "y": 0, "p": "smelt", "m": 1, "c": {"crystal": 40.0}, "g": 1.0, "fx": [["slots", "+", 1.0]], "i": "rack", "b": 2},
	{"id": "gilded", "n": "Gilded Veins", "d": "x1.5 of every resource per level.", "x": -5, "y": 1, "p": "survey", "m": 5, "c": {"ember": 18.0}, "g": 2.0, "fx": [["res", "x", 1.5]], "i": "coin", "b": 3},
	{"id": "rack2", "n": "Expanded Rack", "d": "+1 module slot.", "x": -6, "y": 0, "p": "rack1", "m": 1, "c": {"frost": 40.0}, "g": 1.0, "fx": [["slots", "+", 1.0]], "i": "rack", "b": 4},
	{"id": "sporesurvey", "n": "Spore Survey", "d": "Rich rocks appear 10% more often per level.", "x": -6, "y": 1, "p": "gilded", "m": 5, "c": {"spore": 18.0}, "g": 2.0, "fx": [["luck", "+", 10.0]], "i": "eye", "b": 5},
	{"id": "rack3", "n": "Kindler Rack", "d": "+1 module slot.", "x": -7, "y": 0, "p": "rack2", "m": 1, "c": {"relic": 30.0}, "g": 1.0, "fx": [["slots", "+", 1.0]], "i": "rack", "b": 6},
	{"id": "ledger", "n": "Ancient Ledger", "d": "+30% of every resource per level.", "x": -7, "y": 1, "p": "sporesurvey", "m": 10, "c": {"relic": 10.0}, "g": 1.8, "fx": [["res", "%", 30.0]], "i": "book", "b": 6},
	# Battery branch (right)
	{"id": "bat", "n": "Bigger Battery", "d": "+3 seconds of battery per level.", "x": 1, "y": 0, "p": "core", "m": 10, "c": {"ore": 15.0}, "g": 1.6, "fx": [["bat", "+", 3.0]], "i": "battery"},
	{"id": "cells", "n": "Spare Cells", "d": "Battery cells appear in the rock. Break them for extra time. +1.5% chance per level.", "x": 2, "y": 0, "p": "bat", "m": 5, "c": {"ore": 120.0}, "g": 1.8, "fx": [["cell", "+", 1.5]], "i": "cell"},
	{"id": "overcharge", "n": "Overcharge", "d": "Cells give +0.5 seconds per level.", "x": 3, "y": 0, "p": "cells", "m": 6, "c": {"ore": 500.0}, "g": 1.8, "fx": [["cellsec", "+", 0.5]], "i": "cell"},
	{"id": "heatsink", "n": "Heat Sinks", "d": "The battery drains faster the longer a dig runs. This slows that by 8% per level.", "x": 2, "y": 1, "p": "cells", "m": 10, "c": {"ore": 300.0}, "g": 1.7, "fx": [["drain", "x", 0.92]], "i": "snow"},
	{"id": "cellrack", "n": "Cell Rack", "d": "+2 cells can be used per dig, per level.", "x": 4, "y": 0, "p": "overcharge", "m": 8, "c": {"iron": 12.0}, "g": 1.7, "fx": [["cellmax", "+", 2.0]], "i": "rack", "b": 1},
	{"id": "lithium", "n": "Lithium Stack", "d": "+5 seconds of battery per level.", "x": 3, "y": 1, "p": "heatsink", "m": 10, "c": {"iron": 18.0}, "g": 1.65, "fx": [["bat", "+", 5.0]], "i": "battery", "b": 1},
	{"id": "coolant", "n": "Coolant Loop", "d": "Battery drain grows 10% slower per level.", "x": 4, "y": 1, "p": "lithium", "m": 5, "c": {"ember": 20.0}, "g": 1.9, "fx": [["drain", "x", 0.9]], "i": "snow", "b": 3},
	{"id": "warpcap", "n": "Warp Capsules", "d": "Time Warp capsules can appear: they freeze the battery for a few seconds.", "x": 5, "y": 0, "p": "cellrack", "m": 1, "c": {"crystal": 25.0}, "g": 1.0, "fx": [["pw_warp", "=", 1.0]], "i": "clock", "b": 2},
	{"id": "cryocell", "n": "Cryo Cells", "d": "+10 seconds of battery per level.", "x": 5, "y": 1, "p": "coolant", "m": 5, "c": {"frost": 14.0}, "g": 2.0, "fx": [["bat", "+", 10.0]], "i": "battery", "b": 4},
	{"id": "stasis", "n": "Stasis Start", "d": "The battery doesn't drain for the first 3 seconds of a dig, per level.", "x": 6, "y": 0, "p": "warpcap", "m": 5, "c": {"spore": 16.0}, "g": 2.0, "fx": [["stasis", "+", 3.0]], "i": "clock", "b": 5},
	{"id": "ancientbat", "n": "Ancient Battery", "d": "+20% battery per level.", "x": 6, "y": 1, "p": "cryocell", "m": 5, "c": {"relic": 12.0}, "g": 2.0, "fx": [["bat", "%", 20.0]], "i": "battery", "b": 6},
	# Spawn, power-up and drone branch (down)
	{"id": "spawn", "n": "Tremor Pulse", "d": "Rocks appear 20% faster per level.", "x": 0, "y": 1, "p": "core", "m": 10, "c": {"ore": 25.0}, "g": 1.62, "fx": [["spawn", "%", 20.0]], "i": "wave"},
	{"id": "dense", "n": "Dense Cave", "d": "+4 rocks on screen at once per level.", "x": -1, "y": 2, "p": "spawn", "m": 8, "c": {"ore": 120.0}, "g": 1.72, "fx": [["cap", "+", 4.0]], "i": "grid"},
	{"id": "boulders", "n": "Boulders", "d": "+4% chance for a rock to be a boulder: 5x tougher, 8x drops.", "x": 1, "y": 2, "p": "spawn", "m": 5, "c": {"ore": 400.0}, "g": 1.85, "fx": [["big", "+", 4.0]], "i": "boulder"},
	{"id": "supply", "n": "Supply Drops", "d": "Power-up capsules appear: Overclock, Mega Bit and Gold Rush. +1% chance per level.", "x": 0, "y": 2, "p": "spawn", "m": 5, "c": {"ore": 700.0}, "g": 1.85, "fx": [["power", "+", 1.0]], "i": "capsule"},
	{"id": "drone", "n": "Drill Drone", "d": "+1 drone circling your drill per level.", "x": 0, "y": 3, "p": "supply", "m": 5, "c": {"iron": 25.0}, "g": 2.1, "fx": [["drones", "+", 1.0]], "i": "drone", "b": 1},
	{"id": "fuse", "n": "Long Fuse", "d": "Power-ups last 15% longer per level.", "x": 1, "y": 3, "p": "supply", "m": 8, "c": {"iron": 20.0}, "g": 1.7, "fx": [["pdur", "%", 15.0]], "i": "clock", "b": 1},
	{"id": "shockcap", "n": "Shockwave Capsules", "d": "Shockwave capsules can appear: they hit every rock at once.", "x": -1, "y": 3, "p": "supply", "m": 1, "c": {"crystal": 18.0}, "g": 1.0, "fx": [["pw_shock", "=", 1.0]], "i": "wave", "b": 2},
	{"id": "plating", "n": "Drone Plating", "d": "+50% drone damage per level.", "x": 0, "y": 4, "p": "drone", "m": 10, "c": {"crystal": 14.0}, "g": 1.75, "fx": [["drone_dmg", "%", 50.0]], "i": "drone", "b": 2},
	{"id": "swarmcap", "n": "Swarm Capsules", "d": "Swarm capsules can appear: four extra drones for a while.", "x": -1, "y": 4, "p": "shockcap", "m": 1, "c": {"ember": 18.0}, "g": 1.0, "fx": [["pw_swarm", "=", 1.0]], "i": "drone", "b": 3},
	{"id": "graviton", "n": "Graviton", "d": "Rocks drift toward your drill. Stronger per level.", "x": 1, "y": 4, "p": "fuse", "m": 5, "c": {"ember": 14.0}, "g": 1.9, "fx": [["pull", "+", 1.0]], "i": "magnet", "b": 3},
	{"id": "dronebay", "n": "Drone Bay", "d": "+1 drone per level.", "x": 0, "y": 5, "p": "plating", "m": 3, "c": {"frost": 25.0}, "g": 2.4, "fx": [["drones", "+", 1.0]], "i": "drone", "b": 4},
	{"id": "strata", "n": "Packed Strata", "d": "+6 rocks on screen at once per level.", "x": -1, "y": 5, "p": "swarmcap", "m": 5, "c": {"frost": 14.0}, "g": 1.9, "fx": [["cap", "+", 6.0]], "i": "grid", "b": 4},
	{"id": "novacap", "n": "Nova Capsules", "d": "Nova capsules can appear: every hit is a critical hit for a while.", "x": 1, "y": 5, "p": "graviton", "m": 1, "c": {"spore": 22.0}, "g": 1.0, "fx": [["pw_nova", "=", 1.0]], "i": "star", "b": 5},
	{"id": "hunter", "n": "Hunter Drones", "d": "Drones can land critical hits and start arcs.", "x": 0, "y": 6, "p": "dronebay", "m": 1, "c": {"relic": 18.0}, "g": 1.0, "fx": [["drone_crit", "=", 1.0]], "i": "star", "b": 6},
	{"id": "heartdrone", "n": "Heart Drones", "d": "x2 drone damage per level.", "x": 0, "y": 7, "p": "hunter", "m": 3, "c": {"heart": 15.0}, "g": 2.6, "fx": [["drone_dmg", "x", 2.0]], "i": "heart", "b": 7},
]

# Infinite upgrades, one per resource: the long-term sink for every resource.
const MASTERY := [
	{"id": "m_ore", "res": "ore", "n": "Ore Mastery", "d": "x1.05 damage per level.", "base": 2000.0, "g": 1.2, "fx": [["dmg", "x", 1.05]], "b": 0},
	{"id": "m_iron", "res": "iron", "n": "Iron Mastery", "d": "x1.04 of every resource per level.", "base": 60.0, "g": 1.21, "fx": [["res", "x", 1.04]], "b": 1},
	{"id": "m_crystal", "res": "crystal", "n": "Crystal Mastery", "d": "+0.15x critical damage per level.", "base": 40.0, "g": 1.22, "fx": [["critm", "+", 0.15]], "b": 2},
	{"id": "m_ember", "res": "ember", "n": "Ember Mastery", "d": "x1.025 hit speed per level.", "base": 25.0, "g": 1.23, "fx": [["speed", "x", 1.025]], "b": 3},
	{"id": "m_frost", "res": "frost", "n": "Frost Mastery", "d": "+1 second of battery per level.", "base": 20.0, "g": 1.24, "fx": [["bat", "+", 1.0]], "b": 4},
	{"id": "m_spore", "res": "spore", "n": "Spore Mastery", "d": "+4% rock spawn rate per level.", "base": 15.0, "g": 1.25, "fx": [["spawn", "%", 4.0]], "b": 5},
	{"id": "m_relic", "res": "relic", "n": "Relic Mastery", "d": "x1.08 damage against bosses per level.", "base": 12.0, "g": 1.26, "fx": [["boss", "x", 1.08]], "b": 6},
	{"id": "m_heart", "res": "heart", "n": "Heart Mastery", "d": "x1.12 damage per level.", "base": 30.0, "g": 1.3, "fx": [["dmg", "x", 1.12]], "b": 1},
]

# Modules: crafted once, equipped in slots, levelled forever (cost grows).
const MODULES := [
	{"id": "serrated", "n": "Serrated Bit", "d": "+10% damage per level.", "craft": {"iron": 30.0}, "up": {"ore": 400.0, "iron": 8.0}, "g": 1.3, "fx": [["dmg", "%", 10.0]], "i": "teeth", "b": 1},
	{"id": "lens", "n": "Focus Lens", "d": "+3% drill radius per level.", "craft": {"crystal": 20.0}, "up": {"iron": 40.0, "crystal": 6.0}, "g": 1.32, "fx": [["rad", "%", 3.0]], "i": "ring", "b": 2},
	{"id": "prospector", "n": "Prospector Array", "d": "+12% of every resource per level.", "craft": {"crystal": 35.0}, "up": {"ore": 2000.0, "crystal": 8.0}, "g": 1.3, "fx": [["res", "%", 12.0]], "i": "coin", "b": 2},
	{"id": "capacitor", "n": "Flux Capacitor", "d": "+2 seconds of battery per level.", "craft": {"iron": 60.0, "crystal": 10.0}, "up": {"iron": 60.0, "crystal": 5.0}, "g": 1.33, "fx": [["bat", "+", 2.0]], "i": "battery", "b": 2},
	{"id": "tesla", "n": "Tesla Coil", "d": "+15% arc damage and +1% critical chance per level.", "craft": {"ember": 25.0}, "up": {"crystal": 60.0, "ember": 6.0}, "g": 1.33, "fx": [["chain", "+", 15.0], ["crit", "+", 1.0]], "i": "bolt", "b": 3},
	{"id": "embercore", "n": "Ember Core", "d": "+12% burn damage per level.", "craft": {"ember": 50.0}, "up": {"iron": 400.0, "ember": 8.0}, "g": 1.33, "fx": [["burn", "+", 12.0]], "i": "flame", "b": 3},
	{"id": "cryo", "n": "Cryo Regulator", "d": "Battery drain grows 4% slower per level.", "craft": {"frost": 25.0}, "up": {"ember": 60.0, "frost": 6.0}, "g": 1.34, "fx": [["drain", "x", 0.96]], "i": "snow", "b": 4},
	{"id": "seeder", "n": "Spore Seeder", "d": "+6% rock spawn rate and +1 rock cap per level.", "craft": {"spore": 25.0}, "up": {"frost": 50.0, "spore": 5.0}, "g": 1.35, "fx": [["spawn", "%", 6.0], ["cap", "+", 1.0]], "i": "wave", "b": 5},
	{"id": "compass", "n": "Relic Compass", "d": "+0.4% power-up chance and +5% power-up duration per level.", "craft": {"relic": 15.0}, "up": {"spore": 50.0, "relic": 4.0}, "g": 1.36, "fx": [["power", "+", 0.4], ["pdur", "%", 5.0]], "i": "capsule", "b": 6},
	{"id": "heartlens", "n": "Heart Lens", "d": "x1.15 damage against bosses and +20% boss rewards per level.", "craft": {"heart": 6.0}, "up": {"relic": 40.0, "heart": 3.0}, "g": 1.38, "fx": [["boss", "x", 1.15], ["bounty", "%", 20.0]], "i": "heart", "b": 1},
]

# Refinery: turn an older resource into the next one.
const RECIPES := [
	{"from": "ore", "to": "iron", "rate": 250.0, "b": 1},
	{"from": "iron", "to": "crystal", "rate": 120.0, "b": 2},
	{"from": "crystal", "to": "ember", "rate": 80.0, "b": 3},
	{"from": "ember", "to": "frost", "rate": 60.0, "b": 4},
	{"from": "frost", "to": "spore", "rate": 50.0, "b": 5},
	{"from": "spore", "to": "relic", "rate": 40.0, "b": 6},
	{"from": "relic", "to": "heart", "rate": 30.0, "b": 7},
]

# Reactor (prestige) upgrades, paid in Echoes. They survive every reforge.
const RESONANCE := [
	{"id": "r_dmg", "n": "Resonant Drill", "d": "x1.3 damage per level.", "base": 1.0, "g": 1.5, "m": 0, "fx": [["dmg", "x", 1.3]]},
	{"id": "r_res", "n": "Echo Harvest", "d": "x1.25 of every resource per level.", "base": 1.0, "g": 1.55, "m": 0, "fx": [["res", "x", 1.25]]},
	{"id": "r_bat", "n": "Warm Battery", "d": "+5 seconds of battery per level.", "base": 2.0, "g": 1.6, "m": 10, "fx": [["bat", "+", 5.0]]},
	{"id": "r_start", "n": "Head Start", "d": "Start each reforge with ore, iron and crystal. More per level.", "base": 3.0, "g": 2.0, "m": 6, "fx": []},
	{"id": "r_keep", "n": "Long Memory", "d": "Keep 5% of your resources through a reforge, per level.", "base": 5.0, "g": 1.7, "m": 10, "fx": []},
	{"id": "r_echo", "n": "Resonant Echoes", "d": "+20% Echoes from each reforge per level.", "base": 4.0, "g": 1.6, "m": 20, "fx": []},
	{"id": "r_crit", "n": "Lucky Strike", "d": "+5% critical chance per level.", "base": 3.0, "g": 1.8, "m": 5, "fx": [["crit", "+", 5.0]]},
	{"id": "r_boss", "n": "Boss Hunter", "d": "x1.5 damage against bosses per level.", "base": 5.0, "g": 1.7, "m": 10, "fx": [["boss", "x", 1.5]]},
	{"id": "r_slot", "n": "Reactor Bay", "d": "+1 module slot per level.", "base": 25.0, "g": 4.0, "m": 2, "fx": [["slots", "+", 1.0]]},
	{"id": "r_off", "n": "Offline Engines", "d": "Doubles Auto-Miner earnings and adds 4 hours to its limit, per level.", "base": 10.0, "g": 3.0, "m": 3, "fx": [["offline_x", "x", 2.0]]},
	{"id": "r_power", "n": "Echo Capsules", "d": "+1% power-up chance per level.", "base": 4.0, "g": 1.8, "m": 5, "fx": [["power", "+", 1.0]]},
	{"id": "r_drone", "n": "Ghost Drone", "d": "+1 drone per level.", "base": 8.0, "g": 2.5, "m": 3, "fx": [["drones", "+", 1.0]]},
]

const ABILITIES := {
	"seismic": {"name": "Seismic", "cd": 18.0, "c": "ff7a3d"},
	"overdrive": {"name": "Overdrive", "cd": 35.0, "c": "46e0cf"},
	"ion": {"name": "Ion Storm", "cd": 25.0, "c": "c9a8ff"},
}

# Feats: each one done adds +3% resources and +2% damage for good.
const FEATS := [
	{"id": "f_r1", "n": "First Crack", "d": "Break 100 rocks.", "k": "rocks", "v": 100},
	{"id": "f_r2", "n": "Rockbreaker", "d": "Break 2,500 rocks.", "k": "rocks", "v": 2500},
	{"id": "f_r3", "n": "Quarry", "d": "Break 25,000 rocks.", "k": "rocks", "v": 25000},
	{"id": "f_r4", "n": "Tectonic", "d": "Break 250,000 rocks.", "k": "rocks", "v": 250000},
	{"id": "f_d1", "n": "Regular", "d": "Finish 10 digs.", "k": "runs", "v": 10},
	{"id": "f_d2", "n": "Veteran", "d": "Finish 100 digs.", "k": "runs", "v": 100},
	{"id": "f_d3", "n": "Lifer", "d": "Finish 500 digs.", "k": "runs", "v": 500},
	{"id": "f_b1", "n": "Giant Slayer", "d": "Defeat a boss.", "k": "bosses", "v": 1},
	{"id": "f_b2", "n": "Warden Breaker", "d": "Defeat 10 bosses.", "k": "bosses", "v": 10},
	{"id": "f_b3", "n": "Kindler's Bane", "d": "Defeat 50 bosses.", "k": "bosses", "v": 50},
	{"id": "f_c1", "n": "Chain Reaction", "d": "Reach a 25 combo.", "k": "combo", "v": 25},
	{"id": "f_c2", "n": "Avalanche", "d": "Reach a 100 combo.", "k": "combo", "v": 100},
	{"id": "f_c3", "n": "Landslide", "d": "Reach a 300 combo.", "k": "combo", "v": 300},
	{"id": "f_p1", "n": "Care Package", "d": "Collect 10 power-ups.", "k": "powers", "v": 10},
	{"id": "f_p2", "n": "Supply Chain", "d": "Collect 200 power-ups.", "k": "powers", "v": 200},
	{"id": "f_e1", "n": "Spare Parts", "d": "Use 25 battery cells.", "k": "cells", "v": 25},
	{"id": "f_e2", "n": "Power Hungry", "d": "Use 500 battery cells.", "k": "cells", "v": 500},
	{"id": "f_l1", "n": "Long Haul", "d": "Last 90 seconds in one dig.", "k": "longest", "v": 90},
	{"id": "f_l2", "n": "Marathon", "d": "Last 4 minutes in one dig.", "k": "longest", "v": 240},
	{"id": "f_o1", "n": "Ore Baron", "d": "Mine 1 million ore in total.", "k": "life_ore", "v": 1000000},
	{"id": "f_o2", "n": "Ore Tycoon", "d": "Mine 1 billion ore in total.", "k": "life_ore", "v": 1000000000},
	{"id": "f_i1", "n": "Ironclad", "d": "Mine 10,000 iron in total.", "k": "life_iron", "v": 10000},
	{"id": "f_x1", "n": "Prism Keeper", "d": "Mine 5,000 crystal in total.", "k": "life_crystal", "v": 5000},
	{"id": "f_m1", "n": "Firewalker", "d": "Mine 2,000 ember in total.", "k": "life_ember", "v": 2000},
	{"id": "f_f1", "n": "Permafrost", "d": "Mine 2,000 frost in total.", "k": "life_frost", "v": 2000},
	{"id": "f_s1", "n": "Mycologist", "d": "Mine 2,000 spores in total.", "k": "life_spore", "v": 2000},
	{"id": "f_h1", "n": "Archaeologist", "d": "Mine 1,000 relics in total.", "k": "life_relic", "v": 1000},
	{"id": "f_rf1", "n": "Reborn", "d": "Reforge the rig once.", "k": "reforges", "v": 1},
	{"id": "f_rf2", "n": "Eternal Rig", "d": "Reforge the rig 10 times.", "k": "reforges", "v": 10},
	{"id": "f_a1", "n": "Into the Dark", "d": "Reach Abyss depth 5.", "k": "abyss", "v": 5},
	{"id": "f_a2", "n": "No Bottom", "d": "Reach Abyss depth 25.", "k": "abyss", "v": 25},
	{"id": "f_ab", "n": "Kindler", "d": "Wake the Heart.", "k": "biomes", "v": 9},
]

# Story scenes. Speakers: ADA (Foreman, on the radio), BIT (the drill), HEART, LOG.
const STORY := {
	"intro": {"t": "Cold Ground", "lines": [
		["ADA", "BIT, you awake down there? Good. The radio's crackly, so listen close."],
		["ADA", "The ground under Haldane's Reach is going cold. Our heat taps are failing one by one."],
		["ADA", "Survey says the planet's core, the one the old settlers called the Heart, has gone quiet. No Heart, no heat. No heat, no colony."],
		["BIT", "Understood. Objective: drill to the planet's core. Estimated depth: very."],
		["ADA", "Ha. Start small. Break rock, send ore up the line, and I'll bolt better parts onto you."],
		["ADA", "Steer the drill over rocks to grind them down. Watch your battery. When it's flat, I'll winch you back up."]]},
	"first_return": {"t": "Parts and Patience", "lines": [
		["ADA", "Not bad for an old rig. That ore buys parts."],
		["ADA", "Open the upgrade tree. Tap a part to see what it does, tap it again to buy it."],
		["BIT", "Requesting a larger drill bit."],
		["ADA", "Earn it. And watch for the big one: dig deep enough in one go and something down there will notice."]]},
	"b1": {"t": "Machined Edges", "lines": [
		["BIT", "The large rock fought back. Rocks do not usually fight back."],
		["ADA", "That wasn't a rock. I'm looking at the fragment you sent up. Machined edges. Somebody built that thing."],
		["ADA", "Below you is Rustveins. Iron, and lots of it. Iron means real tools: arcs, charges, drones."],
		["BIT", "Who builds a guardian at the bottom of a hole?"],
		["ADA", "Someone who didn't want visitors. Keep digging. You can pick which layer to dig before you drop."],
		["ADA", "One more thing. With iron coming in, I've opened the Forge. Craft modules there and fit them to the rig."]]},
	"b2": {"t": "The Singing Stone", "lines": [
		["ADA", "Readings are going strange. Is that light down there? There shouldn't be light down there."],
		["BIT", "Crystal formations. They hum at forty hertz. That matches old recordings of the core."],
		["ADA", "The Heart's song, stored in stone. Crystals can tune your gear. Check the Forge: modules and the refinery."],
		["BIT", "The refinery can turn our surplus ore and iron into crystal. Nothing we mine is wasted."]]},
	"b3": {"t": "Kindlers", "lines": [
		["BIT", "Wall carvings. Tall figures holding a burning sphere."],
		["ADA", "Kindlers. Colony legend says the first settlers found their marks. Everyone thought it was a story."],
		["ADA", "Next layer is the Magma Vents. It's hot, BIT. Your casing is rated for... well. Be quick."],
		["BIT", "Embers detected. They keep burning after they break. Useful."]]},
	"b4": {"t": "Echoes", "lines": [
		["BIT", "Casing temperature critical. Several of my parts have melted."],
		["ADA", "I saw. BIT, something odd. When your chassis melted, your core logged readings it never took."],
		["BIT", "Echoes. The Heart resonated with me. I remember digs I have not done yet."],
		["ADA", "Then we use it. If I rebuild you from scratch, those echoes make you stronger. I'm calling it the Reactor."],
		["LOG", "Reactor unlocked. Reforge the rig to turn everything you have mined into Echoes. Modules, feats and unlocked layers stay."],
		["ADA", "Below the vents there's ice. Ice, under magma. Something is drawing the heat away."]]},
	"first_reforge": {"t": "Same Hole, Smarter Drill", "lines": [
		["BIT", "Rebuild complete. All systems feel... familiar."],
		["ADA", "Welcome back. Same hole, smarter drill. Spend those Echoes in the Reactor."]]},
	"b5": {"t": "Under the Ice", "lines": [
		["BIT", "The ice was a lid. Under it, there is life."],
		["ADA", "Fungus? At this depth? It must be feeding on the Heart's last warmth."],
		["BIT", "It is also feeding on my drill bit."],
		["ADA", "Then don't let it. Puffballs burst into smaller spores when struck. Use that."]]},
	"b6": {"t": "The Buried City", "lines": [
		["ADA", "BIT, my screen's full of structure. Walls. Streets. A city."],
		["BIT", "A Kindler city. The inscriptions read: 'We gave it fire and it gave us forever. Then we slept.'"],
		["ADA", "Slept? Where are they now?"],
		["BIT", "Unknown. The Sentinel ahead may know. It is very large and very angry."]]},
	"b7": {"t": "Kindler", "lines": [
		["BIT", "The Sentinel stopped. It spoke before it shut down: 'Kindler. At last.'"],
		["ADA", "It thought you were one of them?"],
		["BIT", "I carry the Heart's echoes. Perhaps, now, I am."],
		["ADA", "Then go home, Kindler. The Heart is right below you."]]},
	"ending": {"t": "The Heart Wakes", "lines": [
		["HEART", "...warm..."],
		["BIT", "The Heart is not a stone. It was asleep, waiting for someone to stir the fire."],
		["HEART", "KINDLER. YOU WOKE ME. THE COLD WILL END."],
		["ADA", "BIT! Our heat taps... they're all back. Every one of them. You did it!"],
		["BIT", "Objective complete. Request: permission to keep digging."],
		["ADA", "Keep digging? There's nothing below the core."],
		["BIT", "Sensors disagree. Something is down there. Something older than the Kindlers."],
		["LOG", "The Abyss is open. It never ends: each boss you beat takes you one depth deeper."]]},
	"abyss5": {"t": "Older Things", "lines": [
		["BIT", "Abyss depth five. The rock here is not rock. It remembers being something else."],
		["ADA", "Come up if it gets weird, BIT."],
		["BIT", "It got weird several depths ago."]]},
}
