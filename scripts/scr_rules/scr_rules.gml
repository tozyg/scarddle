// Rules that never touch the screen: cards, poker hands and the board.

#macro HAND_SIZE 7
#macro MAX_PLAY 5      // most cards a player can place in one turn
#macro MAX_RUN 5       // longest line of touching cards, since a poker hand has at most 5
#macro MAX_DISCARD 5   // most cards a player can swap in one turn
#macro MULT_GAP_STRAIGHT 3     // every 3rd slot across and down from the center is a multiplier
#macro MULT_GAP_DIAGONAL 2     // and every 2nd slot along the diagonals

/// @param {Real} _face 0..51, suit * 13 + (rank - 2)
/// @param {Real} _owner index of the player who owns the card
function Card(_face, _owner) constructor
{
    face = _face;
    suit = _face div 13;
    rank = _face mod 13 + 2;    // 2..14 (jack 11, queen 12, king 13, ace 14); also its points
    owner = _owner;
    col = 0;
    row = 0;
    pending = false;            // on the board, but its turn has not been played yet
    pose = new CardPose();
}

/// Every card in the line has to be part of the hand, so there are no kickers and no "high card".
/// Order along the line does not matter.
/// @param {Array<Real>} _ranks
/// @param {Array<Real>} _suits
function is_poker_hand(_ranks, _suits)
{
    var _count = array_length(_ranks);
    if (_count < 2 || _count > 5) return false;

    // How many cards share the first card's rank, and whether all the others share one too
    var _first = _ranks[0];
    var _same = 1;
    var _other = -1;
    var _others_match = true;
    for (var _i = 1; _i < _count; _i++)
    {
        var _rank = _ranks[_i];
        if (_rank == _first) _same++;
        else if (_other == -1) _other = _rank;
        else if (_rank != _other) _others_match = false;
    }

    if (_same == _count) return true;                                   // pair up to five of a kind
    if (_count == 4) return (_same == 2 && _others_match);              // two pair
    if (_count < 5) return false;
    if ((_same == 2 || _same == 3) && _others_match) return true;       // full house

    if (_suits[0] == _suits[1] && _suits[0] == _suits[2]
        && _suits[0] == _suits[3] && _suits[0] == _suits[4]) return true; // flush

    var _mask = 0;
    for (var _i = 0; _i < 5; _i++)
    {
        var _bit = 1 << _ranks[_i];
        if (_mask & _bit) return false;
        _mask |= _bit;
    }
    if (_mask == ((1 << 14) | (1 << 2) | (1 << 3) | (1 << 4) | (1 << 5))) return true; // ace low
    return (_mask div (_mask & -_mask)) == 31;                          // straight
}

/// @param {Array<Struct.Card>} _cards
function cards_are_poker_hand(_cards)
{
    var _ranks = [];
    var _suits = [];
    for (var _i = 0; _i < array_length(_cards); _i++)
    {
        array_push(_ranks, _cards[_i].rank);
        array_push(_suits, _cards[_i].suit);
    }
    return is_poker_hand(_ranks, _suits);
}

/// Points multiplier of a slot. They sit on the 4 straight and 4 diagonal lines from the center,
/// spaced apart and each worth 1 more than the last. Every other slot is 1x.
function slot_multiplier(_col, _row)
{
    var _distance = max(abs(_col), abs(_row));
    var _is_diagonal = abs(_col) == abs(_row);
    if (!_is_diagonal && _col != 0 && _row != 0) return 1;
    var _gap = _is_diagonal ? MULT_GAP_DIAGONAL : MULT_GAP_STRAIGHT;
    return (_distance mod _gap == 0) ? 1 + _distance div _gap : 1;
}

