# Winter Yard

A snowy stable yard you can walk through in first person: pen, crossroads, court, gazebo, hot spring and race track in a winter forest, with the main house and the stable to walk into. The house has a shop on the ground floor, two flats and a workshop above it, and a training floor at the top. In front of the shop runs a snowy city street with neighbouring shops, parked aircars and a skyline. Made with Godot.

| | |
|---|---|
| ![The shop on the snowy street at dusk, a red speeder parked in front](preview/street_dusk.jpg) | ![The hot spring with its bath house at dusk](preview/hot_spring_dusk.jpg) |
| ![The stable with its doors open, by day](preview/stable_day.jpg) | ![The yard and its forest from above, by day](preview/yard_from_above_day.jpg) |

## Requirements

- **Godot 4.7.1**, standard version (not .NET), exactly this one: [Godot 4.7.1 in the archive](https://godotengine.org/download/archive/4.7.1-stable/)
- **Windows** for `start.bat`. On other systems, use the commands below (not tested).
- **A graphics card with Vulkan support.** Developed on an RTX 2080 Super. Version 0.2.0 held 60 fps there in 2560 x 1440 on High, with about 5.5 GB of video memory in use on the whole card; version 0.3.0 shows more detail and has not been measured again. Cards with less than 6 GB have not been tested; try Low there.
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
|---|---|
| WASD, mouse | Walk and look around |
| Shift | Run |
| Caps Lock | Walk slowly, on or off |
| C | Crouch or stand up; under something low you stand up as soon as there is room |
| Space | Jump |
| Right mouse button | Zoom while held |
| E | Use the gate, door, drawer, cupboard, fridge, switch, book or cup you look at |
| 1 to 6, 8 | Jump to pen, crossroads, court, gazebo, hot spring, start line, view from above |
| 7 | Jump to the stable; again: the next place inside it |
| 9 | Jump to the street in front of the shop; again: the next place on the street, then inside the house |
| N | Day or dusk |
| L | All lights on or off |
| K | Snowfall on or off |
| F | Fog on or off |
| Esc | Menu: all keys and places to jump to, settings, graphics, quit; again: one page back or close |
| F1 | Settings: walking and flying speed, field of view, day or dusk, lights, snowfall, fog |
| F2 | Fly, on or off: Space or E up, Ctrl or Q down, Shift faster |
| F12, Shift+F12 | Screenshot, screenshot with a note (saved in `screenshots`) |
| F11 | Full screen or window |
| Alt+F4 | Quit |

The game starts in front of the shop on the street. Seven small plush dolls are hidden around the map; pick them up with E.

## Graphics

Esc, then Graphics: Low, Medium and High, or every option by itself. High is the default. Medium looks nearly the same; on the RTX 2080 Super it needed about 60 % of the graphics load of High outdoors in version 0.2.0, Low about 40 %. Window mode, resolution and target fps (60 by default) are on the same page. In a window, Resolution changes the size of the window; in the two full screen modes it changes the size the world is drawn in, and the menu stays sharp. "Room reflections" change at the next start; the first switch to FSR 2 can stop the picture for some seconds.

## Notes

With "Position data" ticked in the note box, the note ends with a line like `@map 44 1.68 15 17.35 -1.71 70`: scene, camera position x y z, yaw, pitch, vertical field of view, and roll if the camera is tilted.

## Credits

- **[GlossandGlamour](https://iconoclast.neocities.org/)**: author of the original story
- **[Apowocalypse](https://github.com/Apowocalypse)**: this 3D version
