pointer.pressed = false;
pointer.released = false;
pointer.wheel = 0;
frames++;
if (frames > 60 * 240)
{
    dev_check("finished in time", false);
    game_end();
    exit;
}

if (array_length(queue) > 0)
{
    var _action = array_shift(queue);
    _action.run(_action.data);
    exit;
}

if (room == rm_menu)
{
    if (stage == 0)
    {
        add_wait(20);
        add_shot("menu");
        add_click(obj_menu.play_button.px, obj_menu.play_button.py);
        add_move(obj_menu.get_choice_x(global.dev_players - 2), 530);
        add_wait(20);
        add_shot("menu_players");
        add_click(obj_menu.get_choice_x(global.dev_players - 2), 530);
        add_wait(75);
        add_shot("flip");
        add_wait(30);
        add_shot("flip_judged");
        stage = 1;
    }
    else if (stage == 9)
    {
        dev_log($"done ui, failed: {dev_check("home button returns to the menu", true)}");
        game_end();
    }
    exit;
}
if (!instance_exists(obj_game)) exit;

var _game = obj_game;
if (_game.phase == PHASE.OVER)
{
    global.time_scale = 4;
    pace = 1;
    if (_game.over_time < 0) exit;
    add_wait(100);
    add_shot(replayed ? "over_again" : "over");
    if (!replayed)
    {
        dev_log($"match over after {turns} human turns, audit: '{dev_audit(_game.match)}'");
        dev_check("audit at the end", dev_audit(_game.match) == "");
        replayed = true;
        add_click(_game.again_button.px, _game.again_button.py);
        add_wait(10);
        add(function()
        {
            dev_check("replay starts a new match", obj_game.phase == PHASE.INTRO && obj_game.human.points == 0);
            // One full second match is enough, so only the smallest table plays it
            if (global.dev_players > 2)
            {
                dev_log($"done ui, failed: {dev_check("finished", true)}");
                game_end();
            }
            global.time_scale = 12;
            pace = 0.25;
        });
    }
    else
    {
        add_click(_game.home_button.px, _game.home_button.py);
        stage = 9;
    }
    exit;
}

if (_game.phase != PHASE.HUMAN)
{
    if (turns == 1 && _game.phase == PHASE.AI && stage == 2) { stage = 3; add_shot("ai_turn"); }
    // Stuck AIs are rare, so make one believe it has nothing to play
    if (turns == 2 && _game.phase == PHASE.AI && stuck_ai < 0)
    {
        stuck_ai = _game.match.turn;
        _game.search.finish().moves = [];
        add_wait(45);
        add_shot("ai_discard_fly");
        add_wait(60);
        add_shot("ai_discard_pile");
        add(function()
        {
            var _player = obj_game.match.players[stuck_ai];
            dev_check("a stuck AI discards", array_length(_player.discards) > 0 && array_length(_player.hand) == HAND_SIZE
                && obj_game.skip_signs[stuck_ai] == 0);
        });
    }
    exit;
}

