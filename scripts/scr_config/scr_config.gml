// Timing
// Independent multipliers. 1 = original pace, 2 = twice as fast, 0.5 = half speed.
#macro INTERACTION_SPEED 2.0  // hover, selection, buttons, manual card movement and wheel zoom
#macro ANIMATION_SPEED 1.0    // first-run default, one of the game speed values below

// Each entry adds a row to the menu and a numeric field to settings.json.
function settings_options()
{
    static _options = [
        { key : "animation_speed", title : "game speed", values : [0.5, 1, 1.5, 2], initial : ANIMATION_SPEED, suffix : "x" }
    ];
    return _options;
}

/// Missing or invalid fields fall back individually, including after an update.
function settings_from_json(_text)
{
    var _saved = {};
    if (_text != "")
    {
        try
        {
            var _parsed = json_parse(_text);
            if (is_struct(_parsed)) _saved = _parsed;
        }
        catch (_error) { /* Keep the defaults for a damaged file. */ }
    }

    var _settings = {};
    var _options = settings_options();
    for (var _i = 0; _i < array_length(_options); _i++)
    {
        var _option = _options[_i];
        var _value = _saved[$ _option.key];
        if (!is_numeric(_value) || is_bool(_value) || !array_contains(_option.values, _value))
        {
            _value = _option.initial;
            if (!array_contains(_option.values, _value)) _value = _option.values[0];
        }
        _settings[$ _option.key] = _value;
    }
    return _settings;
}

function load_settings(_path)
{
    var _text = "";
    if (file_exists(_path))
    {
        var _file = file_text_open_read(_path);
        if (_file >= 0)
        {
            while (!file_text_eof(_file))
            {
                _text += file_text_read_string(_file);
                file_text_readln(_file);
            }
            file_text_close(_file);
        }
    }
    return settings_from_json(_text);
}

function save_settings(_path, _settings)
{
    var _file = file_text_open_write(_path);
    if (_file < 0) return false;
    file_text_write_string(_file, json_stringify(_settings));
    file_text_close(_file);
    return true;
}

// The menu changes the animation clock independently of pointer feedback.
function interaction_seconds(_seconds)
{
    return _seconds * max(0.01, INTERACTION_SPEED);
}

function animation_seconds(_seconds)
{
    return _seconds * global.settings.animation_speed;
}
