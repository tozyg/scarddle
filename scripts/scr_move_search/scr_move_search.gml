// Finds every legal play for a hand. Used by the AI, and to know when a player is stuck.

#macro AI_DRAW_SAMPLES 8
#macro AI_CARD_COST 20   // approximate future points lost by throwing away one card

/// The work is split up so a turn never freezes the game: call step() each frame until it returns true.
/// Cards still being placed this turn are ignored, so the player can move them during a search.
/// @param {Struct.Board} _board must not contain pending cards when the search is created
/// @param {Array<Struct.Card>} _hand
function MoveSearch(_board, _hand) constructor
{
    board = _board;
    hand = array_concat(_hand, []);
    hand_count = array_length(hand);
    moves = [];                 // the best arrangement for each stretch of slots: { cards, slots, points }
    anchors = [];               // empty slots touching a card; every play covers at least one
    next_anchor = 0;
    seen = {};
    masks = array_create(MAX_PLAY + 1);         // subsets of the hand as bit masks, by size
    hand_only = array_create(MAX_PLAY + 1);     // the subsets that are a poker hand on their own

    for (var _i = 0; _i <= MAX_PLAY; _i++)
    {
        masks[_i] = [];
        hand_only[_i] = [];
    }
    for (var _mask = 1; _mask < (1 << hand_count); _mask++)
    {
        var _ranks = [];
        var _suits = [];
        for (var _i = 0; _i < hand_count; _i++)
        {
            if (_mask & (1 << _i))
            {
                array_push(_ranks, hand[_i].rank);
                array_push(_suits, hand[_i].suit);
            }
        }
        var _size = array_length(_ranks);
        if (_size > MAX_PLAY) continue;
        array_push(masks[_size], _mask);
        if (is_poker_hand(_ranks, _suits)) array_push(hand_only[_size], _mask);
    }

    if (hand_count > 0)
    {
        if (board.is_empty()) array_push(anchors, { col : 0, row : 0 });
        else anchors = board.get_open_slots([]);
    }

    static get_locked = function(_col, _row)
    {
        var _card = board.get(_col, _row);
        return (_card != undefined && _card.pending) ? undefined : _card;
    }

    /// Searches for up to this many microseconds. Returns true when finished.
    static step = function(_budget)
    {
        var _stop = get_timer() + _budget;
        while (next_anchor < array_length(anchors))
        {
            search_anchor(anchors[next_anchor]);
            next_anchor++;
            if (get_timer() >= _stop) break;
        }
        return is_done();
    }

    static finish = function()
    {
        while (!is_done()) step(1000000);
        return self;
    }

    static is_done = function()
    {
        return next_anchor >= array_length(anchors);
    }

    static has_moves = function()
    {
        return array_length(moves) > 0;
    }

    static choose_move = function()
    {
        var _best = undefined;
        for (var _i = 0; _i < array_length(moves); _i++)
        {
            var _move = moves[_i];
            if (_best == undefined || _move.points > _best.points
                || (_move.points == _best.points && array_length(_move.cards) < array_length(_best.cards))) _best = _move;
        }
        return _best;
    }

    /// Tries every stretch of 2 to 5 slots, across and down, that covers the anchor.
    static search_anchor = function(_anchor)
    {
        for (var _dir = 0; _dir < 2; _dir++)
        {
            var _dc = 1 - _dir;
            var _dr = _dir;
            for (var _length = 2; _length <= MAX_RUN; _length++)
            {
                for (var _back = 0; _back < _length; _back++)
                {
                    var _col = _anchor.col - _dc * _back;
                    var _row = _anchor.row - _dr * _back;
                    // The stretch has to be the whole line of touching cards once played
                    if (get_locked(_col - _dc, _row - _dr) != undefined) continue;
                    if (get_locked(_col + _dc * _length, _row + _dr * _length) != undefined) continue;

                    var _key = $"{_dir},{_length},{_col},{_row}";
                    if (variable_struct_exists(seen, _key)) continue;
                    seen[$ _key] = true;
                    search_stretch(_col, _row, _dc, _dr, _length);
                }
            }
        }
    }

    static search_stretch = function(_col, _row, _dc, _dr, _length)
    {
        if (abs(_col) > board.radius || abs(_row) > board.radius) return;
        if (abs(_col + _dc * _length) > board.radius || abs(_row + _dr * _length) > board.radius) return;

        var _slots = [];
        var _ranks = [];
        var _suits = [];
        var _fixed_points = 0;
        for (var _i = 0; _i < _length; _i++)
        {
            var _card = get_locked(_col + _dc * _i, _row + _dr * _i);
            if (_card == undefined)
            {
                array_push(_slots, { col : _col + _dc * _i, row : _row + _dr * _i });
            }
            else
            {
                array_push(_ranks, _card.rank);
                array_push(_suits, _card.suit);
                _fixed_points += _card.rank;
            }
        }

        var _count = array_length(_slots);
        if (_count == 0 || _count > hand_count) return;

        var _fixed_count = array_length(_ranks);
        var _subsets = (_fixed_count == 0) ? hand_only[_count] : masks[_count];
        gains = undefined;
        best_points = -1;
        best_order = undefined;
        order = array_create(_count, 0);

        for (var _i = 0; _i < array_length(_subsets); _i++)
        {
            var _mask = _subsets[_i];
            if (_fixed_count > 0)
            {
                array_resize(_ranks, _fixed_count);
                array_resize(_suits, _fixed_count);
                for (var _j = 0; _j < hand_count; _j++)
                {
                    if (_mask & (1 << _j))
                    {
                        array_push(_ranks, hand[_j].rank);
                        array_push(_suits, hand[_j].suit);
                    }
                }
                if (!is_poker_hand(_ranks, _suits)) continue;
            }

            if (gains == undefined)
            {
                gains = [];
                for (var _j = 0; _j < _count; _j++) array_push(gains, get_gains(_slots[_j], _dr, _dc));
            }
            arrange(0, _count, _mask, _fixed_points);
        }

        if (best_order == undefined) return;
        var _cards = [];
        for (var _i = 0; _i < _count; _i++) array_push(_cards, hand[best_order[_i]]);
        array_push(moves, { cards : _cards, slots : _slots, points : best_points });
    }

    /// Points each hand card would add in a slot, crossing line included, or -1 where it breaks that line.
    static get_gains = function(_slot, _dc, _dr)
    {
        var _ranks = [];
        var _suits = [];
        var _crossing = 0;
        for (var _side = -1; _side <= 1; _side += 2)
        {
            var _col = _slot.col + _dc * _side;
            var _row = _slot.row + _dr * _side;
            var _card = get_locked(_col, _row);
            while (_card != undefined)
            {
                array_push(_ranks, _card.rank);
                array_push(_suits, _card.suit);
                _crossing += _card.rank;
                _col += _dc * _side;
                _row += _dr * _side;
                _card = get_locked(_col, _row);
            }
        }

        var _multiplier = slot_multiplier(_slot.col, _slot.row);
        var _last = array_length(_ranks);
        var _gains = array_create(hand_count, -1);
        for (var _i = 0; _i < hand_count; _i++)
        {
            var _points = hand[_i].rank * _multiplier;
            if (_last == 0)
            {
                _gains[_i] = _points;
                continue;
            }
            _ranks[_last] = hand[_i].rank;
            _suits[_last] = hand[_i].suit;
            if (is_poker_hand(_ranks, _suits)) _gains[_i] = _points * 2 + _crossing;
        }
        return _gains;
    }

    /// Tries the chosen cards in every order and keeps the most valuable one.
    static arrange = function(_at, _count, _mask, _points)
    {
        if (_at == _count)
        {
            if (_points > best_points)
            {
                best_points = _points;
                best_order = array_concat(order, []);
            }
            return;
        }
        for (var _i = 0; _i < hand_count; _i++)
        {
            if (!(_mask & (1 << _i)) || gains[_at][_i] < 0) continue;
            order[_at] = _i;
            arrange(_at + 1, _count, _mask & ~(1 << _i), _points + gains[_at][_i]);
        }
    }
}

