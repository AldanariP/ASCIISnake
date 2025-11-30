# AsciiSnake

A terminal Snake game for your terminal that renders the board using Unicode Braille characters (U+2800 block). The origianl idea comes from this repo https://github.com/epidemian/snake where you play in the URL of a browser, this repo is a recreation of that in a terminal made in Zig.

### Controls
- Move: `WASD` or `HJKL` or Arrow keys
- Quit: `q` or `Ctrl+C`

## Requirements
- Zig >= 0.15.1 for building the game
- A terminal that supports UTF‑8 and Unicode Braille characters
- A POSIX-like terminal that supports raw mode is recommended

## Running
Clone the repository and build using Zig:

```bash
zig build -Doptimize=ReleaseFast
```

The result binary is in .zig-out/bin, put it anywhere and run it :)

### Command-line options
The game accepts these options:

```text
-h, --help             Display help
-s, --size <usize>     Game size in characters (each character is two cells wide)
-l, --length <usize>   Initial length of the snake (in cells)
```

Examples:

```bash
zig build run -- -s 12 -l 5
./zig-out/bin/AsciiSnake --size 16 --length 4
```