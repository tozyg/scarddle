// Automated checks. They only run when the SCARDDLE_TEST environment variable is set before launch:
//   rules   checks poker hands, placement and scoring, then exits
//   sim     plays whole AI matches without drawing, logs how they went, then exits
//   ui      plays a match through the real mouse input and saves screenshots, then exits
// SCARDDLE_PLAYERS (2 to 4) sets the table size for sim and ui, SCARDDLE_SEED the random seed.
// Results go to the debug log, each line starting with TEST.

function dev_test_boot()
{
    static _booted = false;
    if (_booted) return;
    _booted = true;

    var _mode = environment_get_variable("SCARDDLE_TEST");
    if (_mode == "") return;

    var _seed = environment_get_variable("SCARDDLE_SEED");
    if (_seed != "") random_set_seed(real(_seed));
    var _players = environment_get_variable("SCARDDLE_PLAYERS");
    _players = (_players == "") ? 4 : clamp(real(_players), 2, 4);

    if (_mode == "rules") dev_test_rules();
    else if (_mode == "sim") dev_test_sim(_players);
    else if (_mode == "ui")
    {
        global.dev_players = _players;
        instance_create_depth(0, 0, 0, obj_dev_driver);
        return;
    }
    game_end();
}

function dev_log(_text)
{
    show_debug_message($"TEST {_text}");
}

function dev_check(_name, _is_true)
{
    static _failed = 0;
    if (!_is_true) _failed++;
    dev_log($"{_is_true ? "pass" : "FAIL"} {_name}");
    return _failed;
}

/// Makes a card from text such as "10h" or "as" (suits: h, s, d, c).
function dev_card(_text, _owner = 0)
{
    var _suit = string_pos(string_char_at(_text, string_length(_text)), "hsdc") - 1;
    var _name = string_copy(_text, 1, string_length(_text) - 1);
    var _rank = array_get_index(["2", "3", "4", "5", "6", "7", "8", "9", "10", "j", "q", "k", "a"], _name);
    return new Card(_suit * 13 + _rank, _owner);
}

function dev_hand(_text)
{
    return array_map(string_split(_text, " ", true), function(_name) { return dev_card(_name); });
}

/// Puts cards on the board in a line without locking them. Returns them.
function dev_put(_board, _text, _col, _row, _dc, _dr)
{
    var _cards = dev_hand(_text);
    for (var _i = 0; _i < array_length(_cards); _i++) _board.put(_cards[_i], _col + _dc * _i, _row + _dr * _i);
    return _cards;
}

function dev_lock(_board, _cards)
{
    for (var _i = 0; _i < array_length(_cards); _i++) _board.lock(_cards[_i]);
}