/// Keep a guaranteed play, pairs, near flushes and high cards. Swap one card at a
/// time so a useful draw can be played immediately without spending another card.
function choose_discard(_hand, _move)
{
    var _pick = undefined;
    var _lowest = infinity;
    for (var _i = 0; _i < array_length(_hand); _i++)
    {
        var _card = _hand[_i];
        if (_move != undefined && array_contains(_move.cards, _card)) continue;
        var _same_rank = 0;
        var _same_suit = 0;
        for (var _j = 0; _j < array_length(_hand); _j++)
        {
            _same_rank += _hand[_j].rank == _card.rank;
            _same_suit += _hand[_j].suit == _card.suit;
        }
        var _worth = _card.rank / 14 + (_same_rank - 1) * 2 + (_same_suit >= 4);
        if (_worth < _lowest)
        {
            _pick = _card;
            _lowest = _worth;
        }
    }
    return _pick;
}

/// Given a finished search, decide whether one swap is worth more than playing now.
/// Use the same time-sliced legal move search for hypothetical hands as for real ones.
function AiDecision(_search, _player, _swapped = false) constructor
{
    move = _search.choose_move();
    discard_card = undefined;
    trials = 0;
    trial = undefined;
    gain = 0;
    var _remaining = array_length(_player.deck);
    if (_player.get_discard_limit() > 0)
    {
        // Try to get unstuck once. After a miss, consider waiting for the board
        // to change instead of repeatedly spending cards on a poor draw.
        if (move == undefined && !_swapped) discard_card = choose_discard(_search.hand, move);
        else if (move == undefined || move.points < min(2, array_length(move.cards)) * AI_CARD_COST)
        {
            candidate = choose_discard(_search.hand, move);
            board = _search.board;
            kept = array_concat(_search.hand, []);
            array_delete(kept, array_get_index(kept, candidate), 1);
            // Sample across ranks, independent of the actual draw order. Try every
            // possible draw once the deck is small, and value the last refills more.
            pool = array_concat(_player.deck, []);
            array_sort(pool, function(_a, _b) { return (_a.rank - _b.rank) * 4 + _a.suit - _b.suit; });
            trials = min(AI_DRAW_SAMPLES, _remaining);
            cost = AI_CARD_COST * (1 + 1 / _remaining);
            index = 0;
        }
    }

    static step = function(_budget)
    {
        if (trials == 0) return true;
        var _stop = get_timer() + _budget;
        while (index < trials)
        {
            if (trial == undefined)
            {
                var _at = floor((index + 0.5) * array_length(pool) / trials);
                trial = new MoveSearch(board, array_concat(kept, [pool[_at]]));
            }
            if (!trial.step(_stop - get_timer())) return false;
            var _upgrade = trial.choose_move();
            if (move == undefined)
            {
                if (_upgrade != undefined) gain += _upgrade.points;
            }
            else
            {
                // A larger play also spends more of the deck. Discount the extra
                // cards, but less than a discard because they score on this turn.
                var _extra = array_length(_upgrade.cards) - array_length(move.cards);
                gain += max(0, _upgrade.points - move.points - _extra * AI_CARD_COST * 0.5);
            }
            trial = undefined;
            index++;
            if (get_timer() >= _stop) return false;
        }
        if (gain > cost * trials) discard_card = candidate;
        return true;
    }
}
