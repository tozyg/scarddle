// Plays the game through its real mouse input for automated tests. See scr_dev_test.

queue = [];                 // small steps: functions to run, one per frame
pointer = { px : 683, py : 300, pressed : false, held : false, released : false, right : false, wheel : 0 };
global.fake_pointer = pointer;
// Never read or overwrite the player's save during automated input tests.
global.settings_path = $"shots{global.dev_players}/test_settings.json";
global.settings.animation_speed = 1;

// 4 times as many frames, each as long for the game as at normal speed
global.time_scale = 4;
display_reset(0, false);
game_set_speed(240, gamespeed_fps);

stage = 0;
turns = 0;
shot = "";
frames = 0;
pace = 1;                   // shortens the waits once the first turns have been photographed
replayed = false;
redealt = false;
stuck_ai = -1;              // the AI that was made to discard

add = function(_run, _data = undefined) { array_push(queue, { run : _run, data : _data }); };
/// Runs a step before everything already queued
add_front = function(_run, _data) { array_insert(queue, 0, { run : _run, data : _data }); };
add_wait = function(_frames) { repeat (ceil(_frames * pace)) add(function() {}); };
add_shot = function(_name) { add(function(_data) { shot = _data; }, _name); add_wait(1); };
add_move = function(_px, _py)
{
    add(function(_data) { pointer.px = _data.px; pointer.py = _data.py; }, { px : _px, py : _py });
};
add_press = function() { add(function() { pointer.pressed = true; pointer.held = true; }); };
add_release = function() { add(function() { pointer.held = false; pointer.released = true; }); };
add_click = function(_px, _py) { add_move(_px, _py); add_wait(2); add_press(); add_release(); add_wait(2); };
add_right = function(_is_held) { add(function(_data) { pointer.right = _data; }, _is_held); };

add_settings_tests = function()
{
    var _gear = obj_menu.settings_button;
    var _row = obj_menu.settings_rows[0];
    add_click(_gear.px, _gear.py);
    add_wait(12);
    add_shot("settings");
    add(function() { dev_check("gear opens the settings popup", obj_menu.settings_open && !obj_menu.choosing); });
    var _steps = [0.5, 0.5, 1, 1.5, 2, 2, 1.5];
    for (var _i = 0; _i < array_length(_steps); _i++)
    {
        var _button = (_i < 2 || _i == 6) ? _row.prev : _row.next;
        add_click(_button.px, _button.py);
        add(function(_expected)
        {
            dev_check($"speed {_expected} applied and saved", animation_seconds(1) == _expected
                && interaction_seconds(1) == max(0.01, INTERACTION_SPEED)
                && file_exists(global.settings_path) && load_settings(global.settings_path).animation_speed == _expected);
        }, _steps[_i]);
        if (_i == 0 || _i == 4 || _i == 6) add_shot($"settings_{_i}");
    }
    // Click the Play button behind the popup. Only the popup should react.
    add_click(obj_menu.play_button.px, obj_menu.play_button.py);
    add(function()
    {
        dev_check("dismissal does not click through", !obj_menu.settings_open && !obj_menu.choosing);
        global.settings = load_settings(global.settings_path);
        dev_check("saved speed survives reload", animation_seconds(1) == 1.5);
    });
    add_click(_gear.px, _gear.py);
    add_click(_row.prev.px, _row.prev.py);
    add_click(obj_menu.close_button.px, obj_menu.close_button.py);
    add(function() { dev_check("close button returns to menu", !obj_menu.settings_open && animation_seconds(1) == 1); });
};

/// Points at the visible part of a hand card.
add_point_at = function(_card)
{
    add(function(_card)
    {
        pointer.px = _card.pose.cx - 36;
        pointer.py = _card.pose.cy - 20;
    }, _card);
};
add_card_click = function(_card)
{
    add_point_at(_card);
    add_wait(3);
    add_press();
    add_release();
    add_wait(12);
};
/// Queues dragging a hand card along the hand, letting go over the given spot.
add_reorder = function(_card, _spot)
{
    add_point_at(_card);
    add_wait(12);
    add_press();
    add_wait(2);
    add(function(_spot) { pointer.px = get_fan_target(obj_game.seats[0], true, _spot, array_length(obj_game.human.hand)).cx + 8; pointer.py = HAND_TOP + 70; }, _spot);
    add_wait(20);
};
add_wheel = function(_steps) { add(function(_data) { pointer.wheel = _data; }, _steps); };

