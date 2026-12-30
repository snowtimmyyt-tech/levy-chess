# EVIL CHESS

An original horror chess game for Windows 10/11, made with Godot 4.3 and GDScript.

## Play
Download `build/EvilChess-windows.zip`, unzip it and run `EvilChess.exe`. Nothing to install.
The .exe is not code-signed, so Windows SmartScreen may warn: choose *More info → Run anyway*.

## Controls
| Where | Control |
|---|---|
| Board | Left-click a piece, then a square. Hold right button and drag to swing the camera. |
| Laser encounter | WASD, arrow keys or mouse |
| Anywhere in a match | Esc for the pause menu |

## What is in it
- Full chess rules: castling, en passant, promotion, checkmate, stalemate, threefold, fifty moves, insufficient material
- Nine original opponents, each with a playing style, three difficulties each: Mr. Gambit, Pudding, Frostbite,
  The Champion, Grandmaster, Nightmare, Watcher, Cat, Executioner
- Move grades from engine analysis, with opponent reactions
- Laser encounters with a different attack per opponent
- Modes: Story, Classic, Two Players, Survival, Boss Battles, Training, Puzzles
- A voice studio, achievements and unlockable boards and pieces
- A short bloody intro (click or press a key to skip it)
- Saved settings and statistics (`%APPDATA%\Godot\app_userdata\Evil Chess`)

### Laser encounter rules
| Mode | Trigger | If you lose all 3 lives |
|---|---|---|
| Classic | Your blunder, or your queen is taken | No more undo this match |
| Survival | Same as Classic | Run ends |
| Boss | After your 6th move, then on checking the boss or taking its queen | Match lost |
| Training, Puzzles, Two Players | Never | |

Story chapters follow the Classic rules, except the two boss chapters, which follow the Boss rules.

A blunder only starts an encounter about one time in three, at most twice a match, with 12 of your moves
between encounters (Boss Battles: 10). The queen trigger fires once per match.

## Gore and tantrums
Captures splash blood that stays on the board; the opponent's captures come with eye beams and a crushing
hand. In Settings you can set the amount (Off, Some, Lots, Everywhere, BLOODBATH) and colour, for all characters or for
each one. Custom characters can give a default with `"blood_color": "#2f8f12"`. Mr. Gambit has a small chance each turn, after move 5, of deleting the
board: the game ends and counts for nobody.

## Story, two players and rewards
**Story** is seven chapters against seven opponents, each with a short scene, ending with two boss fights
and an ending. Winning opens the next chapter. **Two Players** is for two people sharing one computer and
mouse; the board turns after each move (this can be switched off).

**Achievements** has ten goals. Four of them unlock a Gold board, a Void board, Obsidian pieces and Ghost
pieces in Settings → Style. Games with cheats do not count.

## Your own voices
**Voice Studio** on the main menu: pick a character, then **Record** (uses your microphone, up to 10 seconds)
or **File…** (WAV 8/16-bit, OGG or MP3) for any of its lines. Your sound replaces the computer voice for that
line. Files are kept in `%APPDATA%\Godot\app_userdata\Evil Chess\voices`. If recording saves nothing, allow
desktop apps to use the microphone in Windows Settings → Privacy → Microphone.

## Your own opponents
Make a `characters` folder next to `EvilChess.exe`, with one folder per opponent:

```
characters/
  my_rival/
    character.json
    idle.png          (required; .png or .webp, transparency kept)
    blink.png happy.png laugh.png angry.png shock.png lose.png   (optional)
    voice.ogg         (optional)
```

`character.json` uses the same fields as the built-in files in this repo's `characters/`.
`level` is 1 to 5 stars, `depth` 1 to 4 is how far it looks ahead, `noise` makes it weaker,
`attack` is one of grid, spiral, gaze, pounce, guillotine. Only use names and artwork you
created or have permission to use. Problems are listed on the opponent screen.
Survival and Boss Battles use the built-in opponents.

## Boss abilities (Nightmare and Executioner, Boss Battles only)
**All-queen transformation**, once per match, after about 7 full moves:
1. A warning appears. Give check within your next 2 moves and the charge breaks.
2. Otherwise every boss piece except the king really becomes a queen, in the rules engine.
3. After 3 boss moves the survivors turn back. A former pawn standing on an end rank stays a queen.

It waits a move if transforming would checkmate or stalemate you on the spot. It can put you in check.

**Laser attack:** a warning, then the dodge encounter (triggers in the table above).

**Cheating:** Mr. Gambit sometimes plays an illegal move (8% per turn) or moves twice (7%), at most three
cheats a match and not in his first three moves. A banner tells you, so it is not mistaken for a bug.
A cheat never touches your king or queen with an illegal move, and never mates you outright.
You cannot undo past a double move.

## Cheats and voices
Press **Cheats** during a game (or use Settings → Cheats): opponents lose their abilities and you get buttons:
illegal move, move twice, all queens, laser a piece, laser all, bomb (3x3), steal a piece,
raise the dead, pawn curse, crown a piece, clone a piece, meteor storm (4 random pieces), earthquake,
shove back, knight rise, swap places, great wall, delete board. They protest out loud. Those games are not saved.

**Voices** (Settings → General) reads character lines and warnings aloud using the voices installed in
Windows. Custom characters can set `speech_pitch` and `speech_rate`.

## Horror mode
Settings → Horror → Horror MODE: darker red fog, dimmer flickering lights, and every so often a heartbeat,
blackout, whisper or jumpscare while you think. Jumpscares can be turned off separately.
Other settings: board colour, camera view, piece speed, board letters, legal move dots, move grades, voice volume.

## Custom boards and pieces
**Settings → Style**
- Board: six colour sets, your own two colours, or your own picture (square pictures work best, rank 8 at the top).
- Pieces: Classic, Glass, Neon, Gold and silver, or your own colours.
- Your own shapes: choose a piece, then a PNG, JPG, WebP (transparent background) or `.glb` model. Pieces you
  do not replace keep the built-in shape.

Whole sets can also be dropped into `pieces/<set name>/` next to the .exe, with files named
`white_pawn.png`, `black_king.glb` and so on; board pictures go in `boards/`. Use only art you made or may use.

## About the reference recording
The development plan mentions a gameplay recording. It was not attached, so the layout follows the
plan's written description (dark interface, green-and-white board, portraits, laser encounter,
defeat screen). The dodge mechanic, its triggers, the modes and the characters are original design.
This game is not affiliated with Roblox or Levy Rozman.

## Build from source
1. Install [Godot 4.3](https://godotengine.org/download/archive/4.3-stable/) and its export templates.
2. `godot --headless --import`
3. `godot --headless --export-release "Windows Desktop" build/EvilChess.exe`

Sounds and the icon are generated by `python3 tools/make_assets.py` (needs numpy and Pillow).
Opponent portraits are drawn by `python3 tools/make_portraits.py`. 3D pieces are built in code (`scripts/view`).

## Layout
`scripts/chess` rules, AI, move grading · `scripts/core` settings, saves, audio, opponents, puzzles ·
`scripts/view` board, pieces, characters · `scripts/fx` lasers, horror effects · `scripts/ui` menus and match · `tests`

## Font
Headings and buttons use **Cinzel**, © The Cinzel Project Authors, under the SIL Open Font License 1.1
(`assets/fonts/Cinzel-LICENSE.txt`).
