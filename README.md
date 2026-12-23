# Winter Yard

A snowy stable yard you can walk through in first person: pen, crossroads, court, gazebo, hot spring and race track in a winter forest. Made with Godot. The house, the stable and the neighbouring shops are still plain placeholders.

## Requirements

- **Godot 4.7.1**, standard version: [godotengine.org/download](https://godotengine.org/download)
- **Windows** for `start.bat`. On other systems, use the commands below (not tested).
- **A graphics card with Vulkan support.** Developed on an RTX 2080 Super, where it runs at about 60 to 120 fps in 2560 x 1440 and uses about 2 GB of video memory.
- About 1.5 GB of free disk space

## Launch

1. Clone the repository, or download it as a ZIP and unpack it.
2. Double-click `start.bat`.

The first start imports the models and textures, which takes about two minutes. After that the game starts right away.

`start.bat` expects Godot at `C:\Program Files\Godot\Godot_v4.7.1-stable_win64.exe`. If yours is somewhere else, set its path once in a command prompt, then double-click `start.bat` again:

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
| Space | Jump |
| E | Use the gate, door, switch, book or cup you look at |
| 1 to 8 | Jump to pen, crossroads, court, gazebo, hot spring, start line, stable, view from above |
| N | Day or dusk |
| L | All lights on or off |
| K | Snowfall on or off |
| F | Fog on or off |
| F1 | Debug menu: walking speed, flying speed, field of view |
| F2 | Fly |
| F12, Shift+F12 | Screenshot, screenshot with a note (saved in `screenshots`) |
| F11 | Full screen or window |
| Esc | Free the mouse; click to look around again |
| Alt+F4 | Quit |

With "Position data" ticked in the note box, the note ends with a line like `@demo 44 1.68 15 17.35 -1.71 70`: scene, camera position x y z, yaw, pitch, vertical field of view, and roll if the camera is tilted.

## Credits

- **[GlossandGlamour](https://iconoclast.neocities.org/)**: author of the original story
- **[Apowocalypse](https://github.com/Apowocalypse)**: this 3D version
