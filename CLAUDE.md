# Your role

- **`master` chat:** read `docs/master.md` before doing anything else.
- **Adversarial reviewer:** read `docs/adversarial-review.md`. This role runs only in its own new, separate chat, never as a sub-agent.
- **Sub-agent:** follow this file and your brief. Stay in scope, do not commit or push, and report every change you made.

# Show, don't tell: minimal UI and text

Keep UI and on-screen text to an ABSOLUTE MINIMUM. If something can be shown instead of told, show it.

- Before adding any text, look for a way to communicate the same thing without words: animation, motion, color, shape, icons, sound, particles, layout, or how an object reacts when the player touches it.
- Teach invisibly. Let the player learn by doing, through safe first situations, clear affordances and immediate feedback. No tutorial popups, instruction text or explanatory labels.
- The same goes for UI: no panel, button, label or counter if the game world can carry the information or the action.
- Text is allowed only when no wordless option works. Then use the fewest words possible, and state in your report what text you added and which alternatives you ruled out.
- Letters on cards or tiles, and the words players build from them, are gameplay content and not UI text.
- Remove placeholder and debug text before calling work done.

# Editing GameMaker project files

Do not make changes to `.yy` or `.yyp` files yourself.
It's very hard to correctly edit these manually!
You MUST use commands exposed by the `gamemaker-resource-tool` MCP server.

# GameMaker Language (GML) Guidance

Make changes to `.gml` files using your built-in tools, if you so wish.

## GML Naming conventions

- Use `snake_case` for all variables and functions
- Prefix local variables with `_` (e.g., `var _temp_value`, `var _effect`)
- Prefix resource names based on their type, e.g. obj_player, spr_player, etc.

## GML reserved names

Your own names must avoid clashing with these:

- `score`, `lives`, `health`
- Position: `x`, `y`
- Sprite: `sprite_index`, `image_index`, `image_speed`, `image_xscale`, `image_yscale`, `image_angle`, `image_alpha`, `image_blend`
- Physics: `speed`, `direction`, `friction`, `gravity`, `gravity_direction`
- Collision: `bbox_left`, `bbox_right`, `bbox_top`, `bbox_bottom`
- Instance: `id`, `object_index`, `layer`, `depth`, `visible`, `persistent`

## Modern idiomatic GML

GML has support for **structs** (dynamic objects similar to JavaScript).

```gml
var _mystruct =
{
    a : 20,
    b : "Hello World"
};

// There is support for constructor functions and methods tied to the struct too
function Vector2(_x, _y) constructor
{
    x = _x;
    y = _y;

    static Add = function(_vec2)
    {
        x += _vec2.x;
        y += _vec2.y;
    }
}

v2 = new Vector2(10, 10);
```

GML *script* files now requires one or more function definitions

```gml
// in move script
function move(spd, dir)
{
    speed = spd;
    direction = dir;
}

```

## Library Functions

- Prefer `instance_create_layer()` over deprecated `instance_create()`

# Running / debugging games

To help users debug and play games you can make use of:

```
npx @gamemaker/gm-cli compile --errors-only
npx @gamemaker/gm-cli run --errors-only
```
