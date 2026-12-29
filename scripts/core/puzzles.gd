class_name Puzzles
extends RefCounted
## Forced-mate puzzles. Any move that keeps the forced mate is accepted.

const LIST := [
	{"name": "The Back Door", "mate": 1, "fen": "6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1", "hint": "His own pawns are a prison."},
	{"name": "Scholar's Grave", "mate": 1, "fen": "r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4", "hint": "The weakest square on the board."},
	{"name": "Fool's Night", "mate": 1, "fen": "rnbqkbnr/pppp1ppp/8/4p3/6P1/5P2/PPPPP2P/RNBQKBNR b KQkq - 0 2", "hint": "You play black. Find the diagonal."},
	{"name": "Buried Alive", "mate": 1, "fen": "6rk/6pp/8/6N1/8/8/8/6K1 w - - 0 1", "hint": "He cannot move at all."},
	{"name": "The Last Sentry", "mate": 2, "fen": "3r2k1/5ppp/8/8/8/8/4RPPP/4R1K1 w - - 0 1", "hint": "Two rooks, one file."},
	{"name": "The Offering", "mate": 2, "fen": "5r1k/6pp/7N/8/2Q5/8/6PP/6K1 w - - 0 1", "hint": "Give away your most precious piece."},
]


## True if the side to move can force mate within n of its own moves.
static func can_mate(p: ChessPosition, n: int) -> bool:
	for m in p.legal_moves():
		if move_mates(p, m, n):
			return true
	return false


static func move_mates(p: ChessPosition, m: int, n: int) -> bool:
	p.make(m)
	var replies := p.legal_moves()
	var good := false
	if replies.is_empty():
		good = p.in_check()
	elif n > 1:
		good = true
		for r in replies:
			p.make(r)
			var still := can_mate(p, n - 1)
			p.unmake()
			if not still:
				good = false
				break
	p.unmake()
	return good