function dev_test_rules()
{
    var _default = settings_from_json("").animation_speed;
    dev_check("missing and malformed settings use defaults", settings_from_json("{}").animation_speed == _default
        && settings_from_json("{broken").animation_speed == _default && settings_from_json("[]").animation_speed == _default);
    dev_check("unsupported settings use defaults", settings_from_json("{\"animation_speed\":3}").animation_speed == _default
        && settings_from_json("{\"animation_speed\":\"2\"}").animation_speed == _default);
    dev_check("saved settings restore game speed", settings_from_json("{\"animation_speed\":1.5}").animation_speed == 1.5);

    var _good = ["kh ks", "3h 3s 3d", "9h 9s 9d 9c", "4h 4s js jd", "js 4h jd 4s", "2h 9h 5h kh 7h",
        "5h 6s 7d 8c 9h", "9h 5h 7d 8c 6s", "ah 2s 3d 4c 5h", "10h js qd kc ah", "10h 10s 10d 2c 2h",
        "2c 10h 10s 2h 10d", "7h 7s 7d 7c 7h", "8h 8h 3h 3h 9h"];
    for (var _i = 0; _i < array_length(_good); _i++) dev_check($"hand {_good[_i]}", cards_are_poker_hand(dev_hand(_good[_i])));
    var _bad = ["kh", "kh qs", "3h 3s 4d", "9h 9s 9d 2c", "4h 5h 6h 7h", "4h 5s 6d", "9h 9s 9d 9c 2h",
        "kh ks 2d 3c 4h", "qh ks ad 2c 3h", "5h 6s 7d 8c 10h", "2h 2s 3d 3c 9h", "2h 9h 5h kh 7s", "4h 4s 4d 5c 6c"];
    for (var _i = 0; _i < array_length(_bad); _i++) dev_check($"not a hand {_bad[_i]}", !cards_are_poker_hand(dev_hand(_bad[_i])));

    dev_check("multipliers", slot_multiplier(0, 0) == 1 && slot_multiplier(1, 0) == 1 && slot_multiplier(2, 0) == 1
        && slot_multiplier(3, 0) == 2 && slot_multiplier(0, -6) == 3 && slot_multiplier(1, 1) == 1
        && slot_multiplier(-2, 2) == 2 && slot_multiplier(3, 3) == 1 && slot_multiplier(4, -4) == 3
        && slot_multiplier(3, 6) == 1 && slot_multiplier(3, 1) == 1);

    // Opening play
    var _board = new Board(2);
    dev_check("only the center is open at first", array_length(_board.get_open_slots([])) == 1 && _board.can_place(0, 0, []));
    var _cards = dev_put(_board, "kh ks", 1, 0, 1, 0);
    var _off_center = _board.evaluate(_cards);
    dev_check("opening must cover the center", !_off_center.valid && _off_center.misses_center);
    _board.take(_cards[0]);
    _board.take(_cards[1]);
    _cards = dev_put(_board, "kh ks", 0, 0, 1, 0);
    var _result = _board.evaluate(_cards);
    dev_check("opening pair scores 13 + 13", _result.valid && _result.total == 26);
    dev_lock(_board, _cards);

    // Crossing an existing card
    _cards = dev_put(_board, "kd", 0, 1, 1, 0);
    _result = _board.evaluate(_cards);
    dev_check("pair down from a king scores 13 + 13", _result.valid && _result.total == 26);
    _board.take(_cards[0]);

    // Extending the line
    _cards = dev_put(_board, "kc", 2, 0, 1, 0);
    _result = _board.evaluate(_cards);
    dev_check("three kings score 13x3", _result.valid && _result.total == 39);
    dev_lock(_board, _cards);

    // A multiplier only counts for the card landing on it, and only on that turn
    _cards = dev_put(_board, "kh", 3, 0, 1, 0);
    _result = _board.evaluate(_cards);
    dev_check("a multiplier leaves the rest of the hand alone", _result.valid && _result.total == 13 * 3 + 13 * 2);
    dev_lock(_board, _cards);
    _cards = dev_put(_board, "ks", 3, 1, 1, 0);
    _result = _board.evaluate(_cards);
    dev_check("a used multiplier no longer counts", _result.valid && _result.total == 26);
    _board.take(_cards[0]);

    // Touching a neighbor without making a hand with it
    _cards = dev_put(_board, "kd 5h", 0, 1, 1, 0);
    _result = _board.evaluate(_cards);
    dev_check("bad crossing line is refused", !_result.valid && array_length(_result.wrong) > 0);
    _board.take(_cards[0]);
    _board.take(_cards[1]);

    // One card finishing two hands at once: (1,1) sits under a king and beside a king
    _cards = dev_put(_board, "kd", 0, 1, 1, 0);
    dev_lock(_board, _cards);
    _cards = dev_put(_board, "kh", 1, 1, 1, 0);
    _result = _board.evaluate(_cards);
    dev_check("two hands from one card both score", _result.valid && _result.total == 26 * 2 && array_length(_result.runs) == 2);
    _board.take(_cards[0]);

    // Gaps, detached cards and crooked lines
    _cards = array_concat(dev_put(_board, "kd", 0, 2, 1, 0), dev_put(_board, "ks", 0, 4, 1, 0));
    dev_check("gap is refused", !_board.evaluate(_cards).valid);
    _board.take(_cards[0]);
    _board.take(_cards[1]);
    _cards = dev_put(_board, "3d 3s", 7, 7, 1, 0);
    dev_check("detached hand is refused", !_board.evaluate(_cards).valid);
    _board.take(_cards[0]);
    _board.take(_cards[1]);
    _cards = array_concat(dev_put(_board, "kd", 0, 2, 1, 0), dev_put(_board, "ks", 4, 0, 1, 0));
    dev_check("cards off the shared line are refused", !_board.evaluate(_cards).valid);
    _board.take(_cards[0]);
    _board.take(_cards[1]);

    // Passing: a player with a legal play declines twice while the other one is stuck
    var _match = new Match(2);
    _match.deal(0);
    repeat (2)
    {
        _match.pass(false);
        _match.pass(true);
    }
    dev_check("double pass redeals while decks have cards", _match.needs_redeal && !_match.is_over);
    _match = new Match(2);
    _match.deal(0);
    repeat (2) _match.pass(true);
    dev_check("everyone stuck redeals", _match.needs_redeal && !_match.is_over);
    _match = new Match(2);
    _match.deal(0);
    _match.players[0].deck = [];
    _match.players[1].deck = [];
    repeat (3) _match.pass(false);
    dev_check("three passes do not end a two-player match", !_match.is_over);
    _match.pass(false);
    dev_check("double pass ends the match once decks are empty", _match.is_over);

    // Discard repeatedly, including replacements, then spend the turn normally.
    _match = new Match(2);
    _match.deal(1);
    _match.pass(true);
    var _player = _match.players[0];
    var _swapped = array_concat(_player.hand, []);
    array_resize(_swapped, 3);
    var _new = _match.discard(_swapped);
    dev_check("discarding swaps cards and keeps the turn", array_length(_new) == 3 && array_length(_player.discards) == 3
        && array_length(_player.deck) == 52 - HAND_SIZE - 3 && _match.turn == 0 && dev_audit(_match) == "");
    dev_check("a swap breaks a pass streak", _match.stuck_in_a_row == 0 && _match.passes_in_a_row == 0);
    _match.discard(_new);
    dev_check("replacement cards can be swapped again", _match.turn == 0 && _match.swapped_this_turn && _player.points == 0
        && array_length(_player.discards) == 6 && dev_audit(_match) == "");
    dev_check("duplicates and unavailable cards cannot be swapped", array_length(_match.discard([_player.hand[0], _player.hand[0]])) == 0
        && array_length(_match.discard(_new)) == 0 && dev_audit(_match) == "");
    _match.pass(true);
    dev_check("passing after swaps advances once", _match.turn == 1 && !_match.swapped_this_turn && !_match.needs_redeal && _match.stuck_in_a_row == 1);
    dev_check("up to 5 cards can be discarded", _player.get_discard_limit() == 5);
    while (array_length(_player.deck) > 2) array_push(_player.discards, array_pop(_player.deck));
    dev_check("never more discards than cards to draw", _player.get_discard_limit() == 2);
    _match.redeal();
    dev_check("a redeal leaves discards out of play", array_get_index(_player.discards, _swapped[0]) >= 0 && dev_audit(_match) == "");
    _match.pass(false);
    dev_check("cannot swap more than the deck can replace", array_length(_match.discard([_player.hand[0], _player.hand[1], _player.hand[2]])) == 0);
    _match.discard([_player.hand[0], _player.hand[1]]);
    dev_check("last draw keeps a full playable hand", _match.turn == 0 && !_match.is_over && array_length(_player.hand) == HAND_SIZE
        && _player.get_discard_limit() == 0 && array_length(_match.discard([_player.hand[0]])) == 0 && dev_audit(_match) == "");

    _board = new Board(2);
    _player.hand = dev_hand("2h 2s 3c 10d jd qd kd");
    _player.deck = dev_hand("9s ad 9d ac");
    var _search = new MoveSearch(_board, _player.hand).finish();
    var _choice = new AiDecision(_search, _player);
    while (!_choice.step(1)) {}
    dev_check("AI protects the pair and draws for a much larger play", _choice.discard_card == _player.hand[2] && _choice.move.points == 4);
    _player.deck = dev_hand("4s 5d 6h 7c");
    _choice = new AiDecision(_search, _player);
    while (!_choice.step(100000)) {}
    dev_check("AI keeps a weak play when a swap will not improve it", _choice.discard_card == undefined);
    _player.hand = dev_hand("kh ks 2d 3c 4h 9s 7d");
    dev_check("the AI keeps its pairs when stuck", choose_discard(_player.hand, undefined) == _player.hand[2]);
    _player.deck = [];
    _choice = new AiDecision(new MoveSearch(_board, _player.hand).finish(), _player);
    dev_check("AI plays from its hand with an empty deck", _choice.step(1) && _choice.discard_card == undefined && _choice.move.points == 26);
    _player.hand = dev_hand("2h 4c 7s 10d jd qd kd");
    _search = new MoveSearch(_board, _player.hand).finish();
    _player.deck = dev_hand("3c 5h 6c 8s");
    _choice = new AiDecision(_search, _player);
    dev_check("a stuck AI tries a swap", _choice.step(1) && _choice.move == undefined && _choice.discard_card == _player.hand[0]);
    _choice = new AiDecision(_search, _player, true);
    while (!_choice.step(100000)) {}
    dev_check("a stuck AI can pass instead of burning through its deck", _choice.move == undefined && _choice.discard_card == undefined);
    _player.deck = dev_hand("9s ad 9d ac");
    _choice = new AiDecision(_search, _player, true);
    while (!_choice.step(100000)) {}
    dev_check("a stuck AI swaps again for a promising draw", _choice.discard_card == _player.hand[0]);

    dev_check("a sixth card in a line has no slot", !dev_long_line().can_place(5, 0, []));

    // Zoom at the center so cursor anchoring adds no pan of its own.
    var _camera = new BoardCamera();
    _camera.goal_x = CELL_W;
    _camera.zoom_by(1, _camera.middle_x, _camera.middle_y);
    _camera.update(0, 1 / 60, _board);
    dev_check("wheel zoom uses interaction time", _camera.zoom > 1 && _camera.world_x == 0);
    var _zoom = _camera.zoom;
    _camera.update(1 / 60, 0, _board);
    dev_check("automatic camera movement uses animation time", _camera.zoom == _zoom && _camera.world_x > 0);
    dev_log($"done rules, failed: {dev_check("finished", true)}");
}

