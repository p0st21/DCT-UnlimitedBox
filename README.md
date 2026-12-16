# Unlimited Box

A mod for **DataCenter Tycoon**: unlimited power, network, cooling air and water in all four qualities (tap,
filtered, soft and pure), for free. Made for testing builds and other mods without setting up the real supply chain.

> Work in progress. Not released yet.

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

- Press **Ctrl+U** in a loaded save to build the box 2 m in front of you: a tower of all seven modules, 20 cm apart,
  about 1.4 m high and 60 x 165 cm on the floor. From the bottom: power, network, cooling air, tap, filtered, soft
  and pure water.
- Or build single modules from the build menu: they are next to the distributors they are based on.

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

## Co-op

Host only. Untested in co-op.

## License

MIT, see [LICENSE](LICENSE).
