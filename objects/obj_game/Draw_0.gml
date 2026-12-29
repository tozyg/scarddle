var _held = drag_is_click ? undefined : drag_card;     // a pressed card stays in the hand until it is moved

// Shadows of everything that is not lying on the board
var _shadows = global.shadows;
_shadows.start();
for (var _i = 0; _i < match.player_count; _i++)
{
    var _hand = match.players[_i].hand;
    _shadows.add_pile(get_deck_top(_i), array_length(match.players[_i].deck));
    _shadows.add_pile(get_discard_top(_i), get_discard_count(_i));
    for (var _j = 0; _j < array_length(_hand); _j++) _shadows.add_pose(_hand[_j].pose, _hand[_j] == _held ? 3 : 1);
}
for (var _i = 0; _i < array_length(flipped); _i++) _shadows.add_pose(flipped[_i].card.pose);
for (var _i = 0; _i < array_length(leaving); _i++) _shadows.add_pose(leaving[_i].pose, 2);
for (var _i = 0; _i < array_length(arriving); _i++)
{
    if (arriving[_i].pose.is_flying()) _shadows.add_pose(arriving[_i].pose, 2);
}
_shadows.finish();

draw_clear(FELT_COLOR);
var _wave = 0.5 + 0.5 * dsin(elapsed * 300);

if (shake > 0)
{
    var _reach = shake * shake * 16;
    matrix_set(matrix_world, matrix_build(random_range(-_reach, _reach), random_range(-_reach, _reach), 0, 0, 0, 0, 1, 1, 1));
}

// ---------------------------------------------------------------- board

var _zoom = board_camera.zoom;
draw_board_slots(board_camera, match.board.radius);

