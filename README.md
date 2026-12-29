# Winter Yard

A snowy stable yard you can walk through in first person: pen, crossroads, court, gazebo, hot spring and race track in a winter forest, with the main house and the stable to walk into. The house has a shop on the ground floor, two flats and a workshop above it, and a training floor at the top. In front of the shop runs a snowy city street with neighbouring shops, parked aircars and a skyline. Made with Godot.

| | |
|---|---|
| ![The shop on the snowy street at dusk, a red speeder parked in front](preview/street_dusk.jpg) | ![The hot spring with its bath house at dusk](preview/hot_spring_dusk.jpg) |
| ![The stable with its doors open, by day](preview/stable_day.jpg) | ![The yard and its forest from above, by day](preview/yard_from_above_day.jpg) |

## Requirements

- **Godot 4.7.1**, standard version (not .NET), exactly this one: [Godot 4.7.1 in the archive](https://godotengine.org/download/archive/4.7.1-stable/)
- **Windows** for `start.bat`. On other systems, use the commands below (not tested).
- **A graphics card with Vulkan support.** The game uses about 5 GB of video memory on High and a little over 4 GB on Low.
- About 6 GB of free disk space for the unpacked project and its first import, plus the ZIP if you keep it; about 9 GB for a full Git clone

## Launch

1. Clone the repository, or download it as a ZIP and unpack it.
2. Windows: download the standard x86_64 build of [Godot 4.7.1](https://godotengine.org/download/archive/4.7.1-stable/) and unpack it so that the program is at `%ProgramFiles%\Godot\Godot_v4.7.1-stable_win64.exe`.
3. Double-click `start.bat`.

If Godot is somewhere else, set its path once in a command prompt before the first start:

```
setx GODOT "D:\path\to\Godot_v4.7.1-stable_win64.exe"
```

The first start, and the first one after an update, imports the models and textures, which takes about six to ten minutes. After that the game starts right away. Godot fills in a few import files while doing so; should a later `git pull` complain about local changes, run `git restore -- "*.import"` first.

Without `start.bat`, run these in the project folder:

```
godot --headless --path . --import
godot --path .
```

## Controls

| Key | Action |
|:--|:--|
| **Moving** | |
| <kbd>W</kbd> <kbd>A</kbd> <kbd>S</kbd> <kbd>D</kbd> | Walk |
| <kbd>Shift</kbd> | Run |
| <kbd>Caps Lock</kbd> | Slow walk on or off |
| <kbd>C</kbd> | Crouch or stand up |
| <kbd>Space</kbd> | Jump |
| <kbd>F2</kbd> | Fly on or off: <kbd>Space</kbd> up, <kbd>Ctrl</kbd> down, <kbd>Shift</kbd> faster |
| **Looking and using** | |
| Mouse | Look around |
| Right mouse button | Zoom while held |
| <kbd>E</kbd> | Use what you look at: doors, drawers, switches, books and more |
| **Jumping to a place** | |
| <kbd>1</kbd> to <kbd>6</kbd> | Pen, crossroads, court, gazebo, hot spring, start line |
| <kbd>7</kbd> | Stable; press again for the next place inside |
| <kbd>8</kbd> | View from above |
| <kbd>9</kbd> | Street in front of the shop; press again for the next place there, then inside the house |
| **Scene** | |
| <kbd>N</kbd> | Day or dusk |
| <kbd>L</kbd> | All lights on or off |
| <kbd>K</kbd> | Snowfall on or off |
| <kbd>F</kbd> | Fog on or off |
| **Menu and pictures** | |
| <kbd>Esc</kbd> | Menu with all keys, places, settings and graphics |
| <kbd>F1</kbd> | Settings |
| <kbd>F11</kbd> | Full screen or window |
| <kbd>F12</kbd> | Screenshot, saved in `screenshots`; with <kbd>Shift</kbd> you can add a note |
| <kbd>Alt</kbd> + <kbd>F4</kbd> | Quit |

The game starts in front of the shop on the street. Seven small plush dolls are hidden around the map; pick them up with <kbd>E</kbd>.

## Graphics

<kbd>Esc</kbd>, then Graphics. High is the default; Medium looks nearly the same and is clearly easier on the graphics card.

## Notes

With "Position data" ticked in the note box, the note ends with a line like `@map 44 1.68 15 17.35 -1.71 70`: scene, camera position x y z, yaw, pitch, vertical field of view, and roll if the camera is tilted.

## Credits

- **[GlossandGlamour](https://iconoclast.neocities.org/)**: author of the original story
- **[Apowocalypse](https://github.com/Apowocalypse)**: this 3D version
