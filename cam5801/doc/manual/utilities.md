# Software utilities

These programs run on the host, in the directory `forth5801/cam5801`.

## Format notation

In a format, a word in capitals, such as `FILE`, stands for your own value. Items in square brackets are optional.

## Run a source file: make run

Format:

```sh
make run IN=FILE
```

Purpose: To run a Forth program and to get a copy of the session.

Remarks: A run stops after 60 seconds. Set the variable `TIMEOUT` for a longer run.

## Run without make: runforth.sh

Format:

```sh
tools/runforth.sh SIM IMAGE FILE
```

Purpose: The same, from any directory. `SIM` is the simulator, and `IMAGE` is a `.ihx` file.

## Type at the keyboard: console.sh

Format:

```sh
make console
```

Purpose: To start a session in your terminal. The variable `CONSOLE_TTY` names another input, such as a named pipe.

## Make a binary image: ihx2bin.py

Format:

```sh
python3 tools/ihx2bin.py FILE.ihx FILE.bin
```

Purpose: To change an Intel HEX file into the bytes that you load into memory. `make pc1500` does this for the PC-1500 image.

## Build and run on the PC-1500 emulator: make sail

Format:

```sh
make sail
```

Purpose: To run the PC-1500 build on the real ROM in the Sail emulator.

## Tests: make quick and make test

Format:

```sh
make quick
make test
```

Purpose: To test the kernel. `make quick` takes about 30 seconds, and `make test` about 10 minutes.
