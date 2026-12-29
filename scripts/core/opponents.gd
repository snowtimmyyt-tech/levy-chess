class_name Opponents
extends RefCounted

const ORDER := ["grandmaster", "nightmare", "watcher", "cat", "executioner", "levy", "evil_levy", "mittens", "snow_leopard", "magnus", "evil_mittens", "levy_mittensman"]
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

	"levy": {
		"name": "Levy Rozman", "title": "The chess commentator", "level": 3, "depth": 3, "noise": 25, "aggression": 8,
		"color": Color(0.72, 0.08, 0.12), "attack": "grid",
		"bio": "A fictional chess personality character with sharp commentary and dramatic reactions.",
		"lines": {"intro": "Welcome back to the board. Let's see what you've got.", "good": "Okay, that was actually a pretty good move.", "bad": "Wait. WHAT was that move?", "hang": "You just left that piece hanging.", "queen": "NO! Not the queen!", "check": "Hold on — that's check.", "win": "And that's the game.", "lose": "Well played. You earned that one."},
	},
	"evil_levy": {
		"name": "Evil Levy", "title": "The corrupted commentator", "level": 5, "depth": 4, "noise": 0, "aggression": 55,
		"color": Color(0.95, 0.04, 0.08), "attack": "spiral",
		"bio": "A fictional nightmare version with relentless pressure and sinister reactions.",
		"lines": {"intro": "The board is mine now.", "good": "You cannot keep getting lucky.", "bad": "HAHA. A gift.", "hang": "I see your weakness.", "queen": "YOUR QUEEN BELONGS TO ME.", "check": "There is nowhere left to hide.", "win": "The nightmare is over. For you.", "lose": "Impossible. This is not finished."},
	},
	"mittens": {
		"name": "Mittens", "title": "Tiny paws, dangerous tactics", "level": 2, "depth": 2, "noise": 110, "aggression": 24,
		"color": Color(0.9, 0.72, 0.48), "attack": "pounce",
		"bio": "A playful cat who may be plotting something behind those enormous eyes.",
		"lines": {"intro": "Mew. Your move.", "good": "*happy purring*", "bad": "*knocks a piece over*", "hang": "*paw reaches for your piece*", "queen": "MRAAAOW!", "check": "*ears flatten*", "win": "*victory pounce*", "lose": "*pretends to be asleep*"},
	},
	"snow_leopard": {
		"name": "Snow Leopard", "title": "The silent hunter", "level": 4, "depth": 3, "noise": 12, "aggression": 32,
		"color": Color(0.55, 0.72, 0.9), "attack": "gaze",
		"bio": "A patient, stealthy hunter who waits for one careless move.",
		"lines": {"intro": "I have already found your weakness.", "good": "A clean move.", "bad": "You left tracks.", "hang": "I am already there.", "queen": "The crown falls into the snow.", "check": "You have been spotted.", "win": "The hunt is complete.", "lose": "You escaped this time."},
	},
	"magnus": {
		"name": "Magnus Carlsen", "title": "The endgame machine", "level": 5, "depth": 4, "noise": 0, "aggression": 4,
		"color": Color(0.16, 0.48, 0.34), "attack": "grid",
		"bio": "A fictional chess-game character with a calm, positional playing style.",
		"lines": {"intro": "Let's play.", "good": "Interesting. Very interesting.", "bad": "That makes things easier.", "hang": "I think that piece is lost.", "queen": "That's a serious mistake.", "check": "Check.", "win": "Good game.", "lose": "Well played."},
	},
	"evil_mittens": {
		"name": "Evil Mittens", "title": "The nightmare kitten", "level": 5, "depth": 3, "noise": 10, "aggression": 50,
		"color": Color(0.72, 0.05, 0.18), "attack": "pounce",
		"bio": "The familiar kitten has stopped playing. Its eyes follow every move.",
		"lines": {"intro": "Prrrr... found you.", "good": "*slow, unsettling blink*", "bad": "*claws scrape the board*", "hang": "*stares at your hanging piece*", "queen": "MIIIIAAAUU!", "check": "*eyes glow red*", "win": "*the room goes silent*", "lose": "*vanishes beneath the table*"},
	},
	"levy_mittensman": {
		"name": "Levy Mittensman", "title": "The forbidden fusion", "level": 5, "depth": 4, "noise": 0, "aggression": 35,
		"color": Color(0.58, 0.12, 0.28), "attack": "spiral",
		"bio": "A secret fusion of Levy and Mittens. Nobody knows how it happened.",
		"lines": {"intro": "Welcome to the fur-midable endgame.", "good": "That move gets four paws up.", "bad": "That was paws-itively terrible.", "hang": "I can see that hanging piece from here.", "queen": "MY QUEEN! MY BEAUTIFUL QUEEN!", "check": "Check. Meow.", "win": "Checkmate, chat.", "lose": "I have been out-purred."},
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
