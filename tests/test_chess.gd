extends SceneTree
var fails := 0

func check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		fails += 1

func perft(p: ChessPosition, d: int) -> int:
	var moves := p.legal_moves()
	if d == 1:
		return moves.size()
	var n := 0
	for m in moves:
		p.make(m)
		n += perft(p, d - 1)
		p.unmake()
	return n

func _init() -> void:
	var cases := [
		["start", ChessPosition.START_FEN, 4, 197281],
		["kiwipete", "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 3, 97862],
		["endgame/en passant", "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 4, 43238],
		["promotions", "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 3, 9467],
		["castling rights", "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", 3, 62379],
	]
	for c in cases:
		var p := ChessPosition.new(c[1])
		var before := p.fen()
		var n := perft(p, c[2])
		check("perft %s d%d = %d (got %d)" % [c[0], c[2], c[3], n], n == c[3])
		check("unmake restores %s" % c[0], p.fen() == before)
	check("insufficient K+B", ChessPosition.new("8/8/4k3/8/8/2B1K3/8/8 w - - 0 1").insufficient_material())
	check("sufficient K+R", not ChessPosition.new("8/8/4k3/8/8/2R1K3/8/8 w - - 0 1").insufficient_material())
	var chaos := ChessPosition.new()
	chaos.make_all_queens()
	var queen_count := 0
	var king_count := 0
	var other_count := 0
	for piece in chaos.board:
		if absi(piece) == ChessPosition.KING:
			king_count += 1
		elif absi(piece) == ChessPosition.QUEEN:
			queen_count += 1
		elif piece != 0:
			other_count += 1
	check("all-queens mode transforms every non-king piece", queen_count == 30 and king_count == 2 and other_count == 0)
	check("all-queens mode removes castling and en passant", chaos.castling == 0 and chaos.ep == -1)
	check("all-queens mode retains legal chess moves", not chaos.legal_moves().is_empty())
	var ai := ChessAI.new()
	var m := ChessPosition.new("6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1")
	var r := ai.choose(m, 3, 5000)
	check("AI finds mate in 1", m.san(r.move) == "Ra8#")
	var t := Time.get_ticks_msec()
	r = ai.choose(ChessPosition.new(), 4, 4000)
	print("start search depth %d nodes %d ms %d" % [r.depth, ai.nodes, Time.get_ticks_msec() - t])
	var q := ChessPosition.new("rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2")
	var blunder := q.legal_moves().filter(func(x): return q.san(x) == "Qg4")[0] as int
	q.make(blunder); q.unmake()
	var bad := q.legal_moves().filter(func(x): return q.san(x) == "Ke2")[0] as int
	var hang := q.legal_moves().filter(func(x): return q.san(x) == "Qh5")[0] as int
	print("Ke2 ", MoveEvaluator.analyse(q, bad, ai))
	print("Qh5 ", MoveEvaluator.analyse(q, hang, ai))
	var z := ChessPosition.new("rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2")
	z.set_fen("4k3/8/8/3r4/8/8/8/3QK3 w - - 0 1")
	var give := z.legal_moves().filter(func(x): return z.san(x) == "Qd4")[0] as int
	var res := MoveEvaluator.analyse(z, give, ai)
	check("hanging the queen is a blunder", res.grade == "Blunder" and res.hanging >= 800)
	for pz in Puzzles.LIST:
		var pp := ChessPosition.new(pz.fen)
		var shorter: bool = pz.mate > 1 and Puzzles.can_mate(pp, pz.mate - 1)
		check("puzzle '%s' is mate in %d" % [pz.name, pz.mate], Puzzles.can_mate(pp, pz.mate) and not shorter)
	print("failures: ", fails)
	quit(1 if fails else 0)
