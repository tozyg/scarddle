// Everything about showing the game: card poses, the board camera, seats and drawing helpers.

#macro VIEW_W room_width
#macro VIEW_H room_height
#macro CARD_W 56
#macro CARD_H 80
#macro CELL_W 60           // one board slot, card plus gap
#macro CELL_H 84
#macro HAND_TOP VIEW_H - 140       // where the player's hand starts
#macro FELT_COLOR #1d4438
#macro DISCARD_SHADE 0.6  // how much darker discarded cards are

enum ICON { CHECK, SKIP, PLAY, HOME, AGAIN, STAR, DISCARD, RANK, SUIT }

/// Sprites with parts that repeat to fill any size. Has to run once, before anything is drawn.
function setup_nine_slices()
{
    // The board: one slot, repeated both ways
    var _slot = sprite_nineslice_create();
    _slot.enabled = true;
    _slot.tilemode[nineslice_center] = nineslice_repeat;
    sprite_set_nineslice(spr_slot, _slot);

    // Piles: the top card stays whole and the edges of the cards below it repeat
    var _piles = [spr_pile, spr_pile_side];
    for (var _i = 0; _i < 2; _i++)
    {
        var _pile = sprite_nineslice_create();
        _pile.enabled = true;
        _pile.top = sprite_get_height(_piles[_i]) - 5;
        _pile.bottom = 3;
        _pile.tilemode[nineslice_center] = nineslice_repeat;
        sprite_set_nineslice(_piles[_i], _pile);
    }

    var _pill = sprite_nineslice_create();
    _pill.enabled = true;
    _pill.left = 4;
    _pill.right = 4;
    _pill.top = 4;
    _pill.bottom = 4;
    sprite_set_nineslice(spr_pill, _pill);
}

/// The mouse, unless an automated test is driving the game.
function read_pointer()
{
    if (global.fake_pointer != undefined) return global.fake_pointer;
    return {
        px : mouse_x,
        py : mouse_y,
        pressed : mouse_check_button_pressed(mb_left),
        held : mouse_check_button(mb_left),
        released : mouse_check_button_released(mb_left),
        right : mouse_check_button(mb_right),
        wheel : mouse_wheel_up() - mouse_wheel_down()
    };
}

