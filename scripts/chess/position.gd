class_name ChessPosition
extends RefCounted
## Complete chess rules. Squares 0..63 (a1 = 0, h8 = 63).
## Pieces: 1 pawn, 2 knight, 3 bishop, 4 rook, 5 queen, 6 king; negative = black.
## Move int: from | to << 6 | promotion << 12 | flag << 16

const PAWN := 1
const KNIGHT := 2
const BISHOP := 3
const ROOK := 4
const QUEEN := 5
const KING := 6
const F_NORMAL := 0
const F_DOUBLE := 1
const F_EP := 2
const F_CASTLE := 3
const START_FEN := "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
const LETTERS := " PNBRQK"

static var _knight: Array = []
static var _king: Array = []
static var _rays: Array = [] # [square][direction 0..7]; 0..3 straight, 4..7 diagonal

var board := PackedInt32Array()
var turn := 1
var castling := 0 # 1 WK, 2 WQ, 4 BK, 8 BQ
var ep := -1
var halfmove := 0
var fullmove := 1
var kings := [4, 60] # [white, black]
var _stack: Array = []


static func _init_tables() -> void:
	if not _rays.is_empty():
		return
	var dirs := [[1,0],[-1,0],[0,1],[0,-1],[1,1],[-1,1],[1,-1],[-1,-1]]
	var jumps := [[1,2],[2,1],[2,-1],[1,-2],[-1,-2],[-2,-1],[-2,1],[-1,2]]
	for s in 64:
		var f := s % 8
		var r := s / 8
		var n := PackedInt32Array()
		var k := PackedInt32Array()
		var rays := []
		for j in jumps:
			if f + j[0] >= 0 and f + j[0] < 8 and r + j[1] >= 0 and r + j[1] < 8:
				n.append((r + j[1]) * 8 + f + j[0])
		for d in dirs:
			var ray := PackedInt32Array()
			var x: int = f + d[0]
			var y: int = r + d[1]
			while x >= 0 and x < 8 and y >= 0 and y < 8:
				ray.append(y * 8 + x)
				x += d[0]
				y += d[1]
			rays.append(ray)
			if not ray.is_empty():
				k.append(ray[0])
		_knight.append(n)
		_king.append(k)
		_rays.append(rays)


func _init(fen: String = START_FEN) -> void:
	_init_tables()
	set_fen(fen)


func set_fen(fen: String) -> void:
	var p := fen.split(" ", false)
	board.resize(64)
	board.fill(0)
	var r := 7
	var f := 0
	for c in p[0]:
		if c == "/":
			r -= 1
			f = 0
		elif c.is_valid_int():
			f += int(c)
		else:
			var t := LETTERS.find(c.to_upper())
			var col := 1 if c == c.to_upper() else -1
			board[r * 8 + f] = t * col
			if t == KING:
				kings[0 if col == 1 else 1] = r * 8 + f
			f += 1
	turn = 1 if p.size() < 2 or p[1] == "w" else -1
	castling = 0
	if p.size() > 2:
		if "K" in p[2]: castling |= 1
		if "Q" in p[2]: castling |= 2
		if "k" in p[2]: castling |= 4
		if "q" in p[2]: castling |= 8
	ep = -1
	if p.size() > 3 and p[3] != "-":
		ep = parse_square(p[3])
	halfmove = int(p[4]) if p.size() > 4 else 0
	fullmove = int(p[5]) if p.size() > 5 else 1
	_stack.clear()


func key() -> String:
	var s := ""
	var empty := 0
	for r in range(7, -1, -1):
		for f in 8:
			var v := board[r * 8 + f]
			if v == 0:
				empty += 1
				continue
			if empty > 0:
				s += str(empty)
				empty = 0
			var ch := LETTERS[absi(v)]
			s += ch if v > 0 else ch.to_lower()
		if empty > 0:
			s += str(empty)
			empty = 0
		if r > 0:
			s += "/"
	var c := ""
	if castling & 1: c += "K"
	if castling & 2: c += "Q"
	if castling & 4: c += "k"
	if castling & 8: c += "q"
	return "%s %s %s %s" % [s, "w" if turn == 1 else "b", c if c != "" else "-", square_name(ep) if ep >= 0 else "-"]


func fen() -> String:
	return "%s %d %d" % [key(), halfmove, fullmove]


func copy() -> ChessPosition:
	return ChessPosition.new(fen())


static func square_name(s: int) -> String:
	return "abcdefgh"[s % 8] + str(s / 8 + 1)


