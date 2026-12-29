// The state of one match: players, decks, turn order and how it ends. Nothing here draws.

// When nobody plays but there are cards left to draw, everyone shuffles their hand back
// in and draws a new one. Without this, about 3 in 10 two-player matches die within a few turns.
#macro REDEAL_WHEN_STUCK true

function Player(_index, _is_human) constructor
{
    index = _index;
    is_human = _is_human;
    points = 0;
    hand = [];
    deck = [];
    discards = [];              // out of play for the rest of the match
    cards = [];                 // all 52, wherever they are now
    for (var _i = 0; _i < 52; _i++) array_push(cards, new Card(_i, _index));

    static shuffle_deck = function()
    {
        hand = [];
        discards = [];
        deck = array_shuffle(cards);
    }

    /// Fills the hand back up and returns the cards drawn.
    static draw_up = function()
    {
        var _drawn = [];
        while (array_length(hand) < HAND_SIZE && array_length(deck) > 0)
        {
            var _card = array_pop(deck);
            array_push(hand, _card);
            array_push(_drawn, _card);
        }
        return _drawn;
    }

    /// How many cards this player may swap in one turn: never more than their deck can replace.
    static get_discard_limit = function()
    {
        return min(MAX_DISCARD, array_length(deck), array_length(hand));
    }

    static remove_from_hand = function(_card)
    {
        var _at = array_get_index(hand, _card);
        if (_at >= 0) array_delete(hand, _at, 1);
    }
}

/// Player 0 is the human. Turns go to the left, which is increasing player index.
function Match(_player_count) constructor
{
    player_count = _player_count;
    board = new Board(_player_count);
    players = [];
    turn = 0;
    swapped_this_turn = false;
    is_over = false;
    needs_redeal = false;       // everyone is stuck: call redeal() before the next turn
    passes_in_a_row = 0;
    stuck_in_a_row = 0;         // passes in a row by players who had nothing to play

    for (var _i = 0; _i < _player_count; _i++)
    {
        array_push(players, new Player(_i, _i == 0));
        players[_i].shuffle_deck();
    }

    static current = function()
    {
        return players[turn];
    }

    /// Each listed player flips their top card. Returns the cards flipped and who had the highest.
    static flip_for_first = function(_contenders)
    {
        var _flipped = [];
        var _winners = [];
        var _best = 0;
        for (var _i = 0; _i < array_length(_contenders); _i++)
        {
            var _player = players[_contenders[_i]];
            if (array_length(_player.deck) == 0) _player.shuffle_deck();
            var _card = array_pop(_player.deck);
            array_push(_flipped, _card);
            if (_card.rank > _best)
            {
                _best = _card.rank;
                _winners = [];
            }
            if (_card.rank == _best) array_push(_winners, _contenders[_i]);
        }
        return { cards : _flipped, winners : _winners };
    }

    /// Shuffles everything and deals. Deals again if nobody could open, as that match would end at once.
    static deal = function(_first_player)
    {
        turn = _first_player;
        var _playable = false;
        while (!_playable)
        {
            for (var _i = 0; _i < player_count; _i++)
            {
                players[_i].shuffle_deck();
                players[_i].draw_up();
            }
            for (var _i = 0; _i < player_count && !_playable; _i++)
            {
                _playable = new MoveSearch(board, players[_i].hand).finish().has_moves();
            }
        }
    }

    /// Gives everyone a fresh hand from their own deck. Ends the match if that helps nobody.
    static redeal = function()
    {
        needs_redeal = false;
        passes_in_a_row = 0;
        stuck_in_a_row = 0;
        repeat (5)
        {
            for (var _i = 0; _i < player_count; _i++)
            {
                var _player = players[_i];
                _player.deck = array_shuffle(array_concat(_player.deck, _player.hand));
                _player.hand = [];
                _player.draw_up();
            }
            for (var _i = 0; _i < player_count; _i++)
            {
                var _search = new MoveSearch(board, players[_i].hand);
                while (!_search.has_moves() && !_search.step(1000)) {}
                if (_search.has_moves()) return;
            }
        }
        is_over = true;
    }

    static has_cards_to_draw = function()
    {
        for (var _i = 0; _i < player_count; _i++) if (array_length(players[_i].deck) > 0) return true;
        return false;
    }

    /// Locks in a valid play. The cards must be on the board and out of the hand.
    /// Returns the cards drawn afterwards.
    static commit = function(_pending, _result)
    {
        var _player = current();
        for (var _i = 0; _i < array_length(_pending); _i++) board.lock(_pending[_i]);
        _player.points += _result.total;
        passes_in_a_row = 0;
        stuck_in_a_row = 0;
        var _drawn = _player.draw_up();
        advance();
        return _drawn;
    }

    /// A swap spends deck cards, not the turn. Only a play or pass advances it.
    static discard = function(_cards)
    {
        var _player = current();
        var _count = array_length(_cards);
        if (_count == 0 || _count > _player.get_discard_limit()) return [];
        for (var _i = 0; _i < _count; _i++)
        {
            if (!array_contains(_player.hand, _cards[_i]) || array_get_index(_cards, _cards[_i]) != _i) return [];
        }
        for (var _i = 0; _i < array_length(_cards); _i++)
        {
            _player.remove_from_hand(_cards[_i]);
            array_push(_player.discards, _cards[_i]);
        }
        passes_in_a_row = 0;
        stuck_in_a_row = 0;
        swapped_this_turn = true;
        return _player.draw_up();
    }

    /// @param {Bool} _stuck whether the player had no legal play
    static pass = function(_stuck)
    {
        passes_in_a_row++;
        stuck_in_a_row = _stuck ? stuck_in_a_row + 1 : 0;
        // Nobody can play, or everybody declined twice in a row
        if (stuck_in_a_row >= player_count || passes_in_a_row >= player_count * 2)
        {
            if (REDEAL_WHEN_STUCK && has_cards_to_draw()) needs_redeal = true;
            else is_over = true;
        }
        advance();
    }

    static advance = function()
    {
        swapped_this_turn = false;
        turn = (turn + 1) mod player_count;
        var _cards_left = 0;
        for (var _i = 0; _i < player_count; _i++) _cards_left += array_length(players[_i].hand);
        if (_cards_left == 0) is_over = true;
    }

    /// Indexes of the players with the most points; more than one when tied.
    static get_leaders = function()
    {
        var _best = -1;
        var _leaders = [];
        for (var _i = 0; _i < player_count; _i++)
        {
            if (players[_i].points > _best)
            {
                _best = players[_i].points;
                _leaders = [];
            }
            if (players[_i].points == _best) array_push(_leaders, _i);
        }
        return _leaders;
    }
}
