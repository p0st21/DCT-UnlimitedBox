# Unlimited Box

A mod for **DataCenter Tycoon**: unlimited power, network, cooling air and water in all four qualities (tap,
filtered, soft and pure), for free.

> **A tool for mod development.** Unlimited Box is made for people who write or test mods: build the box, plug in
> what your mod adds or changes, and see it run without building the real power, network, cooling and water chain
> first. It skips the game's supply challenge entirely, so it is not meant for normal play.

It also helps to try out a build layout quickly.

Tested in single player with DCT ModKit 0.6.1: building, supply of every module, moving, removing, save and load.
The cabinet model of 0.2.0 was checked with DCT ModKit 0.8.4: it loads and the sockets sit in its bezels.

## What you get

Seven modules, each a 12-way distributor with 13 outputs that never runs dry:

| Module | Looks like | Gives |
|---|---|---|
| Unlimited Power | Power distributor 12 | Power, no cost |
| Unlimited Network | Network switch 12 | Network |
| Unlimited Cooling Air | Air distributor 12 | Cooling air, no cost |
| Unlimited Tap Water | Water Manifold 12 | Tap water |
| Unlimited Filtered Water | Water Manifold 12 | Filtered water |
| Unlimited Soft Water | Water Manifold 12 | Soft water |
| Unlimited Pure Water | Water Manifold 12 | Pure water |

They cost nothing and give nothing back when removed. Plug your equipment into them like into any distributor;
their own input needs no cable.

## Requirements

- DataCenter Tycoon (Windows, Steam)
- [DCT ModKit](https://github.com/MajinBarx/DCTModKit) 0.6.1 or newer (with UE4SS 4.0.0+)

## Install

- **DCT Launcher:** drop the release ZIP into the launcher's window.
- **By hand:** copy the `UnlimitedBox` folder into `DataCenter Tycoon\DCTMods\` and restart the game.

## Usage

- Press **Ctrl+U** in a loaded save to build the box 2 m in front of you: a cabinet of all seven modules, one above
  the other, about 1.5 m high and 60 x 165 cm on the floor, with 13 sockets per layer on its sides and one end. Each
  socket sits in a bezel with a status light, and a glowing band shows each layer: yellow power, green network, blue
  cooling air, then pale blue tap, teal filtered, bright blue soft and white pure water. The bare end has a status screen
  and the ∞ logo; on top are vents, two fans and a beacon.
- **Move** the cabinet with the game's move tool on any layer: the other layers follow.
- **Remove** any layer and the whole cabinet goes.
- The cabinet needs a clear spot of about 1 x 2 m. If the game refuses a layer, a message says why: find another
  spot and press Ctrl+U again.
- Ctrl+U is a setting: change it in the DCT Launcher if another mod uses it.
- Single modules can also be built from the build menu: they are next to the distributors they are based on.

## Settings

| Setting | Default |
|---|---|
| Spawn key | `U` |
| Hold Ctrl | on |
| Hold Shift | off |

## How it works

Each module is fed by hidden sources far outside the halls that the mod makes when the save loads: a generator, network
hub, CRAC unit or water main without limits, and the game's own pre-filter, softener and reverse osmosis stages for
better water. The game does not save these hidden sources, so the mod makes them again after every load. The modules
themselves and your cables to them are saved as usual.

## Known limits

- **Removing the mod:** modules disappear from a save that is loaded without the mod, and so do their cables once the
  game saves. Back up your saves.
- The hidden sources may show up in the game's lists of devices.
- A module's own input is fed by the mod: you can't plug a cable into it, and the modules' screens are hidden by the
  cabinet.
- Each module wears its own slice of the cabinet. A single module built from the build menu shows its slice alone,
  and the filtered water module then shows the status screen sticking up above it.

## Co-op

Host only. Untested in co-op.

## License

MIT, see [LICENSE](LICENSE).
