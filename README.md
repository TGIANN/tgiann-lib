# TGIANN Lib

The shared library of the TGIANN FiveM scripts. Every `tgiann-*` script needs it: it hides the framework
(ESX, QBCore, Qbox, ai-core) and the inventory behind one API, and holds the UI pieces the scripts share (menus,
input dialogs, text UI, key hints, zone creator, gizmo, admin panels), the player ownable businesses, Discord roles,
logs and the language switch.

It replaced the closed `tgiann-core`. Licensed under the [LGPL-3.0](COPYING.LESSER): use it from any script, open or
closed; changes to the library itself stay open.

## Requirements

- [ox_lib](https://github.com/overextended/ox_lib)
- [oxmysql](https://github.com/overextended/oxmysql)
- One framework: ESX, QBCore, Qbox or ai-core. Supported inventories: tgiann-inventory, ox_inventory,
  qb-inventory, codem-inventory, origen_inventory, core_inventory, ESX's own, or your own in `custom`.

## Installation

1. Download `tgiann-lib.zip` from the [latest release](../../releases/latest) and put `tgiann-lib` in your resources
   folder. If you still have an old `tgiann-core` folder, delete it: the scripts that need the library now ask for
   `tgiann-lib`.
2. Start it after the framework, ox_lib and oxmysql, and before every `tgiann-*` script:

   ```cfg
   ensure oxmysql
   ensure ox_lib
   ensure es_extended   # or qb-core / qbx_core / ai-core
   ensure tgiann-lib
   # then the tgiann-* scripts
   ```

3. The tables are created on the first start (`config.autoCreateDatabase = true`). To create them yourself, set it
   to `false` and run `sql.sql`.

Update every TGIANN script together with the library: an older script that still asks for `tgiann-core` will not start.

## Configuration

| File | What it holds |
|---|---|
| `configs/config.lua` | language, money and time format, police jobs, UI color, item and vehicle picture urls, dark mode, commands, framework and inventory resource names |
| `configs/discordConfig.lua` | Discord guild and bot token for role checks (server only) |
| `configs/logConfig.lua` | where the logs of every TGIANN script go: Discord, Fivemanage or FiveM Stats (server only) |
| `configs/webhookConfig.lua` | webhooks of the player ownable businesses (server only) |
| `configs/playerOwnableConfig.lua` | the player ownable (business / boss panel) override |
| `languages/*.lua` | texts |

Documentation: [docs.tgiann.com/scripts/tgiann-lib](https://docs.tgiann.com/scripts/tgiann-lib).

## Using it from your own resource

Add the import to `shared_scripts`, after `@ox_lib/init.lua`:

```lua
shared_scripts {
    "@ox_lib/init.lua",
    "@tgiann-lib/init.lua",
}
```

This gives the resource the `tgiLib` global. Functions that need nothing kept in tgiann-lib run inside your resource;
the rest are read from the library on first use. Optional helpers you can load the same way:

| File | What it gives |
|---|---|
| `@tgiann-lib/lib/events.lua` | the player load / unload / job events, the same on every framework |
| `@tgiann-lib/lib/lang.lua` | language helpers that read `config.lang` and `config.langs` |
| `@tgiann-lib/lib/resources.lua` | which other resources run, kept current while they start and stop |
| `@tgiann-lib/lib/accent.lua` | the accent color of the TGIANN UIs |

When tgiann-lib restarts, what your resource registered in it (targets, hooks, items) is lost: restart your resources
with it.

## Building the UI

The NUI source is in `tgiann-lib/ui/project` (React 19, Vite, Tailwind v4).

```sh
cd tgiann-lib/ui/project
bun install
bun run build   # writes tgiann-lib/ui/build
```

FiveM runs the NUI in Chromium 144.

## Third-party code

The UI build bundles [React](https://react.dev) (MIT), [Redux Toolkit](https://redux-toolkit.js.org) (MIT),
[Motion](https://motion.dev) (MIT), [three.js](https://threejs.org) and [React Three Fiber](https://r3f.docs.pmnd.rs)
(MIT), [TanStack](https://tanstack.com) (MIT), [React Icons](https://react-icons.github.io/react-icons/) (icons under
their own licenses, see that project), [Moment.js](https://momentjs.com) (MIT) and the [Inter](https://rsms.me/inter/)
and [Roboto](https://fonts.google.com/specimen/Roboto) fonts (SIL OFL 1.1 / Apache 2.0).

## License

Copyright (C) TGIANN.

This program is free software: you can redistribute it and/or modify it under the terms of the GNU Lesser General
Public License as published by the Free Software Foundation, version 3 ([COPYING.LESSER](COPYING.LESSER), which
builds on the GNU General Public License in [COPYING](COPYING)).

Contributions: see [CONTRIBUTING.md](CONTRIBUTING.md).
