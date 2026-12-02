![](../../workflows/gds/badge.svg) ![](../../workflows/docs/badge.svg) ![](../../workflows/test/badge.svg) ![](../../workflows/equiv/badge.svg)

# Tetris attempt, 1x1

**Original design:** [Trynnagetmyxboxback/tt-tetris-attempt](https://github.com/Trynnagetmyxboxback/tt-tetris-attempt) by George Thomas.

A falling-block VGA game for Tiny Tapeout (GF180), by George Thomas. This is a 1x1-tile version of
[tt-tetris-attempt](https://github.com/Trynnagetmyxboxback/tt-tetris-attempt), which uses 1x2 tiles.
The design was rewritten to save area; the game and the picture are the same apart from the fixes listed in
[docs/info.md](docs/info.md).

## Tests

- `test/`: cocotb checks, also run on the gate-level netlist.
- `test/equiv/`: a Verilator run that compares the picture with the original 1x2 design on every clock, and the
  fixed game with a C++ model of the rules on every frame.

```sh
make -C test
make -C test/equiv
```

Licensed under Apache 2.0, as the original is.