// A good opening hand in the wrong place: point at the free slot
if (center_time > 0)
{
    var _pulse = _zoom * (1 + 0.25 * abs(dsin(center_time * 400)));
    var _cx = board_camera.to_screen_x(0);
    var _cy = board_camera.to_screen_y(0);
    draw_sprite_ext(spr_card_mask, 0, _cx, _cy, _pulse, _pulse, 0, #ffe28a, 0.6);
    draw_sprite_ext(spr_icons, ICON.STAR, _cx, _cy, _pulse * 3, _pulse * 3, 0, c_white, 1);
}

// Open slots light up, brightest near the mouse
if (drag_card != undefined)
{
    var _pointer = read_pointer();
    var _drop = get_drop_slot(_pointer.px, _pointer.py);
    for (var _i = 0; _i < array_length(open_slots); _i++)
    {
        var _slot = open_slots[_i];
        if (is_slot_covered(_slot)) continue;
        var _sx = board_camera.to_screen_x(_slot.col);
        var _sy = board_camera.to_screen_y(_slot.row);
        var _near = 1 - clamp(point_distance(_sx, _sy, _pointer.px, _pointer.py) / 420, 0, 1);
        var _is_drop = _slot == _drop;
        var _size = _zoom * (_is_drop ? 1.08 : 1);
        draw_sprite_ext(spr_card_mask, 0, _sx, _sy, _size, _size, 0, c_white, _is_drop ? 0.75 : 0.12 + 0.35 * _near);
    }
}

_shadows.draw();

var _placed = match.board.placed;
var _unplayed = array_concat(pending, arriving);

// Rims first, so a card never covers its neighbor's
for (var _i = 0; _i < array_length(_placed); _i++)
{
    if (_placed[_i].owner == 0) draw_card_rim(_placed[_i], player_color(0), 1, 2);
}
for (var _i = 0; _i < array_length(last_play); _i++)
{
    draw_card_rim(last_play[_i], player_color(last_play[_i].owner), 0.5 + 0.5 * _wave, 3);
}
var _is_good = pending_result != undefined && pending_result.valid;
for (var _i = 0; _i < array_length(pending); _i++)
{
    draw_card_rim(pending[_i], _is_good ? #6dff9c : player_color(0), 0.6 + 0.4 * _wave, 3);
}
for (var _i = 0; _i < array_length(_placed); _i++) draw_card(_placed[_i]);
for (var _i = 0; _i < array_length(pending); _i++) draw_card(pending[_i]);
if (wrong_time > 0)
{
    for (var _i = 0; _i < array_length(wrong_cards); _i++)
    {
        var _pose = wrong_cards[_i].pose;
        draw_sprite_ext(spr_card_mask, 0, _pose.cx, _pose.cy, _pose.size, _pose.size, _pose.angle, #ff3040, wrong_time * 0.6);
    }
}
draw_set_alpha(0.35);
draw_rectangle_color(-40, VIEW_H - 140, VIEW_W + 40, VIEW_H + 40, c_black, c_black, c_black, c_black, false);
draw_set_alpha(1);
// ---------------------------------------------------------------- table

for (var _i = 0; _i < match.player_count; _i++)
{
    var _player = match.players[_i];
    var _seat = seats[_i];
    draw_pile(get_deck_top(_i), array_length(_player.deck), get_back_color(_i));
    draw_pile(get_discard_top(_i), get_discard_count(_i), get_back_color(_i, DISCARD_SHADE));

    // The hand whose turn it is glows
    for (var _j = 0; _j < array_length(_player.hand); _j++)
    {
        var _card = _player.hand[_j];
        if (_card == _held) continue;
        if (active_player == _i) draw_card_rim(_card, player_color(_i), 0.35 + 0.65 * _wave, _i == 0 ? 3 : 4);
        // Pointing at the discard button marks the cards it would throw away
        if (array_contains(selected, _card)) draw_card_rim(_card, #ff3040, discard_button.hover, 5);
        draw_card(_card);
    }

    if (phase == PHASE.INTRO) continue;
    var _pop = 1 + point_pops[_i] * 0.4;
    if (_i == 0) draw_label(shown_points[_i], _seat.points_x, _seat.points_y, 4 * _pop, player_color(_i));
    else draw_plate(shown_points[_i], _seat.points_x, _seat.points_y, 3 * _pop, player_color(_i));
}
for (var _i = 0; _i < array_length(leaving); _i++) draw_card(leaving[_i], DISCARD_SHADE * leaving[_i].pose.progress);

for (var _i = 0; _i < array_length(flipped); _i++)
{
    var _flip = flipped[_i];
    if (_flip.judged && !_flip.lost) draw_card_rim(_flip.card, player_color(_flip.card.owner), 1, 4);
    draw_card(_flip.card, (_flip.judged && _flip.lost) ? 0.5 : 0);
}
for (var _i = 0; _i < array_length(arriving); _i++) draw_card(arriving[_i]);

if (phase != PHASE.INTRO && phase != PHASE.OVER)
{
    for (var _i = 0; _i < array_length(table_buttons); _i++) table_buttons[_i].draw();
}
if (_held != undefined) draw_card(_held);

// ---------------------------------------------------------------- effects

if (tally != undefined && tally.points > 0)
{
    draw_label($"+{tally.points}", tally.cx, max(40, tally.cy), 4 * tally.size, tally.color);
}
for (var _i = 0; _i < match.player_count; _i++)
{
    if (skip_signs[_i] <= 0) continue;
    var _grow = 5 * (1 + 0.3 * skip_signs[_i]);
    draw_sprite_ext(spr_icons, ICON.SKIP, seats[_i].flip_x, seats[_i].flip_y, _grow, _grow, 0, player_color(_i), min(1, skip_signs[_i] * 2));
}
if (message_time > 0)
{
    var _alpha = min(1, message_time * 3);
    draw_label("not a poker hand!", VIEW_W / 2, 330, 6, #ff5d6c, _alpha);
}

// ---------------------------------------------------------------- final standings

if (over_time >= 0)
{
    var _shown = clamp((elapsed - over_time) / 1.2, 0, 1);
    _shown = 1 - power(1 - _shown, 3);
    draw_set_alpha(0.75 * min(1, _shown * 2));
    draw_rectangle_color(-40, -40, VIEW_W + 40, VIEW_H + 40, c_black, c_black, c_black, c_black, false);
    draw_set_alpha(1);

    var _leaders = match.get_leaders();
    var _most = max(1, match.players[_leaders[0]].points);
    for (var _i = 0; _i < match.player_count; _i++)
    {
        var _points = match.players[_i].points;
        var _cx = VIEW_W / 2 + (_i - (match.player_count - 1) / 2) * 190;
        var _height = 330 * _points / _most * _shown;
        var _color = player_color(_i);
        draw_rectangle_color(_cx - 42, 510 - _height, _cx + 42, 510, _color, _color, merge_color(_color, c_black, 0.4), merge_color(_color, c_black, 0.4), false);
        draw_sprite_ext(spr_card_back, 0, _cx, 530, 1.5, 1.5, 0, _color, 1);
        draw_label(round(_points * _shown), _cx, 510 - _height - 28, 4, _color);
        if (_shown == 1 && array_get_index(_leaders, _i) >= 0)
        {
            var _bounce = abs(dsin(elapsed * 200)) * 14;
            draw_sprite_ext(spr_icons, ICON.STAR, _cx, 510 - _height - 88 - _bounce, 5, 5, 0, #ffe28a, 1);
        }
    }
    again_button.draw();
    home_button.draw();
}

matrix_set(matrix_world, matrix_build_identity());