/// Queues one drag of a hand card to a board slot, reading positions when it runs.
add_card_drag = function(_card, _slot)
{
    var _data = { card : _card, slot : _slot };
    add(function(_data)
    {
        pointer.px = _data.card.pose.cx - 36;
        pointer.py = _data.card.pose.cy - 20;
    }, _data);
    add_wait(12);
    add_press();
    add_wait(2);
    add(function(_data)
    {
        pointer.px = obj_game.board_camera.to_screen_x(_data.slot.col);
        pointer.py = obj_game.board_camera.to_screen_y(_data.slot.row);
    }, _data);
    add_wait(8);
};

/// Moves the view at once so that a board slot sits at a screen position. Zoomed in all the way,
/// every spot used by the tests is within 30 pixels of the pan limits.
show_slot_at = function(_slot, _px, _py)
{
    var _camera = obj_game.board_camera;
    var _zoom = BoardCamera.max_zoom;
    _camera.zoom = _zoom;
    _camera.goal_zoom = _zoom;
    _camera.world_x = _slot.col * CELL_W - (_px - _camera.middle_x) / _zoom;
    _camera.world_y = _slot.row * CELL_H - (_py - _camera.middle_y) / _zoom;
    _camera.goal_x = _camera.world_x;
    _camera.goal_y = _camera.world_y;
    add_front(function(_data)
    {
        var _camera = obj_game.board_camera;
        dev_check("view stays where the test put it",
            point_distance(_camera.to_screen_x(_data.slot.col), _camera.to_screen_y(_data.slot.row), _data.px, _data.py) < 30);
    }, { slot : _slot, px : _px, py : _py });
};

/// Queues a drop on a slot that is covered by something, which must send the card back.
/// @param {Real} _drop_y where to let go, in case the slot's own middle is not the interesting spot
add_covered_drop = function(_name, _slot, _px, _py, _drop_y)
{
    var _data = { name : _name, slot : _slot, px : _px, py : _py, drop_y : _drop_y };
    add_card_drag(obj_game.human.hand[0], _slot);
    add(function(_data)
    {
        show_slot_at(_data.slot, _data.px, _data.py);
        pointer.px = _data.px;
        pointer.py = _data.drop_y;
    }, _data);
    add_wait(4);
    add(function(_data) { dev_check($"{_data.name} covers the slot", obj_game.is_slot_covered(_data.slot)); }, _data);
    add_release();
    add_wait(20);
    add(function(_data)
    {
        dev_check($"{_data.name} refuses a drop", array_length(obj_game.pending) == 0 && array_length(obj_game.human.hand) == HAND_SIZE);
    }, _data);
};

/// Plays the best move by dragging its cards in an order the board accepts.
add_best_move = function()
{
    var _moves = obj_game.search.finish().moves;
    var _best = _moves[0];
    for (var _i = 1; _i < array_length(_moves); _i++) if (_moves[_i].points > _best.points) _best = _moves[_i];

    add(function(_slots) { obj_game.board_camera.show_cards(_slots); }, _best.slots);
    add_wait(50);
    var _todo = array_create_ext(array_length(_best.cards), function(_i) { return _i; });
    var _board = obj_game.match.board;
    var _done = [];
    while (array_length(_todo) > 0)
    {
        var _found = false;
        for (var _i = 0; _i < array_length(_todo) && !_found; _i++)
        {
            var _slot = _best.slots[_todo[_i]];
            var _touches = _board.is_empty() && _slot.col == 0 && _slot.row == 0;
            for (var _side = 0; _side < 4; _side++)
            {
                if (_board.get(_slot.col + (_side == 0) - (_side == 1), _slot.row + (_side == 2) - (_side == 3)) != undefined) _touches = true;
            }
            for (var _j = 0; _j < array_length(_done); _j++)
            {
                if (abs(_done[_j].col - _slot.col) + abs(_done[_j].row - _slot.row) == 1) _touches = true;
            }
            if (!_touches) continue;
            add_card_drag(_best.cards[_todo[_i]], _slot);
            if (turns <= 3) add_shot($"turn{turns}_drag{array_length(_done)}");
            add_release();
            add_wait(12);
            array_push(_done, _slot);
            array_delete(_todo, _i, 1);
            _found = true;
        }
        if (!_found) { dev_check("a legal play can be placed card by card", false); break; }
    }
    add(function(_points)
    {
        var _result = obj_game.pending_result;
        dev_check($"turn {turns} dragged play is valid", _result != undefined && _result.valid && _result.total == _points);
        expected = obj_game.human.points + _points;
    }, _best.points);
    if (turns <= 3) add_shot($"turn{turns}_ready");
    add_click(obj_game.play_button.px, obj_game.play_button.py);
    add(function() { dev_check($"turn {turns} points", obj_game.human.points == expected); });
    if (turns <= 3) { add_wait(25); add_shot($"turn{turns}_count"); }
};
expected = 0;

