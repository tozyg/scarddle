// The test driver accelerates both clocks. In normal play global.time_scale is 1.
var _frame_dt = min(delta_time / 1000000, 0.05) * global.time_scale;
var _dt = animation_seconds(_frame_dt);
var _input_dt = interaction_seconds(_frame_dt);
var _pointer = read_pointer();
elapsed += _dt;

if (keyboard_check_pressed(vk_escape))
{
    room_goto(rm_menu);
    exit;
}

// Delayed calls, oldest first. They may add new ones.
while (true)
{
    var _next = -1;
    for (var _i = 0; _i < array_length(events); _i++)
    {
        if (events[_i].time <= elapsed && (_next < 0 || events[_i].time < events[_next].time)) _next = _i;
    }
    if (_next < 0) break;
    var _event = events[_next];
    array_delete(events, _next, 1);
    _event.run(_event.data);
}

// Turns
if (phase == PHASE.AI)
{
    think_time += _dt;
    if (ai_decision == undefined)
    {
        if (search.step(6000)) ai_decision = new AiDecision(search, match.current(), match.swapped_this_turn);
    }
    else if (ai_decision.step(6000) && think_time > 0.6)
    {
        if (ai_decision.discard_card != undefined) do_discard([ai_decision.discard_card]);
        else if (ai_decision.move != undefined) play_move(ai_decision.move);
        else do_pass();
    }
}
else if (phase == PHASE.HUMAN) search.step(3000);

// Buttons
var _my_turn = phase == PHASE.HUMAN;
var _taken = false;         // whether a click already did something
var _can_hold = phase != PHASE.INTRO && phase != PHASE.OVER && !collecting;
var _can_discard = _my_turn && human.get_discard_limit() > 0;
play_button.enabled = _my_turn && array_length(pending) > 0;
pass_button.enabled = _my_turn;
discard_button.enabled = _my_turn && array_length(selected) > 0;
rank_button.enabled = _can_hold;
suit_button.enabled = _can_hold;
var _is_good = _my_turn && pending_result != undefined && pending_result.valid;
var _is_stuck = _my_turn && search.is_done() && !search.has_moves();
var _glow = 0.5 + 0.5 * dsin(elapsed * 360);
play_button.glow = _is_good ? _glow : 0;
discard_button.glow = (_is_stuck && _can_discard) ? _glow : 0;
pass_button.glow = (_is_stuck && !_can_discard) ? _glow : 0;

if (phase == PHASE.OVER)
{
    if (over_time >= 0)
    {
        if (again_button.update(_pointer, _input_dt)) room_restart();
        if (home_button.update(_pointer, _input_dt)) room_goto(rm_menu);
        _taken = true;
    }
}
else
{
    if (drag_card == undefined && !panning)
    {
        var _clicked = undefined;
        for (var _i = 0; _i < array_length(table_buttons); _i++)
        {
            if (table_buttons[_i].update(_pointer, _input_dt)) _clicked = table_buttons[_i];
        }
        if (_clicked == play_button) press_play();
        else if (_clicked == pass_button) press_pass();
        else if (_clicked == discard_button) press_discard();
        else if (_clicked == rank_button) sort_hand(false);
        else if (_clicked == suit_button) sort_hand(true);

        // Nothing selected to discard yet: the cards bounce to show what to click
        if (_pointer.pressed && _can_discard && !discard_button.enabled && discard_button.is_over(_pointer))
        {
            for (var _i = 0; _i < array_length(human.hand); _i++) human.hand[_i].pose.pop = 0.6;
        }
    }
    else discard_button.hover = 0;
    for (var _i = 0; _i < array_length(table_buttons); _i++)
    {
        if (_pointer.pressed && table_buttons[_i].is_over(_pointer)) _taken = true;
    }
}

// The right button sends unplayed cards back to the hand, one click or one long stroke at a time
if (_pointer.right && phase == PHASE.HUMAN)
{
    sweep_cards(sweeping ? last_px : _pointer.px, sweeping ? last_py : _pointer.py, _pointer.px, _pointer.py);
}
sweeping = _pointer.right;

// Card under the mouse: the top one in the hand, else an unplayed one on the board
hover_card = undefined;
if (_can_hold && drag_card == undefined && !panning)
{
    for (var _i = array_length(human.hand) - 1; _i >= 0 && hover_card == undefined; _i--)
    {
        var _card = human.hand[_i];
        if (_card.pose.is_flying()) continue;
        // A raised card still counts as hovered along the strip it left behind
        if (_card.pose.contains(_pointer.px, _pointer.py)
            || _card.pose.contains(_pointer.px, _pointer.py - _card.pose.lift)) hover_card = _card;
    }
    if (hover_card == undefined && _my_turn)
    {
        for (var _i = 0; _i < array_length(pending); _i++)
        {
            if (pending[_i].pose.contains(_pointer.px, _pointer.py)) hover_card = pending[_i];
        }
    }
}

