

// Runs a match on screen: input, pacing and animation. The rules live in scr_rules and scr_match.

/// What the match is waiting for
enum PHASE { INTRO, HUMAN, AI, BUSY, OVER }

match = new Match(global.player_count);
human = match.players[0];
seats = get_seats(match.player_count);
board_camera = new BoardCamera();
phase = PHASE.INTRO;
elapsed = 0;
board_camera.goal_y = -CARD_H*1.5;
board_camera.world_y = board_camera.goal_y;

events = [];                // delayed calls: { time, run, data }
search = undefined;         // legal plays for the player whose turn it is
ai_decision = undefined;
think_time = 0;
active_player = -1;         // whose hand glows
flipped = [];               // cards turned over to see who starts: { card, round, home, lost }
shown_points = array_create(match.player_count, 0);
point_pops = array_create(match.player_count, 0);

pending = [];               // the player's cards on the board that are not played yet
pending_result = undefined;
arriving = [];              // an AI's cards on their way to the board
drag_card = undefined;
drag_is_click = false;      // a hand card was pressed but the mouse has not really moved yet
drag_at = -1;               // the spot in the hand kept free for the dragged card, -1 while it is away
hand_top = HAND_TOP;        // reaches higher while a card grabbed by its raised top edge is still in the hand
drag_px = 0;
drag_py = 0;
open_slots = [];
collecting = false;         // hands are flying back to the decks
panning = false;
sweeping = false;           // the right button is held and picks unplayed cards back up
last_px = 0;
last_py = 0;
hover_card = undefined;

selected = [];              // hand cards clicked by the player, for the discard button
leaving = [];               // cards on their way to a discard pile

last_play = [];             // the newest cards on the board, rimmed in their owner's color
wrong_cards = [];
wrong_time = 0;
shake = 0;
message_time = 0;
center_time = 0;            // the free slot is calling for attention
tally = undefined;          // points being counted up on the board
skip_signs = array_create(match.player_count, 0);

