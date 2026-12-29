// Everything is laid out twice: first its shadow, then the cards
var _shadows = global.shadows;
var _length = string_length(title);
for (var _pass = 0; _pass < 2; _pass++)
{
    if (_pass == 0) _shadows.start();
    else
    {
        _shadows.finish();
        draw_clear(FELT_COLOR);
        _shadows.draw();
    }

    // The title is a hand of cards
    for (var _i = 0; _i < _length; _i++)
    {
        var _offset = _i - (_length - 1) / 2;
        var _cx = VIEW_W / 2 + _offset * 118;
        var _cy = 215 + _offset * _offset * 3 + dsin(elapsed * 90 + _i * 40) * 6;
        if (_pass == 0)
        {
            _shadows.add_card(_cx, _cy, 2, -_offset * 3);
            continue;
        }
        draw_sprite_ext(spr_card_blank, 0, _cx, _cy, 2, 2, -_offset * 3, c_white, 1);
        draw_label(string_char_at(title, _i + 1), _cx, _cy, 9, player_color(_i mod 4));
    }

    // Each choice shows as many hands as there will be players
    for (var _i = 0; _i < 3 && choosing; _i++)
    {
        var _count = _i + 2;
        var _size = 1.5 + hovers[_i] * 0.2;
        for (var _j = 0; _j < _count; _j++)
        {
            var _offset = _j - (_count - 1) / 2;
            var _cx = get_choice_x(_i) + _offset * 42 * _size / 1.5;
            var _cy = 530 + _offset * _offset * 5 - hovers[_i] * 12;
            if (_pass == 0) _shadows.add_card(_cx, _cy, _size, -_offset * 10);
            else draw_sprite_ext(spr_card_back, 0, _cx, _cy, _size, _size, -_offset * 10, get_back_color(_j), 1);
        }
    }
}

if (!choosing) play_button.draw();
