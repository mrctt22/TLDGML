# The Long Drive Godot Mod Loader

**The Long Drive Godot Mod Loader** — a lightweight, code-only mod loader for
the Godot build of *The Long Drive*.

It is loaded through Godot's `override.cfg` autoload mechanism, scans the
`mods` folder, mounts each mod's PCK and starts its entry script before the
game's normal autoloads are used by mods.

This repository contains only the loader code and configuration. It does not
contain the game executable, game project, assets, extracted files, screenshots
or prebuilt mod packs.

## Download

Prebuilt loader packages are available on the
[Releases](https://github.com/mrctt22/TLDGML/releases) page. The current release
is **v0.1.0**; its zip contains `override.cfg`, `mods/mod_manager.gd` and this
README.

## Repository contents

| File | Purpose |
| --- | --- |
| `override.cfg` | Registers the loader as an autoload via `[autoload_prepend]` |
| `mods/mod_manager.gd` | The loader itself: scans manifests, mounts PCKs and starts entry scripts |
| `README.md` | This file |

The loader is not a mod and must not be installed as a mod folder. It is
installed once for the game, after which mods can be added as folders under
`mods/`.

## Requirements

- The Long Drive Godot build (tested with engine 4.8.0 and project version
  `2026/12/25`).
- A writable game directory.
- Mods packaged as folders with a `mod.json` manifest and, normally, a PCK
  built with the prefix `res://mods/<id>/`.

Mods can restrict the game version and Godot version they accept through their
manifest.

## Installation

1. Copy `override.cfg` to the game root, beside the game executable.
   If the game already has an `override.cfg`, do not overwrite it: merge the
   loader entry below into its `[autoload_prepend]` section.
2. Copy `mods/mod_manager.gd` to `<game>/mods/mod_manager.gd`.
3. Create `<game>/mods/<id>/` folders for your mods. Each mod needs its
   `mod.json`, its PCK and its entry script.
4. Start the game. Mods are loaded at startup.

If you downloaded the release zip, extracting it into the game root supplies
the files from steps 1 and 2; then continue with step 3.

The `override.cfg` content used by this loader is:

```ini
[autoload_prepend]

TLDModManager="*mods/mod_manager.gd"
```

The loader writes its messages to the normal Godot log with the prefix
`[TLDModManager]`.

### Removing the loader

Remove the `TLDModManager` autoload from `override.cfg` and delete
`mods/mod_manager.gd`. Mod folders can remain in place; the game will simply
not load them.

## Mod folder format

```text
<game>/
  mods/
    mod_manager.gd
    my_mod/
      mod.json
      my_mod.pck
```

`my_mod.pck` must be built with the prefix `res://mods/my_mod/`. The manifest
provides the pack file name and the entry script path:

```json
{
  "schema": 1,
  "api_version": 1,
  "id": "my_mod",
  "name": "My Mod",
  "version": "1.0.0",
  "game_version": "2026/12/25",
  "engine": "4.8",
  "enabled": true,
  "pck": "my_mod.pck",
  "entry": "res://mods/my_mod/main.gd"
}
```

### Manifest fields

| Field | Required | Purpose |
| --- | --- | --- |
| `id` | recommended | Unique mod id; defaults to the folder name |
| `name` | no | Display name used in loader messages; defaults to the id |
| `version` | no | Version string used in loader messages; defaults to `"0"` |
| `api_version` | no | Loader API version; must be `1`. Defaults to `1` |
| `game_version` | no | Required game `application/config/version`, or `"*"` |
| `engine` | no | Required Godot `major.minor`, or `"*"` |
| `enabled` | no | Set to `false` to leave the mod installed but unloaded |
| `pck` | normally yes | PCK file name relative to the mod folder |
| `entry` | yes | Script path inside the mounted pack; must extend `Node` |
| `schema` | no | Informational manifest schema number; currently ignored by the loader |

Mods whose `api_version`, game version, engine or `enabled` state does not
match are skipped with a warning. A missing or unreadable PCK, or a missing
entry script, causes the mod to be skipped.

## Loading contract

The loader uses `[autoload_prepend]`, so it is instantiated before the game's
own autoloads. Its `_init()` scans the mods directory and mounts each PCK.
Mounting happens before entry scripts are started, which allows a mod to
provide scripts and resources that refer to its own pack.

After scanning:

- every enabled and compatible mod record is collected;
- `ResourceLoader.exists(entry)` is checked;
- when the loader node is ready, entry scripts are loaded and instantiated as
  `Node`s under `/root`;
- each entry node is named `Mod_<id>` and receives the metadata keys
  `mod_id` and `mod_folder`.

Entry scripts may wait for the game's autoloads (for example its `Menu`
singleton) before registering pages or creating nodes.

PCKs are mounted with resource replacement enabled. Keep mod content
namespaced under `res://mods/<id>/` to avoid collisions. The loader treats the
contents of every enabled PCK as trusted code.

There is no hot reload: restart the game after adding, removing or updating a
mod. The loader has no in-game UI; mods may add their own settings pages.

### Testing

Set the `TLD_GAME_ROOT` environment variable to point at another game folder;
the loader then scans that folder's `mods` directory instead of the directory
of the executable. This is intended for development and test environments.

## Limitations

- This is an unofficial loader, not an official mod system for the game.
- It does not provide a UI, a mod downloader, an update mechanism, signatures,
  dependency resolution or conflict detection.
- Directory/mod order is filesystem-dependent; mods should not rely on load
  order between different mods.
- Only one PCK file is mounted per mod by the manifest.
- Mods may rely on internal game APIs and can stop working after a game update.
- The loader cannot create game assets and does not ship any game content.
- Mod code is executed with the same permissions as the game; install only
  mods you trust.

## Example mod

[TLD Traffic](https://github.com/mrctt22/TLDGT) is the reference mod for this
loader. Its releases include the compiled PCK and a ready-to-install folder.

The Long Drive is a game by its respective developer; this project is
unofficial and is not affiliated with or endorsed by them.