function player_color(_index)
{
    static _colors = [ #ffcb3d, #ff5d6c, #58a6ff, #c07bff];
    return _colors[_index];
}

/// @param {Real} _shade 0 for full color, 1 for black
function get_back_color(_player_index, _shade = 0)
{
    return merge_color(merge_color(player_color(_player_index), c_white, 0.15), c_black, _shade);
}

/// Where a card is on screen. It either flies to its target or keeps following it.
function CardPose() constructor
{
    cx = 0;
    cy = 0;
    angle = 0;
    size = 1;
    reveal = 0;             // 0 shows the back, 1 the face, in between is mid-flip
    pop = 0;                // brief size bump, fades by itself
    lift = 0;               // how far a hand card is raised out of the fan right now
    progress = 1;
    duration = 1;
    wait = 0;
    from = undefined;
    manual_flight = false;

    static set = function(_target)
    {
        cx = _target.cx;
        cy = _target.cy;
        angle = _target.angle;
        size = _target.size;
        reveal = _target.reveal;
        progress = 1;
        wait = 0;
    }

    static fly = function(_duration, _wait = 0)
    {
        from = { cx : cx, cy : cy, angle : angle, size : size, reveal : reveal };
        progress = 0;
        duration = _duration;
        wait = _wait;
        manual_flight = false;
    }

    /// Direct drops and returns respond at the same speed as the pointer.
    static slide = function(_duration)
    {
        fly(_duration);
        manual_flight = true;
    }

    static is_flying = function()
    {
        return progress < 1;
    }

    /// @param {Bool} _rigid true to stay locked to the target after flying, as board cards do
    static follow = function(_target, _dt, _rigid)
    {
        pop = max(0, pop - _dt * 4);
        if (progress < 1)
        {
            if (wait > 0)
            {
                var _waiting = min(wait, _dt);
                wait -= _waiting;
                _dt -= _waiting;
                if (_dt <= 0) return;
            }
            progress = min(1, progress + _dt / duration);
            var _t = 1 - power(1 - progress, 3);
            cx = lerp(from.cx, _target.cx, _t);
            cy = lerp(from.cy, _target.cy, _t);
            angle = lerp(from.angle, _target.angle, _t);
            size = lerp(from.size, _target.size, _t);
            reveal = lerp(from.reveal, _target.reveal, _t);
            return;
        }
        var _k = _rigid ? 1 : 1 - power(0.000001, _dt);
        cx = lerp(cx, _target.cx, _k);
        cy = lerp(cy, _target.cy, _k);
        angle = lerp(angle, _target.angle, _k);
        size = lerp(size, _target.size, _k);
        reveal = lerp(reveal, _target.reveal, _k);
    }

    static contains = function(_px, _py)
    {
        var _dx = _px - cx;
        var _dy = _py - cy;
        var _lx = _dx * dcos(angle) - _dy * dsin(angle);
        var _ly = _dx * dsin(angle) + _dy * dcos(angle);
        return abs(_lx) <= CARD_W * size / 2 && abs(_ly) <= CARD_H * size / 2;
    }
}

/// Maps the endless board to the screen.
function BoardCamera() constructor
{
    world_x = 0;            // board position shown at the middle of the view
    world_y = 0;
    zoom = 2;
    goal_x = 0;
    goal_y = 0;
    goal_zoom = 2;
    anchor_x = 0;           // screen point that stays put while zooming
    anchor_y = 0;

    static min_zoom = 0.4;
    static max_zoom = 2.5;
    static middle_x = VIEW_W / 2;
    static middle_y = 308;     // halfway between the top of the screen and the hand

    static to_screen_x = function(_col) { return middle_x + (_col * CELL_W - world_x) * zoom; }
    static to_screen_y = function(_row) { return middle_y + (_row * CELL_H - world_y) * zoom; }
    static to_col = function(_px) { return ((_px - middle_x) / zoom + world_x) / CELL_W; }
    static to_row = function(_py) { return ((_py - middle_y) / zoom + world_y) / CELL_H; }

    static pan = function(_dx, _dy)
    {
        world_x -= _dx / zoom;
        world_y -= _dy / zoom;
        goal_x = world_x;
        goal_y = world_y;
    }

    static zoom_by = function(_steps, _px, _py)
    {
        goal_zoom = clamp(goal_zoom * power(1.2, _steps), min_zoom, max_zoom);
        anchor_x = _px;
        anchor_y = _py;
    }

    /// Glides over only if part of the play would be hidden or off screen.
    static show_cards = function(_cards)
    {
        var _hidden = false;
        var _sum_x = 0;
        var _sum_y = 0;
        var _count = array_length(_cards);
        for (var _i = 0; _i < _count; _i++)
        {
            var _sx = to_screen_x(_cards[_i].col);
            var _sy = to_screen_y(_cards[_i].row);
            if (_sx < 130 || _sx > VIEW_W - 130 || _sy < 120 || _sy > HAND_TOP - 40) _hidden = true;
            _sum_x += _cards[_i].col * CELL_W;
            _sum_y += _cards[_i].row * CELL_H;
        }
        if (!_hidden) return;
        goal_x = _sum_x / _count;
        goal_y = _sum_y / _count;
    }

    static update = function(_dt, _input_dt, _board)
    {
        if (abs(zoom - goal_zoom) > 0.001)
        {
            var _wx = (anchor_x - middle_x) / zoom + world_x;
            var _wy = (anchor_y - middle_y) / zoom + world_y;
            zoom = lerp(zoom, goal_zoom, 1 - power(0.00001, _input_dt));
            var _shift_x = _wx - (anchor_x - middle_x) / zoom - world_x;
            var _shift_y = _wy - (anchor_y - middle_y) / zoom - world_y;
            world_x += _shift_x;
            world_y += _shift_y;
            goal_x += _shift_x;
            goal_y += _shift_y;
        }
        else zoom = goal_zoom;

        var _k = 1 - power(0.0005, _dt);
        world_x = lerp(world_x, goal_x, _k);
        world_y = lerp(world_y, goal_y, _k);

        // The view stops dead a few slots past the outermost cards
        var _margin = 5;
        var _left = (_board.min_col - _margin) * CELL_W;
        var _right = (_board.max_col + _margin) * CELL_W;
        var _top = (_board.min_row - _margin) * CELL_H;
        var _bottom = (_board.max_row + _margin) * CELL_H;
        world_x = clamp(world_x, _left, _right);
        world_y = clamp(world_y, _top, _bottom);
        goal_x = clamp(goal_x, _left, _right);
        goal_y = clamp(goal_y, _top, _bottom);
    }
}

/// Screen spots for each player: the human at the bottom, then to the left around the table.
function get_seats(_player_count)
{
    static _bottom = { angle : 0, fan_x : VIEW_W / 2, fan_y : VIEW_H - 96, deck_x : 70, deck_y : VIEW_H - 78, deck_angle : 0, discard_x : 192, discard_y : VIEW_H - 78, points_x : VIEW_W/4.5, points_y : VIEW_H - 68, flip_x : VIEW_W / 2, flip_y : VIEW_H/2 + CARD_H * 2 };
    static _left = { angle : -90, fan_x : 6, fan_y : VIEW_H/2, deck_x : 16, deck_y : VIEW_H/2 + 168, deck_angle : 90, discard_x : 16, discard_y : VIEW_H/2 - 168, points_x : 40, points_y : VIEW_H/2, flip_x : VIEW_W/3, flip_y : VIEW_H/2 };
    static _top = { angle : 180, fan_x : VIEW_W / 2, fan_y : 6, deck_x : VIEW_W / 2 + 160, deck_y : 24, deck_angle : 0, discard_x : VIEW_W / 2 - 160, discard_y : 24, points_x : VIEW_W / 2, points_y : 48, flip_x : VIEW_W / 2, flip_y : VIEW_H/2 - CARD_H * 2 };
    static _right = { angle : 90, fan_x : VIEW_W - 6, fan_y : VIEW_H/2, deck_x : VIEW_W - 16, deck_y : VIEW_H/2 + 168, deck_angle : 90, discard_x : VIEW_W - 16, discard_y : VIEW_H/2 - 168, points_x : VIEW_W - 40, points_y : VIEW_H/2, flip_x : VIEW_W/1.5, flip_y : VIEW_H/2 };

    if (_player_count == 2) return [_bottom, _top];
    if (_player_count == 3) return [_bottom, _left, _right];
    return [_bottom, _left, _top, _right];
}

/// Target for one card of a fanned hand.
function get_fan_target(_seat, _is_human, _at, _count)
{
    var _offset = _at - (_count - 1) / 2;
    var _spacing = _is_human ? min(86, 640 / max(1, _count)) : 17;
    var _along = _offset * _spacing;
    var _out = _offset * _offset * (_is_human ? 3 : 0.8);
    return {
        cx : _seat.fan_x + _along * dcos(_seat.angle) + _out * dsin(_seat.angle),
        cy : _seat.fan_y - _along * dsin(_seat.angle) + _out * dcos(_seat.angle),
        angle : _seat.angle - _offset * (_is_human ? 3 : 6),
        size : _is_human ? 2 : 1,
        reveal : _is_human ? 1 : 0
    };
}

/// Moves the origin and scales everything drawn from now on, repeating patterns included.
/// Returns the old world matrix, which must be set again afterwards.
function scale_world(_px, _py, _size)
{
    var _world = matrix_get(matrix_world);
    matrix_set(matrix_world, matrix_multiply(matrix_build(_px, _py, 0, 0, 0, 0, _size, _size, 1), _world));
    return _world;
}

/// How far the top of a pile sits above the table, in card pixels.
function get_pile_height(_count)
{
    return (_count < 2) ? 0 : 3 + _count div 5;
}

/// Target for the top card of a deck or discard pile. Piles are drawn at the size of their owner's hand.
function get_pile_target(_seat, _is_human, _is_discard, _count)
{
    var _size = _is_human ? 2 : 1;
    return {
        cx : _is_discard ? _seat.discard_x : _seat.deck_x,
        cy : (_is_discard ? _seat.discard_y : _seat.deck_y) - get_pile_height(_count) * _size,
        angle : _seat.deck_angle,
        size : _size,
        reveal : 0
    };
}

/// A pile as thick as the number of cards in it.
/// @param {Struct} _target where its top card is, from get_pile_target
function draw_pile(_target, _count, _color)
{
    if (_count == 0) return;
    if (_count == 1)
    {
        draw_sprite_ext(spr_card_back, 0, _target.cx, _target.cy, _target.size, _target.size, _target.angle, _color, 1);
        return;
    }
    // Piles lie upright or on their side, and always rise toward the top of the screen
    var _is_side = _target.angle != 0;
    var _width = _is_side ? CARD_H : CARD_W;
    var _height = _is_side ? CARD_W : CARD_H;
    var _world = scale_world(_target.cx - _width / 2 * _target.size, _target.cy - _height / 2 * _target.size, _target.size);
    draw_sprite_stretched_ext(_is_side ? spr_pile_side : spr_pile, 0, 0, 0, _width, _height + get_pile_height(_count), _color, 1);
    matrix_set(matrix_world, _world);
}

function draw_card(_card, _shade = 0)
{
    var _pose = _card.pose;
    var _size = _pose.size * (1 + _pose.pop * 0.25);
    var _flip = max(0.02, abs(_pose.reveal * 2 - 1));
    if (_pose.reveal < 0.5)
    {
        draw_sprite_ext(spr_card_back, 0, _pose.cx, _pose.cy, _size * _flip, _size, _pose.angle, get_back_color(_card.owner, _shade), 1);
        return;
    }
    // The face sheet has one row per suit and one column per rank, with 2px around each card
    var _tint = merge_color(c_white, c_black, _shade);
    var _half_w = CARD_W / 2 * _size * _flip;
    var _half_h = CARD_H / 2 * _size;
    var _cos = dcos(_pose.angle);
    var _sin = dsin(_pose.angle);
    draw_sprite_general(spr_cards, 0,
        (_card.face mod 13) * 60 + 2, _card.suit * 84 + 2, CARD_W, CARD_H,
        _pose.cx - _half_w * _cos - _half_h * _sin,
        _pose.cy + _half_w * _sin - _half_h * _cos,
        _size * _flip, _size, _pose.angle, _tint, _tint, _tint, _tint, 1);
}

/// Colored rim behind a card.
function draw_card_rim(_card, _color, _alpha, _width)
{
    var _pose = _card.pose;
    var _size = _pose.size * (1 + _pose.pop * 0.25);
    var _flip = max(0.02, abs(_pose.reveal * 2 - 1));
    draw_sprite_ext(spr_card_mask, 0, _pose.cx, _pose.cy,
        _size * _flip * (CARD_W + _width * 2) / CARD_W, _size * (CARD_H + _width * 2) / CARD_H,
        _pose.angle, _color, _alpha);
}

/// Shadows are gathered here first and drawn all at once under every card. That way overlapping
/// shadows do not add up, and no card casts one on another.
function ShadowLayer() constructor
{
    surface = -1;

    static start = function()
    {
        if (!surface_exists(surface)) surface = surface_create(VIEW_W, VIEW_H);
        surface_set_target(surface);
        draw_clear_alpha(c_black, 0);
    }

    static finish = function()
    {
        surface_reset_target();
    }

    /// @param {Real} _lift how high above the table the card is; 1 is lying on it
    static add_card = function(_cx, _cy, _size, _angle, _lift = 1, _flip = 1)
    {
        draw_sprite_ext(spr_card_mask, 0, _cx + 3 * _size * _lift, _cy + 4 * _size * _lift, _size * _flip, _size, _angle, c_black, 1);
    }

    static add_pose = function(_pose, _lift = 1)
    {
        add_card(_pose.cx, _pose.cy, _pose.size, _pose.angle, _lift, max(0.02, abs(_pose.reveal * 2 - 1)));
    }

    static add_pile = function(_target, _count)
    {
        _target.cx += 3 * _target.size;
        _target.cy += 4 * _target.size;
        draw_pile(_target, _count, c_black);
    }

    static draw = function()
    {
        draw_surface_ext(surface, 0, 0, 1, 1, 0, c_white, 0.35);
    }
}

/// Gets the font ready for text centered on a point. Returns how far to move the text down, since
/// its line is taller than its letters.
function set_label_font(_size)
{
    draw_set_font(fnt_game);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    return _size * 4 / 3;
}

/// Text centered on a point, with a soft shadow so it reads on any background.
function draw_label(_text, _px, _py, _size, _color, _alpha = 1)
{
    _py += set_label_font(_size);
	_py -= 2 * _size;
    draw_text_transformed_color(_px + _size, _py + _size, _text, _size, _size, 0, c_black, c_black, c_black, c_black, _alpha * 0.5);
    draw_text_transformed_color(_px, _py, _text, _size, _size, 0, _color, _color, _color, _color, _alpha);
}

/// Black text on a rounded plate, kept inside the screen.
function draw_plate(_text, _px, _py, _size, _color)
{
    var _down = set_label_font(_size) - _size;
    var _width = (string_width(_text) + 6) * _size;
    var _height = 12 * _size;
    _px = clamp(_px, _width / 2 + 6, VIEW_W - _width / 2 - 6);
    var _left = _px - _width / 2;
    var _top = _py - _height / 2;
    draw_sprite_stretched_ext(spr_pill, 0, _left + 2, _top + 3, _width, _height, c_black, 0.4);
    draw_sprite_stretched_ext(spr_pill, 0, _left, _top, _width, _height, _color, 1);
    draw_text_transformed_color(_px, _py + _down, _text, _size, _size, 0, c_black, c_black, c_black, c_black, 1);
}

/// Pixel icons for the menu share the same grid as spr_icons.
function draw_gear(_cx, _cy, _scale, _color)
{
    static _rows = [
        ".....####.....",
        "..##.####.##..",
        ".############.",
        ".############.",
        "..###....###..",
        "####......####",
        "####......####"
    ];
    for (var _row = 0; _row < 14; _row++)
    {
        var _bits = _rows[min(_row, 13 - _row)];
        for (var _col = 0; _col < 14; _col++)
        {
            if (string_char_at(_bits, _col + 1) != "#") continue;
            var _px = _cx + (_col - 7) * _scale;
            var _py = _cy + (_row - 7) * _scale;
            draw_rectangle_color(_px, _py, _px + _scale, _py + _scale, _color, _color, _color, _color, false);
        }
    }
}

function draw_close(_cx, _cy, _scale, _color)
{
    for (var _i = -5; _i <= 5; _i++)
    {
        var _px = _cx + _i * _scale;
        for (var _side = -1; _side <= 1; _side += 2)
        {
            var _py = _cy + _i * _side * _scale;
            draw_rectangle_color(_px - _scale, _py - _scale, _px + _scale, _py + _scale, _color, _color, _color, _color, false);
        }
    }
}

/// A round-cornered icon button.
/// @param _icon a spr_icons frame, or undefined for a custom draw_icon
/// @param {Real} _width of the face on screen; buttons are square
/// @param {Real} _icon_size how many screen pixels one icon pixel takes up
function Button(_px, _py, _icon, _color, _width = 84, _icon_size = 3) constructor
{
    px = _px;
    py = _py;
    icon = _icon;
    color = _color;
    off_color = merge_color(_color, #2b3d37, 0.75);
    width = _width;
    icon_size = _icon_size;
    enabled = true;
    glow = 0;               // 0..1, asks for attention
    hover = 0;
    nudge = 0;

    static is_over = function(_pointer)
    {
        return abs(_pointer.px - px) <= width / 2 && abs(_pointer.py - py) <= width / 2;
    }

    static update = function(_pointer, _dt)
    {
        hover = lerp(hover, enabled && is_over(_pointer), 1 - power(0.00001, _dt));
        nudge = max(0, nudge - _dt * 3);
        return enabled && _pointer.pressed && is_over(_pointer);
    }

    /// One layer of the button: a rounded square around its middle
    static draw_plate_at = function(_cx, _cy, _across, _color, _alpha)
    {
        var _world = scale_world(_cx - _across / 2, _cy - _across / 2, 2);
        draw_sprite_stretched_ext(spr_pill, 0, 0, 0, _across / 2, _across / 2, _color, _alpha);
        matrix_set(matrix_world, _world);
    }

    static draw_icon = function(_cx, _cy, _scale, _color)
    {
        draw_sprite_ext(spr_icons, icon, _cx, _cy, _scale, abs(_scale), 0, _color, 1);
    }

    static draw = function()
    {
        var _grow = 1 + hover * 0.08;
        var _across = width * _grow;
        var _px = px + dsin(nudge * 1080) * nudge * 8;
        var _face = enabled ? color : off_color;
        if (glow > 0) draw_plate_at(_px, py + 2, _across + 16, c_white, glow * 0.8);
        draw_plate_at(_px, py + 4, _across, merge_color(_face, c_black, 0.5), 1);
        draw_plate_at(_px, py, _across, _face, 1);
        draw_icon(_px, py, icon_size * _grow, enabled ? c_white : c_gray);
    }
}

/// Multiplier slots go from green at the center to hot red far out. Zoomed out, color is all that shows.
function get_multiplier_color(_multiplier)
{
    return make_color_hsv(lerp(95, 0, clamp((_multiplier - 2) / 5, 0, 1)), 190, 230);
}

/// The slots in view: one repeating pattern, with the multipliers on top.
function draw_board_slots(_camera, _radius)
{
    var _zoom = _camera.zoom;
    var _col_from = max(-_radius, floor(_camera.to_col(0)));
    var _col_to = min(_radius, ceil(_camera.to_col(VIEW_W)));
    var _row_from = max(-_radius, floor(_camera.to_row(0)));
    var _row_to = min(_radius, ceil(_camera.to_row(VIEW_H)));

    var _world = scale_world(_camera.to_screen_x(_col_from - 0.5), _camera.to_screen_y(_row_from - 0.5), _zoom);
    draw_sprite_stretched_ext(spr_slot, 0, 0, 0,
        (_col_to - _col_from + 1) * CELL_W, (_row_to - _row_from + 1) * CELL_H, c_black, 0.16);
    matrix_set(matrix_world, _world);

    draw_sprite_ext(spr_icons, ICON.STAR, _camera.to_screen_x(0), _camera.to_screen_y(0), _zoom * 2.5, _zoom * 2.5, 0, #ffe28a, 0.9);

    // Walk out from the center along the 8 lines that hold multipliers
    var _reach = max(-_col_from, _col_to, -_row_from, _row_to);
    for (var _dc = -1; _dc <= 1; _dc++)
    {
        for (var _dr = -1; _dr <= 1; _dr++)
        {
            if (_dc == 0 && _dr == 0) continue;
            var _gap = (_dc != 0 && _dr != 0) ? MULT_GAP_DIAGONAL : MULT_GAP_STRAIGHT;
            for (var _at = _gap; _at <= _reach; _at += _gap)
            {
                var _col = _dc * _at;
                var _row = _dr * _at;
                if (_col < _col_from || _col > _col_to || _row < _row_from || _row > _row_to) continue;
                var _multiplier = slot_multiplier(_col, _row);
                var _color = get_multiplier_color(_multiplier);
                var _sx = _camera.to_screen_x(_col);
                var _sy = _camera.to_screen_y(_row);
                draw_sprite_ext(spr_card_mask, 0, _sx, _sy, _zoom, _zoom, 0, _color, 0.35);
                if (_zoom > 0.6) draw_label($"x{_multiplier}", _sx, _sy, _zoom * 2, merge_color(_color, c_white, 0.5));
            }
        }
    }
}