/// Every hand control added around the board: picking cards up with the right button, sorting,
/// reordering and selecting. Leaves the turn as it found it.
add_control_tests = function()
{
    // Two cards on the board, then one is right-clicked and later both are swept up in one jump
    for (var _round = 0; _round < 2; _round++)
    {
        add_card_drag(obj_game.human.hand[0], test_slot);
        add_release();
        add_wait(12);
        add(function(_round)
        {
            var _slot = array_last(obj_game.match.board.get_open_slots(obj_game.pending));
            other_slot = _slot;
            // Added in reverse, as each step goes in front of the ones before it
            repeat (12) add_front(function() {}, undefined);
            add_front(function() { pointer.held = false; pointer.released = true; }, undefined);
            repeat (6) add_front(function() {}, undefined);
            add_front(function()
            {
                pointer.px = obj_game.board_camera.to_screen_x(other_slot.col);
                pointer.py = obj_game.board_camera.to_screen_y(other_slot.row);
            }, undefined);
            repeat (2) add_front(function() {}, undefined);
            add_front(function() { pointer.pressed = true; pointer.held = true; }, undefined);
            repeat (10) add_front(function() {}, undefined);
            add_front(function() { pointer.px = obj_game.human.hand[0].pose.cx - 36; pointer.py = obj_game.human.hand[0].pose.cy - 20; }, undefined);
        }, _round);
        add_wait(1);
        add(function() { dev_check("two cards placed", array_length(obj_game.pending) == 2); });
        if (_round == 0)
        {
            add(function() { pointer.px = obj_game.pending[0].pose.cx; pointer.py = obj_game.pending[0].pose.cy; });
            add_wait(2);
            add_right(true);
            add_wait(1);
            add_right(false);
            add_wait(2);
            add(function() { dev_check("right click returns one card", array_length(obj_game.pending) == 1 && array_length(obj_game.human.hand) == HAND_SIZE - 1); });
            add(function() { pointer.px = obj_game.pending[0].pose.cx; pointer.py = obj_game.pending[0].pose.cy; });
            add_right(true);
            add_wait(1);
            add_right(false);
        }
        else
        {
            add(function()
            {
                var _a = obj_game.pending[0].pose;
                var _b = obj_game.pending[1].pose;
                pointer.px = _a.cx + (_a.cx - _b.cx) * 2;
                pointer.py = _a.cy + (_a.cy - _b.cy) * 2;
                sweep_to = { px : _b.cx + (_b.cx - _a.cx) * 2, py : _b.cy + (_b.cy - _a.cy) * 2 };
            });
            add_right(true);
            add_wait(1);
            add(function() { dev_check("right button beside the cards returns none", array_length(obj_game.pending) == 2); });
            add(function() { pointer.px = sweep_to.px; pointer.py = sweep_to.py; });
            add_wait(1);
            add_right(false);
        }
        add_wait(30);
        add(function() { dev_check("right button returned the cards", array_length(obj_game.pending) == 0 && array_length(obj_game.human.hand) == HAND_SIZE); });
    }

    // Sorting
    add_click(obj_game.suit_button.px, obj_game.suit_button.py);
    add_wait(30);
    add(function()
    {
        var _hand = obj_game.human.hand;
        var _sorted = true;
        for (var _i = 1; _i < HAND_SIZE; _i++) if (_hand[_i].suit * 100 + _hand[_i].rank > _hand[_i - 1].suit * 100 + _hand[_i - 1].rank) _sorted = false;
        dev_check("suit button sorts by suit", _sorted);
    });
    add_shot("sorted_suit");
    add_click(obj_game.rank_button.px, obj_game.rank_button.py);
    add_wait(30);
    add(function()
    {
        var _hand = obj_game.human.hand;
        var _sorted = true;
        for (var _i = 1; _i < HAND_SIZE; _i++) if (_hand[_i].rank > _hand[_i - 1].rank) _sorted = false;
        dev_check("rank button sorts by rank", _sorted);
        first_card = _hand[0];
    });
    add_shot("sorted_rank");

    // The hand opens a gap, and the card lands in it
    add(function()
    {
        repeat (1) add_front(function() { dev_check("the hand opens a gap", obj_game.drag_at == 4
            && obj_game.human.hand[5].pose.cx - obj_game.human.hand[4].pose.cx > 130); }, undefined);
        repeat (25) add_front(function() {}, undefined);
        add_front(function() { pointer.px = get_fan_target(obj_game.seats[0], true, 4, HAND_SIZE).cx + 8; pointer.py = HAND_TOP + 70; }, undefined);
        repeat (2) add_front(function() {}, undefined);
        add_front(function() { pointer.pressed = true; pointer.held = true; }, undefined);
        repeat (12) add_front(function() {}, undefined);
        add_front(function() { pointer.px = first_card.pose.cx - 36; pointer.py = first_card.pose.cy - 20; }, undefined);
    });
    add_wait(1);
    add_shot("hand_gap");
    add_release();
    add_wait(30);
    add(function() { dev_check("the card lands in the gap", obj_game.human.hand[4] == first_card); });

    // Selecting cards to discard
    // Check on the first frame after the press, before a fast bounce fades.
    add_move(obj_game.discard_button.px, obj_game.discard_button.py);
    add_press();
    add(function() { dev_check("the gray discard button points at the cards", obj_game.human.hand[0].pose.pop > 0 && obj_game.phase == PHASE.HUMAN); });
    add_release();
    add(function()
    {
        dev_check("nothing is selected at first", array_length(obj_game.selected) == 0 && !obj_game.discard_button.enabled);
        for (var _i = 0; _i < HAND_SIZE; _i++) add_card_click(obj_game.human.hand[_i]);
        add_move(683, 300);
        add_wait(30);
        add(function()
        {
            var _hand = obj_game.human.hand;
            var _raised = _hand[4].pose.cy - get_fan_target(obj_game.seats[0], true, 4, HAND_SIZE).cy;
            dev_check("clicks select up to 5 cards", array_length(obj_game.selected) == 5 && !array_contains(obj_game.selected, _hand[5]));
            dev_check("selected cards sit higher", _raised < -24 && abs(_hand[5].pose.cy - get_fan_target(obj_game.seats[0], true, 5, HAND_SIZE).cy) < 3);
        });
        add_shot("discard_selected");
        add_card_click(obj_game.human.hand[1]);
        add(function() { dev_check("a second click deselects", array_length(obj_game.selected) == 4 && !array_contains(obj_game.selected, obj_game.human.hand[1])); });

        // Dragging a selected card, then one that is not, keeps both as they were
        first_card = obj_game.human.hand[0];
        other_card = obj_game.human.hand[1];
        add_reorder(first_card, 5);
        add_shot("discard_drag");
        add_release();
        add_wait(30);
        add(function() { dev_check("dragging keeps a card selected", obj_game.human.hand[5] == first_card && array_contains(obj_game.selected, first_card)); });
        add_reorder(other_card, 3);
        add_release();
        add_wait(30);
        add(function() { dev_check("dragging does not select", obj_game.human.hand[3] == other_card && !array_contains(obj_game.selected, other_card)); });

        // Two quick clicks on one card undo each other and leave its neighbors alone
        add_point_at(other_card);
        add_wait(12);
        add_press();
        add_release();
        add_wait(4);
        add_press();
        add_release();
        add_wait(20);
        add(function() { dev_check("a quick double click changes nothing", array_length(obj_game.selected) == 4 && !array_contains(obj_game.selected, other_card)); });

        // Raised cards reach above the hand, and can be dragged along it by that edge too
        add_point_at(first_card);
        add_wait(12);
        add(function() { pointer.px = first_card.pose.cx - 36; pointer.py = first_card.pose.cy - 74; });
        add_press();
        add_wait(2);
        add(function()
        {
            dev_check("grabbed above the hand", pointer.py < HAND_TOP && obj_game.drag_card == first_card);
            pointer.px = get_fan_target(obj_game.seats[0], true, 2, HAND_SIZE).cx + 8;
        });
        add_wait(20);
        add(function() { dev_check("the top edge opens a gap too", obj_game.drag_at == 2); });
        add_release();
        add_wait(30);
        add(function() { dev_check("a card dragged by its top edge moves", obj_game.human.hand[2] == first_card && array_contains(obj_game.selected, first_card)); });

        // Selected cards can be played too, which deselects them for good
        add_card_drag(first_card, test_slot);
        add_release();
        add_wait(20);
        add(function() { dev_check("playing a card deselects it", array_length(obj_game.pending) == 1 && array_length(obj_game.selected) == 3 && !array_contains(obj_game.selected, first_card)); });
        add(function() { pointer.px = first_card.pose.cx; pointer.py = first_card.pose.cy; });
        add_right(true);
        add_wait(1);
        add_right(false);
        add_wait(30);
        add(function()
        {
            dev_check("a returned card stays deselected", array_length(obj_game.pending) == 0 && array_length(obj_game.selected) == 3 && !array_contains(obj_game.selected, first_card));
        });
        for (var _i = 2; _i < 5; _i++) add_card_click(obj_game.human.hand[_i]);
        add(function() { dev_check("everything is deselected", array_length(obj_game.selected) == 0 && obj_game.phase == PHASE.HUMAN); });
    });
};