static func parse_square(n: String) -> int:
	return "abcdefgh".find(n[0]) + (int(n[1]) - 1) * 8


static func m_from(m: int) -> int:
	return m & 63
static func m_to(m: int) -> int:
	return (m >> 6) & 63
static func m_promo(m: int) -> int:
	return (m >> 12) & 15
static func m_flag(m: int) -> int:
	return m >> 16


func attacked(sq: int, by: int) -> bool:
	var f := sq % 8
	var pr := sq - 8 * by
	if pr >= 0 and pr < 64:
		if f > 0 and board[pr - 1] == by:
			return true
		if f < 7 and board[pr + 1] == by:
			return true
	for t in _knight[sq]:
		if board[t] == KNIGHT * by:
			return true
	for t in _king[sq]:
		if board[t] == KING * by:
			return true
	var rays: Array = _rays[sq]
	for d in 8:
		for t in rays[d]:
			var v := board[t]
			if v == 0:
				continue
			if v == QUEEN * by or v == (ROOK if d < 4 else BISHOP) * by:
				return true
			break
	return false


func in_check(color: int = 0) -> bool:
	if color == 0:
		color = turn
	return attacked(kings[0 if color == 1 else 1], -color)


func _add_pawn(out: Array, from: int, to: int, flag: int = 0) -> void:
	var base := from | (to << 6) | (flag << 16)
	if to >= 56 or to < 8:
		for p in [QUEEN, ROOK, BISHOP, KNIGHT]:
			out.append(base | (p << 12))
	else:
		out.append(base)


func pseudo_moves(captures_only: bool = false) -> Array:
	var out: Array = []
	var us := turn
	for s in 64:
		var v := board[s]
		if v * us <= 0:
			continue
		var t := v * us
		if t == PAWN:
			var f := s % 8
			var one := s + 8 * us
			if board[one] == 0 and (not captures_only or one >= 56 or one < 8):
				_add_pawn(out, s, one)
				var start := 1 if us == 1 else 6
				if s / 8 == start and board[one + 8 * us] == 0 and not captures_only:
					out.append(s | ((one + 8 * us) << 6) | (F_DOUBLE << 16))
			for df in [-1, 1]:
				if f + df < 0 or f + df > 7:
					continue
				var c: int = one + df
				if board[c] * us < 0:
					_add_pawn(out, s, c)
				elif c == ep:
					_add_pawn(out, s, c, F_EP)
		elif t == KNIGHT or t == KING:
			for to in (_knight[s] if t == KNIGHT else _king[s]):
				if board[to] * us < 0 or (board[to] == 0 and not captures_only):
					out.append(s | (to << 6))
			if t == KING and not captures_only:
				_castle_moves(out, s)
		else:
			var first := 4 if t == BISHOP else 0
			var last := 4 if t == ROOK else 8
			for d in range(first, last):
				for to in _rays[s][d]:
					if board[to] == 0:
						if not captures_only:
							out.append(s | (to << 6))
						continue
					if board[to] * us < 0:
						out.append(s | (to << 6))
					break
	return out


func _castle_moves(out: Array, s: int) -> void:
	var home := 4 if turn == 1 else 60
	if s != home or attacked(s, -turn):
		return
	var ks := 1 if turn == 1 else 4
	var qs := 2 if turn == 1 else 8
	if castling & ks and board[home + 3] == ROOK * turn and board[home + 1] == 0 and board[home + 2] == 0:
		if not attacked(home + 1, -turn) and not attacked(home + 2, -turn):
			out.append(s | ((home + 2) << 6) | (F_CASTLE << 16))
	if castling & qs and board[home - 4] == ROOK * turn and board[home - 1] == 0 and board[home - 2] == 0 and board[home - 3] == 0:
		if not attacked(home - 1, -turn) and not attacked(home - 2, -turn):
			out.append(s | ((home - 2) << 6) | (F_CASTLE << 16))


static func _castle_mask(s: int) -> int:
	match s:
		0: return ~2
		4: return ~3
		7: return ~1
		56: return ~8
		60: return ~12
		63: return ~4
	return -1


