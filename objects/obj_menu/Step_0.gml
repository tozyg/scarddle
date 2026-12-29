var _dt = min(delta_time / 1000000, 0.05);
var _pointer = read_pointer();
elapsed += _dt;

if (!choosing)
{
    if (play_button.update(_pointer, _dt)) choosing = true;
    exit;
}

for (var _i = 0; _i < 3; _i++)
{
    var _over = abs(_pointer.px - get_choice_x(_i)) < 125 && abs(_pointer.py - 530) < 110;
    hovers[_i] = lerp(hovers[_i], _over, 1 - power(0.00001, _dt));
    if (_over && _pointer.pressed)
    {
        global.player_count = _i + 2;
        room_goto(rm_game);
    }
}
