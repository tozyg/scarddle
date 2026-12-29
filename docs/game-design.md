# Game Design

Scrabble with playing cards: instead of words, players build poker hands on an endless board. One human plays against 1 to 3 AI players. 2D, top-down, pixel art.

**Status:** approved prototype with repeatable discards and greedy AI. The owner's rules are what the game must do. The interpretations fill gaps in them and are open to change after playtesting.

## Owner's rules

- Each player has their own 52-card deck.
- To decide who starts, everyone flips their top card and the highest wins. Players tied for highest flip again until one wins.
- Decks are then shuffled and everyone draws 7 cards. Turns go to the left from the starting player.
- The board is endless. Point multipliers grow from the center outward: every 3rd slot along the straight lines and every 2nd slot along the diagonals. The center is the free slot where the first hand is played.
- A multiplier only affects the card played on it, and only on that turn. Cards that build on it later do not get it again.
- On a turn, a player places up to 5 cards in one row or column to form poker hands. Except for the first hand, the play must connect to cards already on the board.
- Cards may not touch other cards unless they form a poker hand together.
- Cards score their value: 2 to 10, jack 11, queen 12, king 13, ace 14. Connected cards score too when the connection is a poker hand.
- After playing, a player draws back up to 7 while their deck lasts. Players may pass instead.
- Before playing or passing, a player can discard and draw replacements as many times as their own deck allows. Only playing or passing ends the turn.
- An empty deck stops refills and swaps. Players can still score with the cards in their hands.
- AI players aim for the most points available on the current turn and weigh the cost of each discard against future scoring opportunities.

### Controls and presentation

- Drag the board to pan and use the mouse wheel to zoom, both within limits. The view stops dead at its limits and never glides back.
- The player's hand is always fanned out near the bottom. Cards are dragged from it onto the board.
- While a card is dragged over the hand, the other cards leave a gap where it would land.
- Two small stacked buttons next to the play button sort the hand by rank or by suit, highest cards first.
- Right-clicking an unplayed card on the board returns it to the hand. Holding the right button and moving returns every one it touches.
- While dragging, the open slots light up, brightest near the mouse. Dropping anywhere invalid shoots the card back to the hand.
- The player's own cards are highlighted on the board.
- The play button ends the turn. An invalid hand shakes the screen and briefly shows "not a poker hand!".
- The pass button skips the turn and returns unplayed cards to the hand.
- Clicking a hand card selects it, and clicking it again deselects it. Selected cards sit higher. Dragging a card around the hand never changes that. Cards can be played whether selected or not, and a card that goes to the board is deselected.
- The discard button sits above the player's deck. It is gray until a card is selected, then red. Pointing at it outlines selected cards in red. Clicking it returns unplayed cards to the hand, discards the selection and draws replacements. The same hand stays active. With cards left to draw, clicking the gray button makes the hand bounce.
- Discarded cards go to a darkened pile: next to the player's deck, and on the far side of the hand from the deck for the others.
- Cards and piles have drop shadows, except cards on the board. Shadows fall on the board and never on other cards.
- Other players' scores are black text on a plate in their color.
- AI turns are automatic but paced with animation.
- The main menu's play button leads to a choice of 2, 3 or 4 players.

## Interpretations

| Question | What the prototype does |
|---|---|
| Which hands count? | Pair, two pair, three, four or five of a kind, straight, flush, full house, straight flush. Five of a kind is possible because every player has a full deck. |
| Kickers and high card? | Not allowed: every card in a line must be part of the hand. Otherwise nearly any cards could touch. |
| Card order? | Does not matter. An ace is high or low in a straight. |
| Longest line? | 5 touching cards, the size of a poker hand. |
| Which multipliers? | Each multiplier is worth 1 more than the last on its line, without a cap: x2, x3, x4 at 3, 6, 9 slots straight out, and at 2, 4, 6 slots diagonally. Every other slot is 1x. The gaps are `MULT_GAP_STRAIGHT` and `MULT_GAP_DIAGONAL` in `scr_rules`. |
| How many cards can be discarded? | Up to 5 per swap, limited by the cards left to draw. Replacement cards can be swapped again immediately. Trying to select too many shakes the discard button. With an empty deck, nothing can be selected. |
| Where do discards go? | Out of play for the rest of the match. A redeal does not bring them back. |
| When does the AI discard? | It swaps one card at a time and searches again after each draw. If stuck, it tries one swap while it can, then weighs further swaps against passing. With a weak play, it protects the cards needed for that play and considers swapping another card. |
| When does a multiplier count? | Only on the turn a card lands on it, as in Scrabble. It counts in both hands when a card completes two. |
| Does the type of hand matter? | No, only the sum of the cards. |
| When does the match end? | When all hands are empty, or when all decks are empty and everyone passes once with no legal play or twice in a row. |
| Nobody plays, but the decks still have cards? | A play or swap resets both pass streaks. If everyone passes once with no legal play or twice in a row, everyone shuffles their hand back into their own deck and draws again. If five redraws in a row give nobody a legal play, the match ends. `REDEAL_WHEN_STUCK` in `scr_match` controls this rule. |
| Nobody can open? | The hands are dealt again before the match starts. |
| Leaving a match? | Escape goes straight back to the main menu. There is no confirmation or visible button yet. |
| How does the AI choose a play? | It takes the highest immediate score, breaking ties in favor of playing fewer cards. |