function dev_long_line()
{
    var _board = new Board(2);
    dev_lock(_board, dev_put(_board, "2h 4h 6h 8h 10h", 0, 0, 1, 0));
    return _board;
}

/// Checks everything that must stay true after each turn. Returns a description of what broke, or "".
function dev_audit(_match)
{
    var _board = _match.board;
    var _total = array_length(_board.placed);
    for (var _i = 0; _i < _match.player_count; _i++)
    {
        var _player = _match.players[_i];
        _total += array_length(_player.hand) + array_length(_player.deck) + array_length(_player.discards);
        if (array_length(_player.hand) > HAND_SIZE) return "hand too big";
        if (array_length(_player.hand) < HAND_SIZE && array_length(_player.deck) > 0) return "hand not refilled";
    }
    if (_total != 52 * _match.player_count) return $"{_total} cards in play";
    for (var _i = 0; _i < array_length(_board.placed); _i++)
    {
        var _card = _board.placed[_i];
        if (_board.get(_card.col, _card.row) != _card) return "card missing from its slot";
        for (var _dir = 0; _dir < 2; _dir++)
        {
            var _run = _board.get_run(_card.col, _card.row, 1 - _dir, _dir);
            if (array_length(_run) > 1 && !cards_are_poker_hand(_run)) return $"bad line at {_card.col},{_card.row}";
        }
    }
    return "";
}