func make(m: int) -> void:
	var from := m & 63
	var to := (m >> 6) & 63
	var promo := (m >> 12) & 15
	var flag := m >> 16
	var piece := board[from]
	var captured := board[to]
	_stack.append([m, captured, castling, ep, halfmove])
	board[to] = piece
	board[from] = 0
	ep = -1
	halfmove += 1
	if absi(piece) == PAWN or captured != 0:
		halfmove = 0
	if flag == F_EP:
		board[to - 8 * turn] = 0
	elif flag == F_DOUBLE:
		# Only record en passant when an enemy pawn could actually use it.
		var f := to % 8
		if (f > 0 and board[to - 1] == -turn) or (f < 7 and board[to + 1] == -turn):
			ep = from + 8 * turn
	elif flag == F_CASTLE:
		var rf := to + 1 if to > from else to - 2
		var rt := to - 1 if to > from else to + 1
		board[rt] = board[rf]
		board[rf] = 0
	if promo:
		board[to] = promo * turn
	if absi(piece) == KING:
		kings[0 if turn == 1 else 1] = to
	castling &= _castle_mask(from) & _castle_mask(to)
	if turn == -1:
		fullmove += 1
	turn = -turn


func unmake() -> void:
	var u: Array = _stack.pop_back()
	var m: int = u[0]
	var from := m & 63
	var to := (m >> 6) & 63
	var flag := m >> 16
	turn = -turn
	if turn == -1:
		fullmove -= 1
	var piece := board[to]
	if (m >> 12) & 15:
		piece = PAWN * turn
	board[from] = piece
	board[to] = u[1]
	if flag == F_EP:
		board[to - 8 * turn] = -turn
	elif flag == F_CASTLE:
		var rf := to + 1 if to > from else to - 2
		var rt := to - 1 if to > from else to + 1
		board[rf] = board[rt]
		board[rt] = 0
	if absi(piece) == KING:
		kings[0 if turn == 1 else 1] = from
	castling = u[2]
	ep = u[3]
	halfmove = u[4]


func legal_moves() -> Array:
	var out: Array = []
	var us := turn
	for m in pseudo_moves():
		make(m)
		if not attacked(kings[0 if us == 1 else 1], -us):
			out.append(m)
		unmake()
	return out


func insufficient_material() -> bool:
	var minors := 0
	var knights := 0
	var colors := {}
	for s in 64:
		var t := absi(board[s])
		if t == PAWN or t == ROOK or t == QUEEN:
			return false
		if t == KNIGHT:
			knights += 1
			minors += 1
		elif t == BISHOP:
			colors[(s / 8 + s % 8) % 2] = true
			minors += 1
	return minors <= 1 or (knights == 0 and colors.size() == 1)


## Turns every piece of color except the king into a queen. Returns
## {square: original type} so the change can be undone later. Earlier moves
## can no longer be unmade.
func ascend(color: int) -> Dictionary:
	var originals := {}
	for s in 64:
		var t := board[s] * color
		if t >= PAWN and t < QUEEN:
			originals[s] = t
			board[s] = QUEEN * color
	ep = -1
	castling &= ~(3 if color == 1 else 12)
	halfmove = 0
	_stack.clear()
	return originals


## Restores pieces still standing. A "pawn" that wandered to either end rank
## stays a queen, because a pawn cannot exist there.
func descend(color: int, originals: Dictionary) -> void:
	for s in originals:
		if board[s] == QUEEN * color and (originals[s] != PAWN or (s >= 8 and s < 56)):
			board[s] = originals[s] * color
	ep = -1
	halfmove = 0
	_stack.clear()


## Standard algebraic notation for a legal move in the current position.
func san(m: int) -> String:
	var from := m_from(m)
	var to := m_to(m)
	var t := absi(board[from])
	var s := ""
	if m_flag(m) == F_CASTLE:
		s = "O-O" if to > from else "O-O-O"
	else:
		var capture := board[to] != 0 or m_flag(m) == F_EP
		if t != PAWN:
			s = LETTERS[t]
			var same_file := false
			var same_rank := false
			var ambiguous := false
			for o in legal_moves():
				if m_to(o) == to and m_from(o) != from and board[m_from(o)] == board[from]:
					ambiguous = true
					same_file = same_file or m_from(o) % 8 == from % 8
					same_rank = same_rank or m_from(o) / 8 == from / 8
			if ambiguous:
				if not same_file:
					s += square_name(from)[0]
				elif not same_rank:
					s += square_name(from)[1]
				else:
					s += square_name(from)
		elif capture:
			s = square_name(from)[0]
		if capture:
			s += "x"
		s += square_name(to)
		if m_promo(m):
			s += "=" + LETTERS[m_promo(m)]
	make(m)
	if in_check():
		s += "#" if legal_moves().is_empty() else "+"
	unmake()
	return s