// The two sort buttons are stacked to be exactly as tall as the big ones beside them
rank_button = new Button(VIEW_W - 226, VIEW_H - 91, ICON.RANK, #4d7fc4, 38, 2);
suit_button = new Button(VIEW_W - 226, VIEW_H - 45, ICON.SUIT, #4d7fc4, 38, 2);
play_button = new Button(VIEW_W - 154, VIEW_H - 68, ICON.CHECK, #3fae6a);
pass_button = new Button(VIEW_W - 60,  VIEW_H - 68, ICON.SKIP, #c2683f);
discard_button = new Button(seats[0].deck_x, VIEW_H - 224, ICON.DISCARD, #d8404a, 72);
discard_button.off_color = #59605d;
table_buttons = [rank_button, suit_button, discard_button, play_button, pass_button];
again_button = new Button(VIEW_W / 2 - 70, 660, ICON.AGAIN, #3fae6a, 96, 4);
home_button = new Button(VIEW_W / 2 + 70, 660, ICON.HOME, #4d7fc4, 96, 4);

/// Calls a function later. Data is passed along because GML functions cannot capture locals.
after = function(_delay, _run, _data = undefined)
{
    array_push(events, { time : elapsed + _delay, run : _run, data : _data });
};

/// Where the top card of a player's deck is
get_deck_top = function(_player)
{
    return get_pile_target(seats[_player], _player == 0, false, array_length(match.players[_player].deck));
};

/// Discards that have landed. The ones still flying there are not part of the pile yet.
get_discard_count = function(_player)
{
    var _count = array_length(match.players[_player].discards);
    for (var _i = 0; _i < array_length(leaving); _i++) _count -= leaving[_i].owner == _player;
    return _count;
};

get_discard_top = function(_player)
{
    return get_pile_target(seats[_player], _player == 0, true, get_discard_count(_player));
};

/// Flies newly drawn cards from the top of the deck into the hand.
animate_draw = function(_player, _cards, _delay)
{
    for (var _i = 0; _i < array_length(_cards); _i++)
    {
        _cards[_i].pose.set(get_deck_top(_player));
        _cards[_i].pose.fly(0.35, _delay + _i * 0.1);
    }
};

// ---------------------------------------------------------------- who goes first

flip_round = function(_data)
{
    var _flip = match.flip_for_first(_data.contenders);
    for (var _i = 0; _i < array_length(_flip.cards); _i++)
    {
        var _card = _flip.cards[_i];
        var _seat = _data.contenders[_i];
        _card.pose.set(get_deck_top(_seat));
        _card.pose.fly(0.5, _i * 0.12);
        array_push(flipped, {
            card : _card, round : _data.round, home : false,
            lost : array_get_index(_flip.winners, _seat) < 0, judged : false
        });
    }
    after(1.3, judge_flips, { winners : _flip.winners, round : _data.round });
};

judge_flips = function(_data)
{
    for (var _i = 0; _i < array_length(flipped); _i++)
    {
        var _flip = flipped[_i];
        if (_flip.round != _data.round) continue;
        _flip.judged = true;
        if (!_flip.lost) _flip.card.pose.pop = 1;
    }
    if (array_length(_data.winners) > 1)
    {
        after(0.6, flip_round, { contenders : _data.winners, round : _data.round + 1 });
        return;
    }
    active_player = _data.winners[0];
    after(1.1, collect_flips, _data.winners[0]);
};

collect_flips = function(_first)
{
    for (var _i = 0; _i < array_length(flipped); _i++)
    {
        flipped[_i].home = true;
        flipped[_i].card.pose.fly(0.4);
    }
    after(0.5, deal_hands, _first);
};

deal_hands = function(_first)
{
    flipped = [];
    match.deal(_first);
    after(deal_animation(_first), begin_turn);
};

/// Flies every hand card out of its deck, one at a time around the table. Returns how long it takes.
deal_animation = function(_first)
{
    var _order = 0;
    for (var _i = 0; _i < HAND_SIZE; _i++)
    {
        for (var _j = 0; _j < match.player_count; _j++)
        {
            var _player = (_first + _j) mod match.player_count;
            if (_i >= array_length(match.players[_player].hand)) continue;
            var _card = match.players[_player].hand[_i];
            _card.pose.set(get_deck_top(_player));
            _card.pose.fly(0.35, _order * 0.05);
            _order++;
        }
    }
    return _order * 0.05 + 0.5;
};

// ---------------------------------------------------------------- turns

begin_turn = function(_data = undefined)
{
    if (match.is_over)
    {
        phase = PHASE.OVER;
        active_player = -1;
        after(0.8, function() { over_time = elapsed; });
        return;
    }
    resume_turn();
};

/// A swap changes the available plays, even though the same player is still up.
resume_turn = function(_data = undefined)
{
    var _player = match.current();
    active_player = _player.index;
    search = new MoveSearch(match.board, _player.hand);
    ai_decision = undefined;
    think_time = 0;
    phase = (_player.is_human && array_length(_player.hand) > 0) ? PHASE.HUMAN : PHASE.AI;
    refresh_open_slots();
};

/// Skips the current player's turn.
do_pass = function()
{
    skip_signs[match.turn] = 1;
    match.pass(!search.finish().has_moves());
    phase = PHASE.BUSY;
    after(0.9, match.needs_redeal ? collect_hands : begin_turn);
};

/// Keep the active hand lit while the replacements arrive.
do_discard = function(_cards)
{
    var _player = match.turn;
    phase = PHASE.BUSY;
    for (var _i = 0; _i < array_length(_cards); _i++)
    {
        _cards[_i].pose.fly(0.4, _i * 0.08);
        array_push(leaving, _cards[_i]);
    }
    var _time = 0.6 + array_length(_cards) * 0.08;
    var _drawn = match.discard(_cards);
    animate_draw(_player, _drawn, _time);
    after(_time + array_length(_drawn) * 0.1 + 0.3, resume_turn);
};

/// Nobody can play: every hand goes back to its deck, and new ones are dealt.
collect_hands = function(_data = undefined)
{
    active_player = -1;
    collecting = true;
    selected = [];
    drag_card = undefined;
    for (var _i = 0; _i < match.player_count; _i++)
    {
        var _hand = match.players[_i].hand;
        for (var _j = 0; _j < array_length(_hand); _j++) _hand[_j].pose.fly(0.35, _j * 0.04);
    }
    after(0.8, function()
    {
        collecting = false;
        match.redeal();
        after(match.is_over ? 0.5 : deal_animation(match.turn), begin_turn);
    });
};

/// Flies an AI's chosen cards onto the board, then scores them.
play_move = function(_move)
{
    var _player = match.current();
    phase = PHASE.BUSY;
    for (var _i = 0; _i < array_length(_move.cards); _i++)
    {
        var _card = _move.cards[_i];
        _player.remove_from_hand(_card);
        match.board.put(_card, _move.slots[_i].col, _move.slots[_i].row);
        _card.pose.fly(0.45, 0.25 + _i * 0.18);
    }
    arriving = _move.cards;
    if (!panning) board_camera.show_cards(_move.cards);
    after(0.85 + array_length(_move.cards) * 0.18, resolve_play, _move.cards);
};

/// Counts up a valid play, hands out the points and draws new cards.
resolve_play = function(_cards)
{
    phase = PHASE.BUSY;
    var _player = match.current();
    var _result = match.board.evaluate(_cards);
    last_play = _cards;
    arriving = [];
    tally = { points : 0, cx : 0, cy : 0, color : player_color(_player.index), size : 0 };

    // Card points are read before the cards lock in, while their multipliers still count
    var _time = 0;
    for (var _i = 0; _i < array_length(_result.runs); _i++)
    {
        var _run = _result.runs[_i].cards;
        for (var _j = 0; _j < array_length(_run); _j++)
        {
            after(_time, count_card, { card : _run[_j], points : match.board.card_points(_run[_j]) });
            _time += 0.11;
        }
        _time += 0.15;
    }
    after(_time + 0.35, collect_tally, _player.index);
    _time += 0.8;

    var _drawn = match.commit(_cards, _result);
    animate_draw(_player.index, _drawn, _time);
    // The deck may now be too small to replace every selected card
    while (array_length(selected) > human.get_discard_limit()) array_pop(selected);
    // The next player starts while these cards are still being dealt
    after(_time + 0.1, begin_turn);
};

count_card = function(_data)
{
    _data.card.pose.pop = 1;
    tally.points += _data.points;
    tally.size = 1.4;
    tally.cx = _data.card.pose.cx;
    tally.cy = _data.card.pose.cy - (CARD_H / 2) * board_camera.zoom - 22;
};

collect_tally = function(_player)
{
    tally = undefined;
    shown_points[_player] = match.players[_player].points;
    point_pops[_player] = 1;
};

// ---------------------------------------------------------------- the player's cards

refresh_open_slots = function()
{
    var _can_place = phase == PHASE.HUMAN && drag_card != undefined;
    open_slots = _can_place ? match.board.get_open_slots(pending) : [];
};

judge_pending = function()
{
    pending_result = array_length(pending) > 0 ? match.board.evaluate(pending) : undefined;
};

/// Takes an unplayed card off the board and puts it back in the hand.
unplace = function(_card)
{
    match.board.take(_card);
    array_delete(pending, array_get_index(pending, _card), 1);
    array_push(human.hand, _card);
    judge_pending();
    refresh_open_slots();
};

/// Sends every unplayed card back to the hand.
unplace_all = function()
{
    while (array_length(pending) > 0)
    {
        var _card = pending[array_length(pending) - 1];
        unplace(_card);
        _card.pose.fly(0.3);
    }
};

/// Sends back the unplayed cards touched by a stroke of the mouse, however fast it moved.
sweep_cards = function(_from_x, _from_y, _to_x, _to_y)
{
    var _steps = ceil(point_distance(_from_x, _from_y, _to_x, _to_y) / 8);
    for (var _i = 0; _i <= _steps; _i++)
    {
        var _t = (_steps == 0) ? 1 : _i / _steps;
        for (var _j = array_length(pending) - 1; _j >= 0; _j--)
        {
            var _card = pending[_j];
            if (!_card.pose.contains(lerp(_from_x, _to_x, _t), lerp(_from_y, _to_y, _t))) continue;
            unplace(_card);
            _card.pose.slide(0.3);
        }
    }
};

/// Selects a hand card, or deselects it again. The discard button shakes when no more can be discarded.
toggle_selected = function(_card)
{
    var _at = array_get_index(selected, _card);
    if (_at >= 0) array_delete(selected, _at, 1);
    else if (array_length(selected) < human.get_discard_limit()) array_push(selected, _card);
    else discard_button.nudge = 1;
};

sort_hand = function(_by_suit)
{
    array_sort(human.hand, _by_suit
        ? function(_a, _b) { return _b.face - _a.face; }
        : function(_a, _b) { return (_b.rank - _a.rank) * 4 + _b.suit - _a.suit; });
};

start_drag = function(_card, _px, _py)
{
    drag_is_click = !_card.pending;
    hand_top = _card.pending ? HAND_TOP : min(HAND_TOP, _py - 20);
    drag_px = _px;
    drag_py = _py;
    if (_card.pending) unplace(_card);
    drag_card = _card;
    _card.pose.progress = 1;
    refresh_open_slots();
};

/// Whether a point is on the player's fanned hand, rather than on the board beside it
is_over_hand = function(_px, _py)
{
    var _count = array_length(human.hand);
    var _half_width = max(160, abs(get_fan_target(seats[0], true, 0, _count).cx - seats[0].fan_x) + CARD_W + 12);
    return _py > hand_top && abs(_px - seats[0].fan_x) < _half_width;
};

/// The spot in the hand closest to the mouse
get_hand_spot = function(_px)
{
    var _count = array_length(human.hand);
    var _best = 0;
    for (var _i = 1; _i < _count; _i++)
    {
        var _is_closer = abs(get_fan_target(seats[0], true, _i, _count).cx - _px)
            < abs(get_fan_target(seats[0], true, _best, _count).cx - _px);
        if (_is_closer) _best = _i;
    }
    return _best;
};

/// Whether a slot is hidden behind the hand, a button or one of the player's piles. Such slots neither
/// light up nor take cards, so a card can never disappear behind them when it is dropped.
is_slot_covered = function(_slot)
{
    var _px = board_camera.to_screen_x(_slot.col);
    var _py = board_camera.to_screen_y(_slot.row);
    var _center = { px : _px, py : _py };
    if (is_over_hand(_px, _py)) return true;
    // Selected cards reach above the rest of the hand
    for (var _i = 0; _i < array_length(selected); _i++)
    {
        if (selected[_i] != drag_card && selected[_i].pose.contains(_px, _py)) return true;
    }
    for (var _i = 0; _i < array_length(table_buttons); _i++) if (table_buttons[_i].is_over(_center)) return true;

    var _piles = [get_deck_top(0)];
    if (get_discard_count(0) > 0) array_push(_piles, get_discard_top(0));
    for (var _i = 0; _i < array_length(_piles); _i++)
    {
        // Everything from the top of the raised card down to the edge of the screen
        var _pile = _piles[_i];
        if (abs(_px - _pile.cx) < CARD_W / 2 * _pile.size && _py > _pile.cy - CARD_H / 2 * _pile.size) return true;
    }
    return false;
};

/// The open slot under or right next to the mouse, if any
get_drop_slot = function(_px, _py)
{
    if (drag_is_click || is_over_hand(_px, _py)) return undefined;
    var _best = undefined;
    var _best_distance = 58;
    for (var _i = 0; _i < array_length(open_slots); _i++)
    {
        var _dx = (board_camera.to_col(_px) - open_slots[_i].col) * CELL_W;
        var _dy = (board_camera.to_row(_py) - open_slots[_i].row) * CELL_H;
        var _distance = point_distance(0, 0, _dx, _dy);
        if (_distance < _best_distance && !is_slot_covered(open_slots[_i]))
        {
            _best = open_slots[_i];
            _best_distance = _distance;
        }
    }
    return _best;
};

end_drag = function(_px, _py)
{
    var _card = drag_card;
    var _slot = get_drop_slot(_px, _py);
    if (_slot != undefined)
    {
        human.remove_from_hand(_card);
        match.board.put(_card, _slot.col, _slot.row);
        array_push(pending, _card);
        if (array_contains(selected, _card)) toggle_selected(_card);
        _card.pose.slide(0.12);
        judge_pending();
    }
    else
    {
        // Dropped on the hand: tuck it in at that spot. Anywhere else: shoot back.
        if (drag_is_click)
        {
            toggle_selected(_card);
            hover_card = _card;     // the mouse is still on it, so it does not dip for a moment
        }
        else if (is_over_hand(_px, _py))
        {
            var _at = get_hand_spot(_px);
            human.remove_from_hand(_card);
            array_insert(human.hand, _at, _card);
        }
        if (!drag_is_click) _card.pose.slide(0.22);
    }
    drag_card = undefined;
    hand_top = HAND_TOP;
    refresh_open_slots();
};

press_play = function()
{
    if (array_length(pending) == 0)
    {
        play_button.nudge = 1;
        return;
    }
    if (!pending_result.valid)
    {
        shake = 1;
        if (pending_result.misses_center)
        {
            center_time = 1.4;
            return;
        }
        message_time = 1.4;
        wrong_cards = pending_result.wrong;
        wrong_time = 1;
        return;
    }
    var _cards = pending;
    pending = [];
    pending_result = undefined;
    resolve_play(_cards);
};

/// Return unplayed cards before swapping the selection.
press_discard = function()
{
    var _cards = selected;
    selected = [];
    do_discard(_cards);
};

press_pass = function()
{
    unplace_all();
    do_pass();
};

over_time = -1;             // when the final standings appeared
after(0.4, flip_round, { contenders : array_create_ext(match.player_count, function(_i) { return _i; }), round : 0 });
