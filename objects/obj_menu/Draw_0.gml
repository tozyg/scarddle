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
        var _cy = title_y + _offset * _offset * 3 + dsin(elapsed * 90 + _i * 40) * 6;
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
            var _cy = players_y + _offset * _offset * 5 - hovers[_i] * 12;
            if (_pass == 0) _shadows.add_card(_cx, _cy, _size, -_offset * 10);
            else draw_sprite_ext(spr_card_back, 0, _cx, _cy, _size, _size, -_offset * 10, get_back_color(_j), 1);
        }
    }
}

if (!choosing) 
{
	play_button.draw();
	settings_button.draw();
}
if (settings_open)
{
    draw_set_alpha(0.55);
    draw_rectangle_color(0, 0, VIEW_W, VIEW_H, c_black, c_black, c_black, c_black, false);
    draw_set_alpha(1);

    var _panel = settings_panel;
    var _world = scale_world(_panel.left, _panel.top, 3);
    draw_sprite_stretched_ext(spr_pill, 0, 2, 4, _panel.w / 3, _panel.h / 3, c_black, 0.4);
    draw_sprite_stretched_ext(spr_pill, 0, 0, 2, _panel.w / 3, _panel.h / 3, #b4c5cd, 1);
    draw_sprite_stretched_ext(spr_pill, 0, 0, 0, _panel.w / 3, _panel.h / 3, c_white, 1);
    matrix_set(matrix_world, _world);

    for (var _i = 0; _i < array_length(settings_rows); _i++)
    {
        var _row = settings_rows[_i];
        var _py = _row.prev.py;
        var _value = global.settings[$ _row.option.key];
        var _label = string_format(_value, 0, frac(_value) == 0 ? 0 : 1) + _row.option.suffix;
        draw_set_color(FELT_COLOR);
        draw_text_transformed(VIEW_W / 2, _py - 78 + set_label_font(4), _row.option.title, 4, 4, 0);
        draw_text_transformed(VIEW_W / 2, _py + set_label_font(6), _label, 6, 6, 0);
        draw_set_color(c_white);
        _row.prev.draw();
        _row.next.draw();
    }
    close_button.draw();
}
