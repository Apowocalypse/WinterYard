# Winter Yard

A snowy stable yard you can walk through in first person: pen, crossroads, court, gazebo, hot spring and race track in a winter forest, with the main house and the stable to walk into. The house has a shop on the ground floor, two flats and a workshop above it, and a training floor at the top. In front of the shop runs a snowy city street with neighbouring shops, parked aircars and a skyline. Made with Godot.

| | |
|---|---|
| ![The shop on the snowy street at dusk, a red speeder parked in front](preview/street_dusk.jpg) | ![The hot spring with its bath house at dusk](preview/hot_spring_dusk.jpg) |
| ![The stable with its doors open, by day](preview/stable_day.jpg) | ![The yard and its forest from above, by day](preview/yard_from_above_day.jpg) |

## Requirements

- **Godot 4.7.1**, standard version: [godotengine.org/download](https://godotengine.org/download)
- **Windows** for `start.bat`. On other systems, use the commands below (not tested).
- **A graphics card with Vulkan support.** Developed on an RTX 2080 Super, where it holds 60 fps in 2560 x 1440 and the whole card uses about 5.5 GB of video memory. Cards with less than 6 GB have not been tested.
- About 6 GB of free disk space

## Launch

1. Clone the repository, or download it as a ZIP and unpack it.
2. Double-click `start.bat`.

The first start, and the first one after an update, imports the models and textures, which takes about six to ten minutes. After that the game starts right away. Godot fills in a few import files while doing so; should a later `git pull` complain about local changes, run `git restore -- "*.import"` first.

`start.bat` expects Godot at `%ProgramFiles%\Godot\Godot_v4.7.1-stable_win64.exe`. If yours is somewhere else, set its path once in a command prompt, then double-click `start.bat` again:

```
setx GODOT "D:\path\to\Godot_v4.7.1-stable_win64.exe"
```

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
| F1 | Debug menu: controls, walking speed, flying speed, field of view, limit to 60 fps |
| F2 | Fly |
| F12, Shift+F12 | Screenshot, screenshot with a note (saved in `screenshots`) |
| F11 | Full screen or window |
| Esc | Free the mouse; click to look around again |
| Alt+F4 | Quit |

The game starts in front of the shop on the street. Seven small plush dolls are hidden around the map; pick them up with E.

With "Position data" ticked in the note box, the note ends with a line like `@map 44 1.68 15 17.35 -1.71 70`: scene, camera position x y z, yaw, pitch, vertical field of view, and roll if the camera is tilted.

## Credits

- **[GlossandGlamour](https://iconoclast.neocities.org/)**: author of the original story
- **[Apowocalypse](https://github.com/Apowocalypse)**: this 3D version
