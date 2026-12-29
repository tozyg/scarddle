// Main menu: press play, then pick a table with 2, 3 or 4 players.

if (!variable_global_exists("fake_pointer"))
{
    global.fake_pointer = undefined;    // set by automated tests in place of the mouse
    global.time_scale = 1;
    global.shadows = new ShadowLayer();
    setup_nine_slices();
}
global.player_count = 2;
randomize();
dev_test_boot();

title = "scarddle";
elapsed = 0;
choosing = false;
play_button = new Button(VIEW_W / 2, 530, ICON.PLAY, #3fae6a, 120, 5);
hovers = [0, 0, 0];

/// Middle of the choice for 2, 3 or 4 players (0..2)
get_choice_x = function(_choice)
{
    return VIEW_W / 2 + (_choice - 1) * 270;
};
