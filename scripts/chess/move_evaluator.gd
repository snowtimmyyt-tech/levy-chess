class_name MoveEvaluator
extends RefCounted
## Grades a move by comparing it with the engine's best move at the same depth.

const GRADES := ["Brilliant", "Best", "Excellent", "Good", "Inaccuracy", "Mistake", "Blunder"]


static func classify(loss: int) -> String:
	if loss <= 8:
		return "Best"
	if loss <= 25:
		return "Excellent"
	if loss <= 60:
		return "Good"
	if loss <= 130:
		return "Inaccuracy"
	if loss <= 260:
		return "Mistake"
	return "Blunder"


## Static exchange: material the side to move can win by capturing on sq.
static func exchange(p: ChessPosition, sq: int) -> int:
	var best_move := -1
	var cheapest := 100000
	for m in p.legal_moves():
		if ChessPosition.m_to(m) != sq:
			continue
		var v := absi(p.board[ChessPosition.m_from(m)])
		var w: int = 10000 if v == ChessPosition.KING else ChessAI.VALUE[v]
		if w < cheapest:
			cheapest = w
			best_move = m
	if best_move < 0 or p.board[sq] == 0:
		return 0
	var gain: int = ChessAI.VALUE[absi(p.board[sq])]
	p.make(best_move)
	var result := maxi(0, gain - exchange(p, sq))
	p.unmake()
	return result


## Largest piece (knight or better) the side to move can now win, else 0.
static func hanging_value(p: ChessPosition) -> int:
	var worst := 0
	for s in 64:
		if p.board[s] * p.turn < 0 and absi(p.board[s]) >= 2 and absi(p.board[s]) <= 5:
			var gain := exchange(p, s)
			if gain >= 200:
				worst = maxi(worst, gain)
	return worst


static func analyse(before: ChessPosition, played: int, ai: ChessAI, depth: int = 2) -> Dictionary:
	var best := ai.choose(before, depth, 2500)
	var d: int = maxi(1, best.depth)
	ai.pos = before
	ai.deadline = 0
	ai.aborted = false
	var score: int = best.score if played == best.move else ai.score_move(played, d)
	var loss := maxi(0, best.score - score)
	# Missing a slower mate while still winning easily is not a blunder.
	if score > 800 and best.score > ChessAI.MATE - 100:
		loss = mini(loss, 100)
	var grade := classify(loss)
	var captured := absi(before.board[ChessPosition.m_to(played)])
	var mover := absi(before.board[ChessPosition.m_from(played)])
	before.make(played)
	var hang := hanging_value(before)
	var sacrifice: bool = mover > 1 and exchange(before, ChessPosition.m_to(played)) - ChessAI.VALUE[captured] >= 200
	var mate := before.in_check() and before.legal_moves().is_empty()
	before.unmake()
	if mate:
		grade = "Best"
		loss = 0
	if loss <= 8 and sacrifice and score > -50 and score < 600:
		grade = "Brilliant"
	return {"grade": grade, "loss": loss, "score": score, "best_move": best.move, "hanging": hang}
