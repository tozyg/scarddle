var _frame_dt = min(delta_time / 1000000, 0.05);
var _dt = interaction_seconds(_frame_dt);
var _pointer = read_pointer();
elapsed += animation_seconds(_frame_dt);

if (!settings_open && settings_button.update(_pointer, _dt) && !choosing)
{
    settings_open = true;
    settings_button.hover = 0;
    exit;
}

// The popup owns all input, including the click that dismisses it.
if (settings_open)
{
    var _panel = settings_panel;
    var _outside = !point_in_rectangle(_pointer.px, _pointer.py, _panel.left, _panel.top,
        _panel.left + _panel.w, _panel.top + _panel.h);
    if (close_button.update(_pointer, _dt) || (_pointer.pressed && _outside) || keyboard_check_pressed(vk_escape))
    {
        settings_open = false;
        exit;
    }
    for (var _i = 0; _i < array_length(settings_rows); _i++)
    {
        var _row = settings_rows[_i];
        var _change = _row.next.update(_pointer, _dt) - _row.prev.update(_pointer, _dt);
        if (_change != 0)
        {
            var _option = _row.option;
            var _at = array_get_index(_option.values, global.settings[$ _option.key]) + _change;
            global.settings[$ _option.key] = _option.values[_at];
            if (!save_settings(global.settings_path, global.settings))
            {
                _row.prev.nudge = 1;
                _row.next.nudge = 1;
            }
            _row.prev.enabled = _at > 0;
            _row.next.enabled = _at < array_length(_option.values) - 1;
        }
    }
    exit;
}

if (!choosing)
{
    if (play_button.update(_pointer, _dt)) choosing = true;
    exit;
}

for (var _i = 0; _i < 3; _i++)
{
    var _over = abs(_pointer.px - get_choice_x(_i)) < 125 && abs(_pointer.py - players_y) < 110;
    hovers[_i] = lerp(hovers[_i], _over, 1 - power(0.0001, _dt));
    if (_over && _pointer.pressed)
    {
        global.player_count = _i + 2;
        room_goto(rm_game);
    }
}
