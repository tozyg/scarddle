// Finds every legal play for a hand. Used by the AI, and to know when a player is stuck.

#macro AI_MIN_QUALITY 0.6  // the AI picks at random among plays worth at least this share of the best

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
        var _best = 0;
        for (var _i = 0; _i < array_length(moves); _i++) _best = max(_best, moves[_i].points);
        var _good = [];
        for (var _i = 0; _i < array_length(moves); _i++)
        {
            if (moves[_i].points >= _best * AI_MIN_QUALITY) array_push(_good, moves[_i]);
        }
        return _good[irandom(array_length(_good) - 1)];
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

/// Which cards an AI that has nothing to play should swap for new ones.
/// Cards that work together stay, and so do high ones, which are worth more when played.
/// Discarding instead of a weak play was tested too, but it showed no clear gain.
/// @param {Real} _limit most cards that may be discarded
function choose_discards(_hand, _limit)
{
    var _rated = [];
    for (var _i = 0; _i < array_length(_hand); _i++)
    {
        var _card = _hand[_i];
        var _same_rank = 0;
        var _same_suit = 0;
        for (var _j = 0; _j < array_length(_hand); _j++)
        {
            _same_rank += _hand[_j].rank == _card.rank;
            _same_suit += _hand[_j].suit == _card.suit;
        }
        var _worth = _card.rank / 14 + (_same_rank - 1) * 2 + (_same_suit >= 4);
        array_push(_rated, { card : _card, worth : _worth });
    }
    array_sort(_rated, function(_a, _b) { return sign(_a.worth - _b.worth); });

    var _cards = [];
    for (var _i = 0; _i < min(_limit, array_length(_rated)); _i++)
    {
        if (_i == 0 || _rated[_i].worth < 1) array_push(_cards, _rated[_i].card);
    }
    return _cards;
}
