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
var table := {}   # position hash -> [depth, score, bound, best move]
var killers := {} # ply -> [quiet moves that caused cutoffs]
var history := {} # from|to -> how often a quiet move was good
const EXACT := 0
const LOWER := 1
const UPPER := 2

# Piece-square tables from white's side, a1 first.
const PST_PAWN := [0,0,0,0,0,0,0,0, 5,10,10,-20,-20,10,10,5, 5,-5,-10,0,0,-10,-5,5, 0,0,0,22,22,0,0,0, 5,5,10,27,27,10,5,5, 10,10,20,30,30,20,10,10, 50,50,50,50,50,50,50,50, 0,0,0,0,0,0,0,0]
const PST_KNIGHT := [-50,-40,-30,-30,-30,-30,-40,-50, -40,-20,0,5,5,0,-20,-40, -30,5,10,15,15,10,5,-30, -30,0,15,20,20,15,0,-30, -30,5,15,20,20,15,5,-30, -30,0,10,15,15,10,0,-30, -40,-20,0,0,0,0,-20,-40, -50,-40,-30,-30,-30,-30,-40,-50]
const PST_BISHOP := [-20,-10,-10,-10,-10,-10,-10,-20, -10,5,0,0,0,0,5,-10, -10,10,10,10,10,10,10,-10, -10,0,10,10,10,10,0,-10, -10,5,5,10,10,5,5,-10, -10,0,5,10,10,5,0,-10, -10,0,0,0,0,0,0,-10, -20,-10,-10,-10,-10,-10,-10,-20]
const PST_ROOK := [0,0,0,5,5,0,0,0, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, -5,0,0,0,0,0,0,-5, 5,10,10,10,10,10,10,5, 0,0,0,0,0,0,0,0]
const PST_QUEEN := [-20,-10,-10,-5,-5,-10,-10,-20, -10,0,5,0,0,0,0,-10, -10,5,5,5,5,5,0,-10, 0,0,5,5,5,5,0,-5, -5,0,5,5,5,5,0,-5, -10,0,5,5,5,5,0,-10, -10,0,0,0,0,0,0,-10, -20,-10,-10,-5,-5,-10,-10,-20]
const PST_KING := [20,30,10,0,0,10,30,20, 20,20,0,0,0,0,20,20, -10,-20,-20,-20,-20,-20,-20,-10, -20,-30,-30,-40,-40,-30,-30,-20, -30,-40,-40,-50,-50,-40,-40,-30, -30,-40,-40,-50,-50,-40,-40,-30, -30,-40,-40,-50,-50,-40,-40,-30, -30,-40,-40,-50,-50,-40,-40,-30]


static var _value_at := PackedInt32Array() # [(piece + 6) * 64 + square]
var _wp := PackedInt32Array([0,0,0,0,0,0,0,0]) # white pawn ranks per file, as bits
var _bp := PackedInt32Array([0,0,0,0,0,0,0,0])


static func _build_tables() -> void:
	if not _value_at.is_empty():
		return
	_value_at.resize(13 * 64)
	var tables := [null, PST_PAWN, PST_KNIGHT, PST_BISHOP, PST_ROOK, PST_QUEEN, null]
	for t in range(1, 6):
		for s in 64:
			_value_at[(t + 6) * 64 + s] = VALUE[t] + tables[t][s]
			_value_at[(6 - t) * 64 + s] = -(VALUE[t] + tables[t][s ^ 56])


func evaluate() -> int:
	if _value_at.is_empty():
		_build_tables()
	var b := pos.board
	var score := 0
	var heavy := 0
	var white_bishops := 0
	var black_bishops := 0
	_wp.fill(0)
	_bp.fill(0)
	for s in 64:
		var v := b[s]
		if v == 0:
			continue
		score += _value_at[(v + 6) * 64 + s]
		match v:
			1: _wp[s & 7] |= 1 << (s >> 3)
			-1: _bp[s & 7] |= 1 << (s >> 3)
			2, -2: heavy += 320
			3:
				heavy += 330
				white_bishops += 1
			-3:
				heavy += 330
				black_bishops += 1
			4, -4: heavy += 500
			5, -5: heavy += 900
	var endgame := heavy <= 2600
	if white_bishops >= 2:
		score += 30
	if black_bishops >= 2:
		score -= 30
	for f in 8:
		var w := _wp[f]
		var k := _bp[f]
		if w == 0 and k == 0:
			continue
		var w_side := (_wp[f - 1] if f > 0 else 0) | (_wp[f + 1] if f < 7 else 0)
		var k_side := (_bp[f - 1] if f > 0 else 0) | (_bp[f + 1] if f < 7 else 0)
		if w:
			if w & (w - 1):
				score -= 14 # doubled
			if w_side == 0:
				score -= 12 # isolated
			var blockers := k | k_side
			for r in range(1, 7):
				if w & (1 << r) and blockers >> (r + 1) == 0:
					score += r * r * (4 if endgame else 2) # passed
		if k:
			if k & (k - 1):
				score += 14
			if k_side == 0:
				score += 12
			var blockers := w | w_side
			for r in range(1, 7):
				if k & (1 << r) and blockers & ((1 << r) - 1) == 0:
					score -= (7 - r) * (7 - r) * (4 if endgame else 2)
	var wk: int = pos.kings[0]
	var bk: int = pos.kings[1]
	if endgame:
		score += (6 - (absi(2 * (wk & 7) - 7) + absi(2 * (wk >> 3) - 7)) / 2) * 10
		score -= (6 - (absi(2 * (bk & 7) - 7) + absi(2 * (bk >> 3) - 7)) / 2) * 10
	else:
		score += PST_KING[wk] - PST_KING[bk ^ 56]
		for g in range(maxi(0, (wk & 7) - 1), mini(7, (wk & 7) + 1) + 1):
			if _wp[g] & (1 << ((wk >> 3) + 1)):
				score += 10
		for g in range(maxi(0, (bk & 7) - 1), mini(7, (bk & 7) + 1) + 1):
			if bk >> 3 and _bp[g] & (1 << ((bk >> 3) - 1)):
				score -= 10
	return score * pos.turn


