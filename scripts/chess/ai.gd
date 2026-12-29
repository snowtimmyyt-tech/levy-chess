class_name ChessAI
extends RefCounted
## Alpha-beta search with iterative deepening and quiescence.

const VALUE := [0, 100, 320, 330, 500, 900, 0]
const MATE := 100000
const INF := 1000000

var pos: ChessPosition
var deadline := 0
var nodes := 0
var aborted := false
var cancel := false
var qlimit := 10


func evaluate() -> int:
	var score := 0
	var heavy := 0
	var b := pos.board
	for s in 64:
		var t := absi(b[s])
		if t >= 2 and t <= 5:
			heavy += VALUE[t]
	var endgame := heavy <= 2600
	for s in 64:
		var v := b[s]
		if v == 0:
			continue
		var c := 1 if v > 0 else -1
		var t := v * c
		var f := s % 8
		var r := s / 8 if c == 1 else 7 - s / 8
		var centre := 6 - (absi(2 * f - 7) + absi(2 * r - 7)) / 2
		var bonus := 0
		match t:
			1:
				bonus = (r - 1) * (12 if endgame else 4)
				if f == 3 or f == 4:
					bonus += 6 * mini(r - 1, 3)
			2: bonus = centre * 8 - 20
			3: bonus = centre * 5 - 10 - (12 if r == 0 else 0)
			4: bonus = (25 if r == 6 else 0) + (6 if f == 3 or f == 4 else 0)
			5: bonus = centre * 2
			6:
				if endgame:
					bonus = centre * 10 - 30
				else:
					bonus = -r * 20 + (25 if r == 0 and (f <= 2 or f >= 6) else 0)
		score += c * (VALUE[t] + bonus)
	return score * pos.turn


func _order(moves: Array, first: int) -> Array:
	var keyed: Array = []
	var b := pos.board
	for m in moves:
		var k := 0
		var victim := absi(b[(m >> 6) & 63])
		if m == first:
			k = 1000000
		elif victim:
			k = 10000 + VALUE[victim] * 10 - VALUE[absi(b[m & 63])]
		elif (m >> 12) & 15:
			k = 9000
		keyed.append([k, m])
	keyed.sort_custom(func(a, c): return a[0] > c[0])
	return keyed.map(func(a): return a[1])


func _out_of_time() -> bool:
	if cancel or (deadline and nodes & 511 == 0 and Time.get_ticks_msec() > deadline):
		aborted = true
	return aborted


func _quiesce(alpha: int, beta: int, ply: int) -> int:
	nodes += 1
	var stand := evaluate()
	if stand >= beta or ply > qlimit or _out_of_time():
		return stand
	alpha = maxi(alpha, stand)
	var us := pos.turn
	for m in _order(pos.pseudo_moves(true), -1):
		pos.make(m)
		if pos.attacked(pos.kings[0 if us == 1 else 1], -us):
			pos.unmake()
			continue
		var score := -_quiesce(-beta, -alpha, ply + 1)
		pos.unmake()
		if score >= beta:
			return score
		alpha = maxi(alpha, score)
	return alpha


func _search(depth: int, alpha: int, beta: int, ply: int) -> int:
	if _out_of_time():
		return 0
	if pos.halfmove >= 100:
		return 0
	var check := pos.in_check()
	if check and ply < 6:
		depth += 1
	if depth <= 0:
		return _quiesce(alpha, beta, ply)
	nodes += 1
	var us := pos.turn
	var best := -INF
	var any := false
	for m in _order(pos.pseudo_moves(), -1):
		pos.make(m)
		if pos.attacked(pos.kings[0 if us == 1 else 1], -us):
			pos.unmake()
			continue
		any = true
		var score := -_search(depth - 1, -beta, -alpha, ply + 1)
		pos.unmake()
		if aborted:
			return 0
		best = maxi(best, score)
		alpha = maxi(alpha, score)
		if alpha >= beta:
			break
	if not any:
		return -MATE + ply if check else 0
	return best


## Score of one move from the mover's point of view.
func score_move(m: int, depth: int) -> int:
	pos.make(m)
	var s := -_search(depth - 1, -INF, INF, 1)
	pos.unmake()
	return s


## Returns {move, score, depth}. noise (centipawns) weakens play; aggression
## rewards checks and captures; seen holds position keys already played.
func choose(position: ChessPosition, max_depth: int, time_ms: int = 3000,
		noise: int = 0, aggression: int = 0, seen: Dictionary = {},
		advance: int = 0, pawns: int = 0) -> Dictionary:
	pos = position
	aborted = false
	nodes = 0
	var moves := pos.legal_moves()
	var queens := 0
	for v in pos.board:
		if absi(v) == ChessPosition.QUEEN:
			queens += 1
	qlimit = 5 if queens > 3 else 10
	if moves.is_empty():
		return {"move": -1, "score": 0, "depth": 0}
	moves.shuffle()
	moves = _order(moves, -1)
	var best_move: int = moves[0]
	var best_score := 0
	var reached := 0
	var start := Time.get_ticks_msec()
	var scores := {}
	for depth in range(1, max_depth + 1):
		# Depth 1 always completes so there is a sensible move.
		deadline = 0 if depth == 1 else start + time_ms
		var alpha := -INF
		var iter_best: int = best_move
		var iter := {}
		for m in _order(moves, best_move):
			# With noise or aggression every move needs a true score.
			var window := -INF if (noise > 0 or aggression > 0 or advance or pawns) else alpha
			pos.make(m)
			var s := -_search(depth - 1, -INF, -window, 1)
			if not seen.is_empty() and seen.has(pos.key()):
				s = s / 4
			pos.unmake()
			if aborted:
				break
			iter[m] = s
			if s > alpha:
				alpha = s
				iter_best = m
		if aborted:
			break
		best_move = iter_best
		best_score = alpha
		scores = iter
		reached = depth
		if absi(best_score) > MATE - 100:
			break
	if (noise > 0 or aggression > 0 or advance or pawns) and absi(best_score) < MATE - 100:
		var top := -INF
		for m in scores:
			var bonus := randi_range(-noise, noise)
			# Personal style: push forward or hang back, and a liking for pawn moves.
			var from := ChessPosition.m_from(m)
			bonus += advance * (ChessPosition.m_to(m) / 8 - from / 8) * pos.turn
			if absi(pos.board[from]) == ChessPosition.PAWN:
				bonus += pawns
			if aggression > 0:
				if pos.board[ChessPosition.m_to(m)] != 0:
					bonus += aggression
				pos.make(m)
				if pos.in_check():
					bonus += aggression
				pos.unmake()
			# Never let weakness walk past a forced mate against us.
			if scores[m] < -MATE + 100:
				bonus -= MATE
			if scores[m] + bonus > top:
				top = scores[m] + bonus
				best_move = m
		best_score = scores[best_move]
	return {"move": best_move, "score": best_score, "depth": reached}
