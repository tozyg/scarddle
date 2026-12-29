# Game Design

Scrabble with playing cards: instead of words, players build poker hands on an endless board. One human plays against 1 to 3 AI players. 2D, top-down, pixel art.

**Status:** prototype, approved after three playtest rounds. The owner's rules are what the game must do. The interpretations fill gaps in them and are open to change after playtesting.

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
- Instead of playing, a player may discard up to 5 cards and draw that many. This ends their turn. AI players do it too, when it is their best option.
- The match ends when all decks have run out or nobody can play any more.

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
- The discard button sits above the player's deck. It is gray until a card is selected, then red. Clicking it returns any unplayed cards from the board to the hand, discards the selected ones and ends the turn. Pointing at it turns the outline of the selected cards red. Clicking it while it is gray makes the hand cards bounce, to show what to select.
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
| How many cards can be discarded? | Up to 5, but never more than the deck can replace. Trying to select more shakes the discard button. With an empty deck, nothing can be selected. |
| Where do discards go? | Out of play for the rest of the match. A redeal does not bring them back. |
| When does the AI discard? | Only when it has nothing to play. That makes it rare, about once per match. Discarding instead of a weak play was tested in simulated matches: with a limit of 12, 20 or 30 points it made no clear difference, and with 40 it lost points. It keeps pairs, four or more cards of a suit and high cards. |
| When does a multiplier count? | Only on the turn a card lands on it, as in Scrabble. It counts in both hands when a card completes two. |
| Does the type of hand matter? | No, only the sum of the cards. |
| When does the match end? | When the decks are empty and either nobody has a legal play or everyone passes twice in a row. Players keep playing their hands after their decks run out. |
| Nobody plays, but the decks still have cards? | **Added rule:** when everyone is stuck, or everyone passes twice in a row, everyone shuffles their hand back into their deck and draws a new one. Now that stuck players can discard, this only happens when the player passes instead. If five redraws in a row give nobody a legal play, the match ends. Without it, 22 of 71 simulated two-player matches ended within a few turns. `REDEAL_WHEN_STUCK` in `scr_match` turns it off. |
| Nobody can open? | The hands are dealt again before the match starts. |
| Leaving a match? | Escape goes straight back to the main menu. There is no confirmation or visible button yet. |
| How good is the AI? | It knows every legal play and picks at random among those worth at least 60% of the best (`AI_MIN_QUALITY`). |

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
| `sim` | Plays AI matches for 30 seconds and audits every turn |
| `ui` | Plays through the real mouse input and saves screenshots to `%LOCALAPPDATA%\scarddle\shots<players>` |

`SCARDDLE_PLAYERS` (2 to 4) and `SCARDDLE_SEED` are optional. For example, in PowerShell:

```
$env:SCARDDLE_TEST = "rules"; npx @gamemaker/gm-cli run; $env:SCARDDLE_TEST = ""
```