// Drag a card, or drag the board
if (_pointer.pressed && !_taken && drag_card == undefined)
{
    if (hover_card != undefined) start_drag(hover_card, _pointer.px, _pointer.py);
    else panning = true;
}
if (panning)
{
    if (_pointer.held && !_pointer.pressed) board_camera.pan(_pointer.px - last_px, _pointer.py - last_py);
    if (!_pointer.held) panning = false;
}
if (drag_is_click && point_distance(drag_px, drag_py, _pointer.px, _pointer.py) > 12) drag_is_click = false;
if (drag_card != undefined && !_pointer.held) end_drag(_pointer.px, _pointer.py);

// The hand keeps a gap where the dragged card would land
drag_at = -1;
if (drag_card != undefined)
{
    if (drag_is_click) drag_at = array_get_index(human.hand, drag_card);
    else if (is_over_hand(_pointer.px, _pointer.py)) drag_at = get_hand_spot(_pointer.px);
    else hand_top = HAND_TOP;
}
last_px = _pointer.px;
last_py = _pointer.py;

if (_pointer.wheel != 0) board_camera.zoom_by(_pointer.wheel, _pointer.px, _pointer.py);
board_camera.update(_dt, _input_dt, match.board);

// Move every card toward where it belongs
for (var _i = 0; _i < array_length(flipped); _i++)
{
    var _flip = flipped[_i];
    var _seat = seats[_flip.card.owner];
    var _target = get_deck_top(_flip.card.owner);
    if (!_flip.home)
    {
        _target = {
            cx : _seat.flip_x + _flip.round * 40, cy : _seat.flip_y,
            angle : 0, size : (_flip.judged && !_flip.lost) ? 1.8 : 1.5, reveal : 1
        };
    }
    _flip.card.pose.follow(_target, _dt, false);
}

for (var _i = 0; _i < match.player_count; _i++)
{
    var _hand = match.players[_i].hand;
    var _count = array_length(_hand) - (_i == 0 && drag_card != undefined && drag_at < 0);
    var _at = 0;
    for (var _j = 0; _j < array_length(_hand); _j++)
    {
        var _card = _hand[_j];
        if (_card == drag_card && !drag_is_click)
        {
            _card.pose.follow({ cx : _pointer.px, cy : _pointer.py, angle : 0, size : max(1, board_camera.zoom) * 1.1, reveal : 1 }, _input_dt * 2, false);
            continue;
        }
        if (_i == 0 && _at == drag_at && !drag_is_click) _at++;
        var _target = collecting ? get_deck_top(_i) : get_fan_target(seats[_i], _i == 0, _at, _count);
        // Selected cards sit higher than the rest, even while the mouse is on another one
        var _is_hovered = _card == hover_card || _card == drag_card;
        var _rest_y = _target.cy;
        if (array_contains(selected, _card)) _target.cy -= 28;
        if (_is_hovered)
        {
            _target.cy -= 14;
            _target.angle = 0;
        }
        // Dealing and collecting use the match clock, even for the human hand.
        var _by_hand = _i == 0 && (_card.pose.manual_flight || !_card.pose.is_flying());
        _card.pose.follow(_target, _by_hand ? _input_dt : _dt, false);
        _card.pose.lift = max(0, _rest_y - _card.pose.cy);
        _at++;
    }
}

for (var _i = array_length(leaving) - 1; _i >= 0; _i--)
{
    var _card = leaving[_i];
    _card.pose.follow(get_discard_top(_card.owner), _dt, false);
    if (!_card.pose.is_flying()) array_delete(leaving, _i, 1);
}

for (var _i = 0; _i < 2; _i++)
{
    // Locked cards, then ones placed but not scored yet
    var _cards = (_i == 0) ? match.board.placed : array_concat(pending, arriving);
    for (var _j = 0; _j < array_length(_cards); _j++)
    {
        var _card = _cards[_j];
        _card.pose.follow({
            cx : board_camera.to_screen_x(_card.col), cy : board_camera.to_screen_y(_card.row),
            angle : 0, size : board_camera.zoom, reveal : 1
        }, _card.pose.manual_flight && _card.pose.is_flying() ? _input_dt : _dt, true);
    }
}

// Fading effects
shake = max(0, shake - _dt * 2.5);
message_time = max(0, message_time - _dt);
center_time = max(0, center_time - _dt);
wrong_time = max(0, wrong_time - _dt);
if (tally != undefined) tally.size = lerp(tally.size, 1, 1 - power(0.0001, _dt));
for (var _i = 0; _i < match.player_count; _i++)
{
    point_pops[_i] = max(0, point_pops[_i] - _dt * 2.5);
    skip_signs[_i] = max(0, skip_signs[_i] - _dt * 1.1);
}