wait_for_ai_discard = function(_data)
{
    if (obj_game.phase == PHASE.AI) add_front(wait_for_ai_discard, _data);
};

/// Wait through the swap animation without assuming a particular frame rate.
wait_for_swap = function(_data)
{
    if (obj_game.phase == PHASE.BUSY)
    {
        add_front(wait_for_swap, _data);
        return;
    }
    dev_check("same player resumes with a fresh search", obj_game.match.turn == _data.seat
        && obj_game.active_player == _data.seat && obj_game.search != _data.search
        && array_equals(obj_game.search.hand, obj_game.match.current().hand));
    if (_data.seat != 0)
    {
        var _player = obj_game.match.players[_data.seat];
        dev_check("a stuck AI swaps once and refills before deciding again", array_length(_player.discards) == _data.before + 1
            && array_length(_player.hand) == HAND_SIZE && obj_game.skip_signs[_data.seat] == 0);
    }
};

/// Swap twice, then play or pass on the same turn.
add_discard = function()
{
    var _hand = obj_game.human.hand;
    var _slot = obj_game.match.board.get_open_slots([])[0];
    returning = _hand[6];
    add(function(_slot) { obj_game.board_camera.show_cards([_slot]); }, _slot);
    add_wait(50);
    add_card_drag(returning, _slot);
    add_release();
    add_wait(12);
    add(function() { dev_check("a card waits on the board", array_length(obj_game.pending) == 1); });
    for (var _i = 0; _i < 3; _i++) add_card_click(_hand[_i]);
    add(function()
    {
        thrown = array_concat(obj_game.selected, []);
        deck_before = array_length(obj_game.human.deck);
        dev_check("three cards selected", array_length(thrown) == 3);
    });
    add_move(obj_game.discard_button.px, obj_game.discard_button.py);
    add_wait(20);
    add(function() { dev_check("the discard button is ready", obj_game.discard_button.enabled && obj_game.discard_button.hover > 0.9); });
    add_shot("discard_hover");
    add_click(obj_game.discard_button.px, obj_game.discard_button.py);
    add_shot("discard_fly");
    add(function()
    {
        var _player = obj_game.human;
        dev_check("discarding swaps the cards and keeps the turn", array_length(obj_game.selected) == 0 && obj_game.match.turn == 0
            && array_equals(_player.discards, thrown) && array_length(_player.hand) == HAND_SIZE && dev_audit(obj_game.match) == "");
        dev_check("the card on the board came back", array_length(obj_game.pending) == 0 && array_contains(_player.hand, returning));
    });
    add_wait(25);
    add_shot("discard_draw");
    add_wait(30);
    add_shot("discard_pile");
    add(wait_for_swap, { seat : 0, search : obj_game.search });
    add(function()
    {
        var _camera = obj_game.board_camera;
        var _seat = obj_game.seats[0];
        dev_check("the discard pile covers slots", obj_game.is_slot_covered({ col : round(_camera.to_col(_seat.discard_x)), row : round(_camera.to_row(_seat.discard_y)) }));
        add_card_click(array_last(obj_game.human.hand));
        add_click(obj_game.discard_button.px, obj_game.discard_button.py);
        add(wait_for_swap, { seat : 0, search : obj_game.search });
        add(function()
        {
            dev_check("two swaps cost four cards and no turn", obj_game.phase == PHASE.HUMAN
                && array_length(obj_game.human.discards) == 4 && array_length(obj_game.human.deck) == deck_before - 4
                && dev_audit(obj_game.match) == "");
            add_shot("discard_again");
            if (obj_game.search.finish().has_moves()) add_best_move();
            else add_click(obj_game.pass_button.px, obj_game.pass_button.py);
            add(function() { dev_check("play or pass after swapping advances once", obj_game.match.turn == 1); });
        });
    });
};
