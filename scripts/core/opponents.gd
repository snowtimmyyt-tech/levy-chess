class_name Opponents
extends RefCounted

const ORDER := ["grandmaster", "nightmare", "watcher", "cat", "executioner"]
const DIFFICULTY := ["Easy", "Normal", "Hard"]
const DATA := {
	"cat": {
		"name": "The Cat", "title": "Knocks things over", "level": 1, "depth": 1, "noise": 170, "aggression": 20,
		"color": Color(1.0, 0.62, 0.1), "attack": "pounce",
		"bio": "It does not care about your opening. It cares about the red dot.",
		"lines": {"intro": "Mrrrow.", "good": "...purr?", "bad": "*slow blink*", "hang": "*tail twitches*", "queen": "HISSSS!", "check": "*arches back*", "win": "*knocks your king off the table*", "lose": "I meant to do that."},
	},
	"watcher": {
		"name": "The Watcher", "title": "Sees every square", "level": 2, "depth": 2, "noise": 90, "aggression": 0,
		"color": Color(0.55, 0.3, 1.0), "attack": "gaze",
		"bio": "Sometimes brilliant, sometimes distracted by something behind you.",
		"lines": {"intro": "I have watched you lose before.", "good": "I did not see that. Strange.", "bad": "I saw you do that.", "hang": "You left it where I can see it.", "queen": "My eyes... MY EYES.", "check": "You looked at my king.", "win": "I saw this from the start.", "lose": "I will keep watching."},
	},
	"grandmaster": {
		"name": "The Grandmaster", "title": "Dead for ninety years", "level": 3, "depth": 3, "noise": 20, "aggression": 0,
		"color": Color(0.2, 0.85, 0.55), "attack": "grid",
		"bio": "Patient, balanced and precise. He never resigned his last game.",
		"lines": {"intro": "Sit. We have all the time in the world.", "good": "Ah. A fine move.", "bad": "Tsk. Did nobody teach you?", "hang": "I shall be taking that.", "queen": "Impossible. My queen!", "check": "A check? How bold.", "win": "Checkmate. As it was written.", "lose": "At last... I may rest."},
	},
	"nightmare": {
		"name": "The Nightmare", "title": "Attacks first", "level": 4, "depth": 3, "noise": 25, "aggression": 45,
		"color": Color(1.0, 0.12, 0.2), "attack": "spiral",
		"bio": "Loves captures and checks. Will happily overreach to reach you.",
		"lines": {"intro": "Don't fall asleep.", "good": "Grr. Lucky.", "bad": "HA HA HA HA!", "hang": "I can smell it.", "queen": "YOU WILL PAY FOR HER.", "check": "Get AWAY from him.", "win": "Now you never wake up.", "lose": "This is only a dream..."},
	},
	"executioner": {
		"name": "The Executioner", "title": "Final boss", "level": 5, "depth": 4, "noise": 0, "aggression": 0,
		"color": Color(0.85, 0.05, 0.02), "attack": "guillotine",
		"bio": "Says little. Calculates further than the others. The axe is real.",
		"lines": {"intro": "Kneel.", "good": "...", "bad": "Closer to the block.", "hang": "Forfeit.", "queen": "ENOUGH.", "check": "You dare.", "win": "Sentence carried out.", "lose": "The axe... falls... on me."},
	},
}


## Search settings for an opponent at difficulty 0..2.
static func ai_params(id: String, difficulty: int) -> Dictionary:
	var d: Dictionary = DATA[id]
	var depth: int = maxi(1, d.depth + [-1, 0, 1][difficulty])
	var noise: int = [d.noise + 80, d.noise, d.noise / 3][difficulty]
	return {"depth": depth, "noise": noise, "aggression": d.aggression, "time": [800, 2200, 4500][difficulty]}


static func score(id: String, difficulty: int) -> int:
	return (DATA[id].level - 1) * 3 + difficulty + 1