/// The board is a grid big enough to hold every card of the match in one straight line.
function Board(_player_count) constructor
{
    radius = 52 * _player_count + 8;
    span = radius * 2 + 1;
    cells = array_create(span * span, undefined);
    placed = [];                // cards locked in by finished turns
    min_col = 0;
    max_col = 0;
    min_row = 0;
    max_row = 0;

    static get = function(_col, _row)
    {
        if (abs(_col) > radius || abs(_row) > radius) return undefined;
        return cells[(_row + radius) * span + _col + radius];
    }

    static put = function(_card, _col, _row)
    {
        _card.col = _col;
        _card.row = _row;
        _card.pending = true;
        cells[(_row + radius) * span + _col + radius] = _card;
    }

    static take = function(_card)
    {
        _card.pending = false;
        cells[(_card.row + radius) * span + _card.col + radius] = undefined;
    }

    static lock = function(_card)
    {
        _card.pending = false;
        array_push(placed, _card);
        min_col = min(min_col, _card.col);
        max_col = max(max_col, _card.col);
        min_row = min(min_row, _card.row);
        max_row = max(max_row, _card.row);
    }

    static is_empty = function()
    {
        return array_length(placed) == 0;
    }

    /// All touching cards in one line through an occupied slot.
    static get_run = function(_col, _row, _dc, _dr)
    {
        while (get(_col - _dc, _row - _dr) != undefined)
        {
            _col -= _dc;
            _row -= _dr;
        }
        var _run = [];
        var _card = get(_col, _row);
        while (_card != undefined)
        {
            array_push(_run, _card);
            _col += _dc;
            _row += _dr;
            _card = get(_col, _row);
        }
        return _run;
    }

    /// Whether one more card may be dropped here. This checks position only: a hand that is
    /// still being built is allowed to be incomplete.
    /// @param {Array<Struct.Card>} _pending cards already placed this turn
    static can_place = function(_col, _row, _pending)
    {
        if (abs(_col) > radius || abs(_row) > radius) return false;
        if (get(_col, _row) != undefined) return false;

        var _count = array_length(_pending);
        if (_count >= MAX_PLAY) return false;

        // Everything placed in one turn shares one row or one column
        var _same_col = true;
        var _same_row = true;
        for (var _i = 0; _i < _count; _i++)
        {
            if (_pending[_i].col != _col) _same_col = false;
            if (_pending[_i].row != _row) _same_row = false;
        }
        if (!_same_col && !_same_row) return false;

        if (is_empty() && _col == 0 && _row == 0) return true;
        if (is_empty() && _count == 0) return false;

        var _across = count_from(_col, _row, -1, 0) + count_from(_col, _row, 1, 0);
        var _down = count_from(_col, _row, 0, -1) + count_from(_col, _row, 0, 1);
        if (_across + _down == 0) return false;
        return _across < MAX_RUN && _down < MAX_RUN;
    }

    static count_from = function(_col, _row, _dc, _dr)
    {
        var _count = 0;
        _col += _dc;
        _row += _dr;
        while (get(_col, _row) != undefined)
        {
            _count++;
            _col += _dc;
            _row += _dr;
        }
        return _count;
    }

    /// Every slot where one more card may be dropped.
    static get_open_slots = function(_pending)
    {
        var _slots = [];
        if (can_place(0, 0, _pending)) array_push(_slots, { col : 0, row : 0 });

        var _seen = {};
        var _sources = array_concat(placed, _pending);
        for (var _i = 0; _i < array_length(_sources); _i++)
        {
            var _card = _sources[_i];
            for (var _side = 0; _side < 4; _side++)
            {
                var _col = _card.col + (_side == 0) - (_side == 1);
                var _row = _card.row + (_side == 2) - (_side == 3);
                if (_col == 0 && _row == 0) continue;
                var _key = $"{_col},{_row}";
                if (variable_struct_exists(_seen, _key)) continue;
                _seen[$ _key] = true;
                if (can_place(_col, _row, _pending)) array_push(_slots, { col : _col, row : _row });
            }
        }
        return _slots;
    }

    /// Judges the cards placed this turn, which must already be on the board.
    /// Returns { valid, total, runs, wrong, misses_center }: `runs` are the scored lines, `wrong` the cards
    /// at fault, and `misses_center` marks a good opening hand that does not cover the free slot.
    static evaluate = function(_pending)
    {
        var _result = { valid : false, total : 0, runs : [], wrong : [], misses_center : false };
        var _count = array_length(_pending);
        if (_count == 0 || _count > MAX_PLAY) return _result;

        var _first = _pending[0];
        var _same_col = true;
        var _same_row = true;
        for (var _i = 1; _i < _count; _i++)
        {
            if (_pending[_i].col != _first.col) _same_col = false;
            if (_pending[_i].row != _first.row) _same_row = false;
        }
        if (!_same_col && !_same_row)
        {
            _result.wrong = _pending;
            return _result;
        }

        // The line shared by the placed cards, then every line crossing it
        var _dc = (_same_row) ? 1 : 0;
        var _dr = 1 - _dc;
        var _main = get_run(_first.col, _first.row, _dc, _dr);
        var _lines = [_main];
        for (var _i = 0; _i < _count; _i++)
        {
            array_push(_lines, get_run(_pending[_i].col, _pending[_i].row, _dr, _dc));
        }

        // No gaps between the placed cards
        var _in_main = 0;
        for (var _i = 0; _i < array_length(_main); _i++) _in_main += _main[_i].pending;

        // Connected to earlier cards, or covering the free slot when there are none
        var _connected = is_empty() && get(0, 0) != undefined;
        var _all_hands = true;
        for (var _i = 0; _i < array_length(_lines); _i++)
        {
            var _line = _lines[_i];
            var _length = array_length(_line);
            if (_length < 2) continue;

            if (!cards_are_poker_hand(_line))
            {
                _all_hands = false;
                _result.wrong = array_concat(_result.wrong, _line);
                continue;
            }

            var _points = 0;
            for (var _j = 0; _j < _length; _j++)
            {
                var _card = _line[_j];
                if (!_card.pending) _connected = true;
                _points += card_points(_card);
            }
            array_push(_result.runs, { cards : _line, points : _points });
            _result.total += _points;
        }

        var _is_hand = _all_hands && _in_main == _count && array_length(_result.runs) > 0;
        _result.valid = _is_hand && _connected;
        _result.misses_center = _is_hand && is_empty() && get(0, 0) == undefined;
        if (!_result.valid && array_length(_result.wrong) == 0) _result.wrong = _pending;
        return _result;
    }

    /// Slot multipliers only count on the turn a card lands on them, like in Scrabble.
    static card_points = function(_card)
    {
        return _card.pending ? _card.rank * slot_multiplier(_card.col, _card.row) : _card.rank;
    }
}
