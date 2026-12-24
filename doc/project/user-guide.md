# User guide

SPDX-License-Identifier: GPL-3.0-or-later
Copyright (C) 2026 Lionel Tchernatinsky (lionel@tchernatins.ky)

Install the programs of [PREREQUISITES.md](../../PREREQUISITES.md) first.

## Use Forth on your computer

```bash
cd cam5801
make console      # type Forth. BYE leaves
```

The [tutorial](../../cam5801/doc/tutorial.md) goes through the first words. The [how-to guides](../../cam5801/doc/howto.md) show how to run a file and how to add words.

## Use Forth on the PC-1500 ROM

```bash
cd cam5801
make sail         # the Sail emulator. ON (F12), DEL, then type CALL &3800
```

## Use the shell

```bash
cd forthsh
make sail         # ON (F12), DEL, then type CALL &0
```

The [shell user guide](../../forthsh/USER_GUIDE.md) describes the RUN line and the editor.

## Problems

| Problem | Cause and action |
|---|---|
| `timeout: command not found` | Install GNU coreutils |
| A build does not find `sdaslh5801` or `ucsim_lh5801` | Build `sdcc-pc1500` and `ucsim5801` next to this repository |
| `missing .../cpu_sail` | Run `make build` in `sail5801` |
| The banner prints again and again after `CALL &3800` | You typed `NEW0`, which clears the RAM that holds Forth. Start the emulator again and type `NEW` |
