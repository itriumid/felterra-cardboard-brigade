# Felterra: Cardboard Brigade

Squads of cats stack cardboard boxes to make weapons, teammates and vehicles, then use them on a
gang of rats who want the same boxes.

This is a prototype: it exists to find out whether the fight is fun. The design is in
[`docs/design.md`](docs/design.md).

## Playing

You need [Godot 4.8](https://godotengine.org).

```sh
godot --headless --path . --import   # once
godot --path .
```

| | Keyboard and mouse | Gamepad |
|---|---|---|
| Move | W A S D or the arrow keys | Left stick |
| Aim, fire | Mouse, left click or Space | Right stick, right trigger |
| Pick up, stack, steal, drive | E | A |
| Unpack the stack | F | X |
| Throw the box | Right click or Q | B |
| Squad: follow, guard, gather, attack | 1, 2, 3, 4 | D-pad: up, left, down, right |
| Choose what teammates stack | R | LB |
| Play another cat | Tab | Y |
| Pause | Escape | Start |
| Frame rate, full screen | F3, F11 | |

Keys can be changed in the settings, where aiming also has two other modes: Trackpad, with more help,
and Automatic, which needs only the keyboard.

- **Squad fight:** destroy the rats' pad before they destroy ours.
- **Gauntlet:** six squad fights in a row, with a perk to pick after each win.
- **Endless:** keep waves of rats off our pad.

If the game won't start or runs badly on an older computer, try the simpler renderer:

```sh
godot --rendering-method gl_compatibility --path .
```

## License

The code is free software under the [GNU General Public License, version 3](LICENSE). The names
Felterra and Cardboard Brigade aren't covered by that license: forks are welcome, under another
name. The typeface, Plus Jakarta Sans, is under the
[SIL Open Font License](game/fonts/plus_jakarta_sans_license.txt).

Made by [Itrium](https://itrium.id).