function dev_test_sim(_players)
{
    // For paired runs use the same seed with "baseline" and "challenger".
    // Baseline always plays if possible, otherwise swaps one card until it can.
    var _compare = environment_get_variable("SCARDDLE_COMPARE");
    var _start = current_time;
    var _budget = 30000;
    var _games = 0;
    while (current_time - _start < _budget && _games < 40)
    {
        var _match = new Match(_players);
        _match.deal(irandom(_players - 1));
        var _turns = 0;
        var _passes = 0;
        var _discards = 0;
        var _optional = 0;
        var _redeals = 0;
        var _slowest = 0;
        var _best_play = 0;
        var _problem = "";
        while (!_match.is_over && _turns < 1000 && _problem == "")
        {
            var _time = get_timer();
            var _player = _match.current();
            var _search = new MoveSearch(_match.board, _player.hand).finish();
            var _baseline = _compare == "baseline" || (_compare == "challenger" && _player.index != 0);
            var _choice = new AiDecision(_search, _player, !_baseline && _match.swapped_this_turn);
            if (!_baseline)
            {
                while (!_choice.step(1000000)) {}
            }
            _slowest = max(_slowest, get_timer() - _time);
            if (_choice.discard_card != undefined)
            {
                _discards++;
                if (_search.has_moves()) _optional++;
                var _drawn = _match.discard([_choice.discard_card]);
                _problem = dev_audit(_match);
                if (_match.current() != _player || array_length(_drawn) != 1) _problem = "bad swap";
                continue;
            }
            _turns++;
            if (!_search.has_moves())
            {
                _passes++;
                _match.pass(true);
                if (_match.needs_redeal)
                {
                    _time = get_timer();
                    _match.redeal();
                    _slowest = max(_slowest, get_timer() - _time);
                    _redeals++;
                }
                continue;
            }
            var _move = _choice.move;
            for (var _i = 0; _i < array_length(_search.moves); _i++)
            {
                if (_search.moves[_i].points > _move.points) _problem = "AI passed up a higher score";
            }
            for (var _i = 0; _i < array_length(_move.cards); _i++)
            {
                _player.remove_from_hand(_move.cards[_i]);
                _match.board.put(_move.cards[_i], _move.slots[_i].col, _move.slots[_i].row);
            }
            var _result = _match.board.evaluate(_move.cards);
            if (!_result.valid) _problem = "AI made an illegal play";
            else if (_result.total != _move.points) _problem = $"AI expected {_move.points}, scored {_result.total}";
            _best_play = max(_best_play, _result.total);
            _match.commit(_move.cards, _result);
            if (_problem == "") _problem = dev_audit(_match);
        }
        if (!_match.is_over && _problem == "") _problem = "turn limit reached";
        _games++;
        var _points = array_map(_match.players, function(_player) { return _player.points; });
        var _left = array_map(_match.players, function(_player) { return array_length(_player.deck) + array_length(_player.hand); });
        var _thrown = array_map(_match.players, function(_player) { return array_length(_player.discards); });
        var _board = _match.board;
        dev_log($"game {_games} players {_players} turns {_turns} passes {_passes} discards {_discards} optional {_optional} redeals {_redeals} placed {array_length(_board.placed)} left {_left} thrown {_thrown} points {_points} best {_best_play} size {_board.max_col - _board.min_col + 1}x{_board.max_row - _board.min_row + 1} slowest_ms {_slowest div 1000} {_problem == "" ? "ok" : "FAIL " + _problem}");
    }
    dev_log($"done sim, games {_games}, seconds {(current_time - _start) div 1000}");
}