### AI discard decisions

For a potential swap, the AI prefers to keep pairs, four or more cards of a suit, and high cards. It considers improving a one-card play below 20 points or a larger play below 40. It estimates the gain by trying up to 8 possible replacements from its remaining deck in rank and suit order, independent of the actual draw order. It tests every possibility when 8 or fewer cards remain.

The AI values a discarded card at roughly 20 future points and raises that cost as its deck runs low. When comparing plays it also accounts for the difference in cards spent. These estimates are tuned with `AI_CARD_COST` and `AI_DRAW_SAMPLES` in `scr_move_search`.

## On-screen text

Following the minimal-text rule in `CLAUDE.md`, the only text is:

- "not a poker hand!", which the owner asked for.
- The game's title, spelled on cards.
- Numbers: scores, points gained and slot multipliers. Exact values matter for decisions, and color alone cannot show them. Multiplier numbers hide when zoomed out.

Everything else is shown. The active hand glows. The play button pulses when the hand is valid, and when nothing can be played, the discard button does, or the pass button once the deck is empty. An opening hand that misses the free slot makes the star pulse. Deck height shows the cards left. The number of card backs in the menu shows the number of players.

## Code map

| Where | What |
|---|---|
| `scr_rules` | Cards, poker hands, the board, placement and scoring |
| `scr_match` | Players, turn order, dealing, discarding, passing, how a match ends |
| `scr_move_search` | Finds every legal play, spread over several frames, and picks what the AI discards |
| `scr_view` | Card movement, camera, seats and drawing helpers |
| `obj_game` | Runs a match on screen: input, pacing and animation |
| `obj_menu` | Main menu |
| `scr_dev_test`, `obj_dev_driver` | Automated tests, inactive in normal play |

`spr_cards` is one sheet with a row per suit (hearts, spades, diamonds, clubs) and a column per rank (2 to ace), with 2px around each card. It uses the four-color version of the art so suits are easy to tell apart.

`spr_slot`, `spr_pile`, `spr_pile_side` and `spr_pill` are nine-slice sprites, so the board and each pile are a single draw call. The project tool cannot set nine-slices, so `setup_nine_slices` in `scr_view` does it when the game starts. All text uses `fnt_game`.

## Automated tests

Set `SCARDDLE_TEST` before running the game. Result lines in the log start with `TEST`.

| Value | What it does |
|---|---|
| `rules` | Checks hands, placement, scoring, discarding and passing |
| `sim` | Plays AI matches for about 30 seconds, checks swaps and verifies each play against the highest score found |
| `ui` | Simulates mouse input, including repeated swaps followed by a play or pass, and saves screenshots to `%LOCALAPPDATA%\scarddle\shots<players>` |

To compare discard strategies, run `sim` twice with the same seed and player count. Set `SCARDDLE_COMPARE` to `baseline` for a table where everyone swaps only when stuck, then to `challenger` for a table where only seat 0 uses the current strategy. Leave it unset for normal simulations.

`SCARDDLE_PLAYERS` (2 to 4) and `SCARDDLE_SEED` are optional. For example, in PowerShell:

```
$env:SCARDDLE_TEST = "rules"; npx @gamemaker/gm-cli run; $env:SCARDDLE_TEST = ""
```
