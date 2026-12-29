// Main menu: press play, then pick a table with 2, 3 or 4 players.

if (!variable_global_exists("fake_pointer"))
{
    global.fake_pointer = undefined;    // set by automated tests in place of the mouse
    global.time_scale = 1;
    global.shadows = new ShadowLayer();
    setup_nine_slices();
    global.settings_path = "settings.json";
    if (environment_get_variable("SCARDDLE_TEST") == "") global.settings = load_settings(global.settings_path);
    else
    {
        // Automated runs should log failures and exit without opening error dialogs.
        exception_unhandled_handler(function(_error)
        {
            dev_log($"FAIL exception {string(_error)}");
            return 1;
        });
        global.settings = settings_from_json("");
    }
}
global.player_count = 2;
randomize();
dev_test_boot();

title = "POKL";
title_y = VIEW_H / 2 - 60;
elapsed = 0;
choosing = false;
play_button = new Button(VIEW_W / 2 - 68, VIEW_H/2 + 80, ICON.PLAY, #3fae6a, 120, 5);
hovers = [0, 0, 0];
players_y = title_y + 160;

settings_button = new Button(VIEW_W / 2 + 68, VIEW_H/2 + 80, undefined, #4d7fc4, 120, 5);
settings_button.draw_icon = draw_gear;
settings_open = false;
settings_rows = [];
var _options = settings_options();
var _row_height = 156;
var _width = 444;
var _height = 66 + _row_height * array_length(_options);
settings_panel = { left : (VIEW_W - _width) / 2, top : (VIEW_H - _height) / 2, w : _width, h : _height };
close_button = new Button(settings_panel.left + _width - 8, settings_panel.top + 8, undefined, #d8404a, 48, 2);
close_button.draw_icon = draw_close;
for (var _i = 0; _i < array_length(_options); _i++)
{
    var _py = settings_panel.top + 138 + _i * _row_height;
    var _option = _options[_i];
    var _row = {
        option : _option,
        prev : new Button(VIEW_W / 2 - 144, _py, ICON.PLAY, #4d7fc4, 68, -3),
        next : new Button(VIEW_W / 2 + 144, _py, ICON.PLAY, #4d7fc4, 68, 3)
    };
    var _at = array_get_index(_option.values, global.settings[$ _option.key]);
    _row.prev.enabled = _at > 0;
    _row.next.enabled = _at < array_length(_option.values) - 1;
    array_push(settings_rows, _row);
}

/// Middle of the choice for 2, 3 or 4 players (0..2)
get_choice_x = function(_choice)
{
    return VIEW_W / 2 + (_choice - 1) * 270;
};