turns++;
if (turns == (global.dev_players > 2 ? 2 : 4))
{
    global.time_scale = 12;
    pace = 0.25;
}
dev_check($"turn {turns} audit", dev_audit(_game.match) == "");
dev_log($"info turn {turns} cards {array_length(_game.match.board.placed)} frame_ms {1000 / fps_real} at_second {current_time div 1000}");
if (turns == 1)
{
    stage = 2;
    // A card dropped on an invalid spot comes back
    add_shot("turn1_start");
    add_card_drag(_game.human.hand[3], { col : 4, row : 2 });
    add_shot("drag_invalid");
    add_release();
    add_wait(30);
    add(function() { dev_check("invalid drop returns to the hand", array_length(obj_game.human.hand) == HAND_SIZE && array_length(obj_game.pending) == 0); });

    // One card alone is not a hand, then picking it up again
    add(function()
    {
        // Finds a card and slot that make no hand, so the turn does not end here
        var _board = obj_game.match.board;
        var _slots = _board.get_open_slots([]);
        var _hand = obj_game.human.hand;
        var _lone = undefined;
        for (var _i = 0; _i < array_length(_slots) && _lone == undefined; _i++)
        {
            for (var _j = 0; _j < array_length(_hand) && _lone == undefined; _j++)
            {
                _board.put(_hand[_j], _slots[_i].col, _slots[_i].row);
                if (!_board.evaluate([_hand[_j]]).valid)
                {
                    _lone = _hand[_j];
                    test_slot = _slots[_i];
                }
                _board.take(_hand[_j]);
            }
        }
        dev_check("a lone card that is not a hand exists", _lone != undefined);
        add_card_drag(_lone, test_slot);
        add_release();
        add_wait(12);
        add(function() { dev_check("card placed", array_length(obj_game.pending) == 1); });
        add_click(obj_game.play_button.px, obj_game.play_button.py);
        add_wait(6);
        add_shot("not_a_hand");
        add(function()
        {
            dev_check("refused hand shows the message and stays", obj_game.message_time > 0 && array_length(obj_game.pending) == 1);
        });
        add_wait(90);
        add(function()
        {
            add_move(obj_game.board_camera.to_screen_x(test_slot.col), obj_game.board_camera.to_screen_y(test_slot.row));
            add_wait(3);
            add_press();
            add_move(683, HAND_TOP + 100);
            add_wait(5);
            add_release();
            add_wait(30);
            add(function() { dev_check("card picked back up", array_length(obj_game.human.hand) == HAND_SIZE); });

            // Beside the hand, slots near the bottom of the screen take cards too
            add(function() { show_slot_at(test_slot, 250, 690); });
            add_card_drag(obj_game.human.hand[0], test_slot);
            add_shot("low_slot");
            add_release();
            add_wait(15);
            add(function() { dev_check("low slot takes a card", array_length(obj_game.pending) == 1); });
            add_move(250, 690);
            add_wait(3);
            add_press();
            add_move(683, HAND_TOP + 100);
            add_wait(5);
            add_release();
            add_wait(30);
            add(function() { dev_check("card picked up from a low slot", array_length(obj_game.human.hand) == HAND_SIZE && array_length(obj_game.pending) == 0); });

            // Clicking a raised card without dragging it must not play it on the slot behind it
            // This is the card right of the middle, as the one dragged here is in the middle itself
            add_click(769, HAND_TOP + 80);
            add_wait(20);
            add(function() { dev_check("a click selects", array_length(obj_game.selected) == 1); });
            add_covered_drop("raised card", test_slot, 720, HAND_TOP - 5, HAND_TOP - 5);
            add_move(769, HAND_TOP + 80);
            add_wait(20);
            add(function() { show_slot_at(test_slot, 769, HAND_TOP - 15); pointer.py = HAND_TOP - 8; });
            add_wait(2);
            add_press();
            add_wait(2);
            add(function() { dev_check("raised card is held", obj_game.drag_card != undefined); });
            add_release();
            add_wait(20);
            add(function() { dev_check("plain click does not play a card", array_length(obj_game.pending) == 0 && array_length(obj_game.selected) == 0); });

            // Slots hidden behind something never take a card
            for (var _i = 0; _i < array_length(obj_game.table_buttons); _i++)
            {
                var _button = obj_game.table_buttons[_i];
                add_covered_drop($"button {_i}", test_slot, _button.px, _button.py, _button.py);
            }
            add_covered_drop("deck", test_slot, obj_game.seats[0].deck_x, obj_game.seats[0].deck_y, obj_game.seats[0].deck_y);
            add_covered_drop("hand", test_slot, 683, HAND_TOP + 30, HAND_TOP - 14);

            add(function()
            {
                obj_game.board_camera.goal_zoom = 1;
                obj_game.board_camera.goal_x = 0;
                obj_game.board_camera.goal_y = 0;
            });
            add_wait(60);
            add_control_tests();

            // The hint for an opening hand that misses the free slot
            add(function() { show_slot_at({ col : 0, row : 0 }, 500, 300); obj_game.center_time = 1.4; });
            add_wait(8);
            add_shot("center_hint");

            // Zoom and pan limits
            repeat (20) add_wheel(1);
            add_wait(60);
            add(function() { dev_check("zoom in stops", obj_game.board_camera.zoom == BoardCamera.max_zoom); });
            add_shot("zoom_in");
            repeat (30) add_wheel(-1);
            add_wait(90);
            add(function() { dev_check("zoom out stops", obj_game.board_camera.zoom == BoardCamera.min_zoom); });
            add_shot("zoom_out");
            repeat (6)
            {
                add_move(1100, 560);
                add_press();
                add_wait(1);
                add_move(250, 150);
                add_wait(2);
                add(function() { held_x = obj_game.board_camera.world_x; });
                add_release();
            }
            add_wait(80);
            add_shot("pan_limit");
            add(function()
            {
                var _camera = obj_game.board_camera;
                dev_check("pan stops at the limit", _camera.world_x == (obj_game.match.board.max_col + 5) * CELL_W);
                dev_check("the view does not glide back", held_x == _camera.world_x);
                _camera.goal_x = 0;
                _camera.goal_y = 0;
                _camera.goal_zoom = 1;
            });
            add_wait(90);
            add(function()
            {
                if (obj_game.search.finish().has_moves()) add_best_move();
                else add_click(obj_game.pass_button.px, obj_game.pass_button.py);
            });
        });
    });
    exit;
}

if (turns == 3 && !redealt)
{
    // Being stuck together is rare, so force the redeal once. The same player's turn then starts over.
    redealt = true;
    turns--;
    _game.phase = PHASE.BUSY;
    _game.collect_hands();
    add_wait(30);
    add_shot("redeal_collect");
    add_wait(45);
    add_shot("redeal_deal");
    add_wait(70);
    add(function()
    {
        dev_check("redeal gives everyone a full hand", array_length(obj_game.human.hand) == HAND_SIZE && dev_audit(obj_game.match) == "");
    });
    exit;
}

if (turns == 2) add_discard();
else if (_game.search.finish().has_moves()) add_best_move();
else
{
    add_wait(20);
    add_shot($"stuck{turns}");
    add_click(_game.pass_button.px, _game.pass_button.py);
}
add_wait(4);
if (turns mod 6 == 0) add_shot($"mid{turns}");