func _key() -> int:
	return hash(pos.board) * 524288 + (pos.turn + 1) * 131072 + pos.castling * 1024 + pos.ep + 1


## Best-looking moves first. Priority and move are packed into one integer so
## the native sort can be used.
func _order(moves: Array, first: int, ply: int = -1) -> Array:
	var b := pos.board
	var slot: Array = killers.get(ply, []) if ply >= 0 else []
	var keyed := PackedInt64Array()
	keyed.resize(moves.size())
	for i in moves.size():
		var m: int = moves[i]
		var k := 0
		var victim := absi(b[(m >> 6) & 63])
		if m == first:
			k = 1000000
		elif victim:
			k = 10000 + VALUE[victim] * 10 - VALUE[absi(b[m & 63])]
		elif (m >> 12) & 15:
			k = 9000
		elif ply >= 0:
			k = 8000 if m in slot else mini(history.get(m & 4095, 0), 7000)
		keyed[i] = (k << 20) | m
	keyed.sort()
	var out: Array = []
	out.resize(moves.size())
	for i in moves.size():
		out[i] = keyed[moves.size() - 1 - i] & 0xFFFFF
	return out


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
		# A capture that cannot possibly raise alpha is not worth searching.
		if not (m >> 12) & 15 and stand + VALUE[absi(pos.board[(m >> 6) & 63])] + 200 < alpha:
			continue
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


func _has_pieces() -> bool:
	for v in pos.board:
		if v * pos.turn >= ChessPosition.KNIGHT and v * pos.turn <= ChessPosition.QUEEN:
			return true
	return false


## Negamax with a transposition table, null-move pruning, killer and history
## ordering, late move reductions and principal variation search.
func _search(depth: int, alpha: int, beta: int, ply: int, allow_null: bool = true) -> int:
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
	var key := _key()
	var entry = table.get(key)
	var first := -1
	if entry != null:
		first = entry[3]
		if entry[0] >= depth and (entry[2] == EXACT or (entry[2] == LOWER and entry[1] >= beta) or (entry[2] == UPPER and entry[1] <= alpha)):
			return entry[1]
	# If passing still fails high, the position is good enough to cut.
	if allow_null and not check and depth >= 3 and beta < MATE - 100 and _has_pieces() and evaluate() >= beta:
		var ep := pos.ep
		pos.turn = -pos.turn
		pos.ep = -1
		var s := -_search(depth - 3, -beta, -beta + 1, ply + 1, false)
		pos.turn = -pos.turn
		pos.ep = ep
		if aborted:
			return 0
		if s >= beta:
			return beta
	var us := pos.turn
	var best := -INF
	var best_move := -1
	var bound := UPPER
	var count := 0
	for m in _order(pos.pseudo_moves(), first, ply):
		var quiet: bool = pos.board[(m >> 6) & 63] == 0 and not (m >> 12) & 15
		pos.make(m)
		if pos.attacked(pos.kings[0 if us == 1 else 1], -us):
			pos.unmake()
			continue
		count += 1
		var score := 0
		if count == 1:
			score = -_search(depth - 1, -beta, -alpha, ply + 1)
		else:
			var reduce := 1 if depth >= 3 and count > 4 and quiet and not check and not pos.in_check() else 0
			score = -_search(depth - 1 - reduce, -alpha - 1, -alpha, ply + 1)
			if score > alpha and reduce:
				score = -_search(depth - 1, -alpha - 1, -alpha, ply + 1)
			if score > alpha and score < beta:
				score = -_search(depth - 1, -beta, -alpha, ply + 1)
		pos.unmake()
		if aborted:
			return 0
		if score > best:
			best = score
			best_move = m
		if score > alpha:
			alpha = score
			bound = EXACT
		if alpha >= beta:
			bound = LOWER
			if quiet:
				var slot: Array = killers.get(ply, [])
				if m not in slot:
					slot.push_front(m)
					killers[ply] = slot.slice(0, 2)
				history[m & 4095] = history.get(m & 4095, 0) + depth * depth
			break
	if count == 0:
		return -MATE + ply if check else 0
	if absi(best) < MATE - 100 and table.size() < 400000:
		table[key] = [depth, best, bound, best_move]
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
	table.clear()
	killers.clear()
	history.clear()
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
			var margin := noise * 2 + aggression * 2 + absi(advance) * 8 + absi(pawns)
			var window := -INF if alpha == -INF else alpha - margin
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
