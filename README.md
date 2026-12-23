# Random Weather for PengVIn

A native [PengVIn](https://radicle.network/nodes/iris.radicle.network/rad:z2K8fticzSEZb5PF9YDFk2GHY3V3b) mod for
GTA VI (title 1.0.2.1): every few game hours the weather is replaced by one picked at random, out of 40 weather
types and their winter, spring, summer and autumn looks.

## What it does

Every setting is under Pause → Settings → PengVIn → Mods.

| Setting | What it does | Default |
|---|---|---|
| Change every | Game hours between two changes: 1, 2, 3, 6 or 12 | 2 |
| Timing | Varied (half to double the time; rough weather passes sooner) or exact | Varied |
| Mix | Which weathers are likely: anything, balanced, mostly fair or stormy | Anything |
| Flow | Natural drifts a few steps at a time from sun over clouds and rain to storms; Wild lets anything follow | Natural |
| Follow the time of day | Fog and mist favour the night and morning, thunder the afternoon | On |
| Seasonal looks | Any season's look, plain only, or one season | Any |
| Change over | How long the old weather takes to turn into the new: at once to 2 minutes | 30 seconds |
| Wind follows the weather | About 1 to 2 m/s in fair weather, up to about 15 m/s in a hurricane | On |
| Storm warning | A note about a game hour before rough weather arrives | On |
| Change when the game starts | Picks a weather as soon as you are in the world | On |
| Say the new weather | A short note at each change | On |

Three actions, unbound until you bind them in the same place: **Change the weather now**, **Weather forecast**
(the weather now, what comes next and when) and **Hold or release the weather**.

A change waits while a cutscene plays or the screen is black.

## State

The weather changes, seasonal looks and the 30-second change-over have run in the game (version 1.3.0). The wind
and the storm warning pass their unit tests but have **not yet been tried in the game**.

Known limit: the mod sets the weather with the title's own script native, so outside cutscenes it can replace a
mission's scripted weather.

## Build and install

With PengVIn's source in a folder named `PengVIn` beside this repository (or its path set in `Cargo.toml`):

```bash
cargo test
cargo build --release
```

Put `mod.toml` and `target/release/librandom_weather.so` in `~/.local/share/PengVIn/mods/random-weather/` and
start the game. The log is `~/.local/share/PengVIn/mods/.pengvin/logs/random-weather.log`.

## VISE (Luau) version

The same mod as one Luau script for VISE's `vise-luau.asi`: `vise/scripts/random_weather.luau`. Same rules, same
defaults; it needs no ViceHook.

1. Copy `random_weather.luau` into the `scripts` folder beside `vodka.exe` (or wherever VISE keeps its `scripts`),
   so you get `scripts/random_weather.luau`. VISE picks it up without a restart.
2. In the game: VISE menu (F4) → Extensions & Custom Menus → Random Weather. The six settings with options step to
   the next option each time you press them; the other six are toggles. The three actions are at the top.

Notes use VISE's tip notice, or the game's own hint box where the host has no tip notice. Settings are kept in
VISE's storage for this script. To remove it, delete the file.

State: passes its test against a stub game with VISE's own `menu_bridge.luau`, run by the official Luau 0.751
interpreter, but it has **not yet been tried in the game**. Test, from the `vise` folder:

```bash
sh tests/run.sh <Vodka>/scripts/lib
```

## Credits and licence

Facts only, no code: native ids and argument layouts come from PengVIn's native catalogue and ViceHook's native
table for this title; the weather names were checked against ViceHook's weather list.

The source here is MIT. The built library links PengVIn's `pengvin-mod` crate, so a binary you pass on is under that
crate's GPL-3.0-or-later.

Not affiliated with Rockstar Games or Take-Two Interactive.
