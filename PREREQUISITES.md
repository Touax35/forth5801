# Prerequisites

The repositories of the workspace must be side by side.

`sdcc-pc1500`, `ucsim5801`, `sail5801` and `lhconf` are not public yet. Without access to them, you can read the sources and run the unit tests of the shell (`python3 -m unittest discover tests` in `forthsh`, Python 3 only), but you cannot build or run the Forth system.

| Program | Needed for | Tested version |
|---|---|---|
| `sdaslh5801`, `sdld` (from `sdcc-pc1500`) | Every build | the workspace copy |
| `ucsim_lh5801` (from `ucsim5801`) | Run and test | the workspace copy |
| `cpu_sail` (from `sail5801`, `make build`) | `make sail`, `make sailtest`, `make test` | Sail 0.20.1 |
| PC-1500 ROM (`lhconf/rom/pc1500`) | The Sail runs | |
| Python 3 | Build tools and tests | 3.15 |
| GNU `timeout` (coreutils) | The test scripts | 9.12 |
| `make`, a POSIX shell | Everything | |

On macOS, install `timeout` with `brew install coreutils`. The tests were run on macOS 27.2 (Apple silicon).
