# Testing report (29 December 2026)

Run on Linux with Godot 4.3 and software rendering.

```
godot --headless -s tests/test_chess.gd          # 20 checks, 0 failures
godot -s tests/test_game.gd -- shots=some/dir    # 195 checks, 0 failures (needs a display)
```

| Item | Result | How |
|---|---|---|
| Legal moves | Pass | Move counts match published perft values in 5 positions |
| AI | Pass | Finds mate in 1; two self-play games, every move legal |
| Move grading | Pass | A queen given away is graded Blunder |
| Puzzles | Pass | All 6 verified as forced mates and solved through the game |
| Menus, opponent selection, board | Pass | Button handlers triggered; screenshots inspected |
| Making moves, undo, promotion, hint | Pass | Driven through the board's click signal |
| Laser encounters | Pass | All 5 patterns can hit an idle player and were survived by a dodging bot |
| Victory, defeat, rematch | Pass | Real checkmates played |
| Challenge buttons | Pass | Each card loads its opponent into a match |
| PNG/WebP character import | Pass | A temporary custom character was loaded, played and removed |
| All-queen transformation | Pass | Warning, real piece types, revert and break-by-check, for both bosses |
| Blood, hand capture, board deletion | Pass | Stains appear; amount and colour work per character and are saved; a deleted game is not recorded |
| Mr. Gambit cheating | Pass | Illegal and double moves forced on; his king stays safe, undo is blocked past a double |
| Cheat mode | Pass | Player abilities work, opponents protest and lose theirs, games are not recorded |
| In-game cheats button, Laser all, horror mode, new settings | Pass | Each cheat button present; every settings tab fits at 1600x900 |
| Custom boards and pieces | Pass | Colours, board picture, piece picture and `.glb` model imported and used in a game. The file-chooser window itself was not clicked |
| Voices | Partly | The right text is sent to speech; no audio was heard, as there are no system voices here |
| Stronger AI | Pass | 9 of 12 points against the previous engine at 0.35 s a move; reached depth 6 against 4 in 3 s on one position |
| Story mode | Pass | Chapter locks, a chapter won, next chapter opened, boss rules, ending screen. Not all seven were played through |
| Two players | Pass | Turns, board flip, one-move undo, checkmate, not recorded |
| Achievements and unlocks | Pass | Earned, saved, locked rewards greyed out, all four rewards shown on a board |
| Voice Studio | Partly | A generated take and a WAV file were saved, played and deleted. Recording from a real microphone, OGG and MP3 were not tried |
| Settings and progress saving | Pass | Written and read back |
| Exported game data | Pass | The .exe's embedded pack loaded and ran under Linux Godot without script errors |

## Not tested
- No human has played it: balance, difficulty feel and laser fairness need your judgement.
- Sound was generated but not listened to.
- Real GPU, fullscreen, resolution changes, VSync and frame rate.
- Actual mouse and keyboard input (tests call the handlers directly).
- The .exe could not be run here (Wine fails to start). `.github/workflows/windows-smoke.yml`
  launches it headless on a Windows runner and **passed** on 29 December 2026 (startup and clean exit only,
  not graphics or sound). Its log shows `Parameter "m" is null` lines, which headless Godot also prints locally
  because it has no renderer.

- Whether the all-queen phase is fair to play against: it has only been checked for correct rules.

## Known limitations
- The engine is modest (a few plies plus captures). Grades are estimates and can disagree with strong
  engines. The 12-game match is a small sample, and nobody has measured it against a rated opponent.
- "Hanging piece" and "Brilliant" detection use simple exchange counting.
- Opponents are flat 2D portraits with expressions; pieces are stylised models built from simple shapes.
- The .exe has the default Godot file icon and is unsigned.
