# Verification

**English** | [العربية](ar/verification.md)

This document records what the automated suite covers, the evidence collected from a real build, and the areas where there is no automated coverage.

## Environment

The measurements below were taken on 2 December 2026:

| Item | Value |
| --- | --- |
| CPU | AMD Ryzen 7 7435HS, 16 threads |
| GPU | NVIDIA GeForce RTX 4060 Laptop GPU |
| Session | Wayland |
| Kernel | 7.3.6-zen1-1-zen |
| Zig | 0.17.1 |

## Commands and results

Run from the repository root:

```sh
zig build
zig build test --summary all
zig build -Doptimize=ReleaseSafe
zig build dist -Doptimize=ReleaseSafe
zig build standalone
```

Observed:

- `zig build` exited 0.
- `zig build test --summary all` exited 0 with `Build Summary: 5/5 steps succeeded; 19/19 tests passed`. The application binary ran 2 tests in 36 ms; the input binary ran 17 tests in 378 ms.
- `zig build -Doptimize=ReleaseSafe` exited 0.
- `zig build dist -Doptimize=ReleaseSafe` exited 0 and installed a 5.6 MB `zig-out/bin/janus`.
- `zig build standalone` exited 0 and printed `STANDALONE_OK: system libraries only, no Phantom at runtime`.

The standalone check reports:

```text
ldd:  linux-vdso.so.1
ldd:  libm.so.6
ldd:  libc.so.6
ldd:  /lib64/ld-linux-x86-64.so.2
NEEDED libm.so.6
NEEDED libc.so.6
NEEDED ld-linux-x86-64.so.2
```

No Wayland library and no Vulkan library appear, because the Wayland client is compiled in and Vulkan is loaded with `dlopen` only when the GPU path is used.

The CLI paths were also exercised:

```sh
./zig-out/bin/janus --version
./zig-out/bin/janus --help
./zig-out/bin/janus --shell
```

`--version` printed `janus 0.1.0` and exited 0. `--help` printed the option list and shortcut table and exited 0. `--shell` without a value printed `janus: --shell requires a path` and exited 2.

## Smoke runs

Both runs used a real Wayland session and a real shell child, and both exited 0 after the frame cap:

```sh
PHANTOM_MAX_FRAMES=60 ./zig-out/bin/janus
PHANTOM_MAX_FRAMES=60 PHANTOM_FORCE_SOFTWARE=1 ./zig-out/bin/janus
```

GPU path output from one run:

```text
phantom: scale=1 fractional=false (opts 1120x700 -> 1120x700 device px)
phantom: WSI swapchain active (944x1026 format 37)
phantom: render path = vulkan-wsi
JANUS_PANE_SPAWN id=1 cmd=/usr/bin/fish cols=100 rows=30
phantom: WAYLAND_PROTOCOL_OK frames=60
JANUS_EXIT frames=61 total_onframe_ms=3.0 rss_kb=190200 bytes_in=83
```

Software path output from one run:

```text
phantom: scale=1 fractional=false (opts 1120x700 -> 1120x700 device px)
phantom: render path = software-shm
JANUS_PANE_SPAWN id=1 cmd=/usr/bin/fish cols=100 rows=30
phantom: WAYLAND_PROTOCOL_OK frames=60
JANUS_EXIT frames=61 total_onframe_ms=4.3 rss_kb=24296 bytes_in=83
```

The protocol counter reports 60 presented frames; the shutdown counter accounts one additional application frame in which the cap was observed. RSS and timing vary between runs and between GPU and software paths, so these lines are evidence that both paths start, read from a child, present and shut down, not performance numbers.

## Test inventory

`zig build test` runs two independent test binaries, both built with the pinned `phantom-term` module.

### `tests/app_test.zig`: 2 tests

1. `Janus creates and closes a real pane without a display or engine` spawns `/bin/sh -c "printf JANUS_TEST_OUTPUT; sleep 1"`, drains the PTY until bytes arrive, checks that the pane and grid exist, closes the pane, and checks that the list is empty.
2. `focus cycles across panes and closing one preserves a valid focus` spawns two shells, cycles focus, closes panes one at a time, and checks that the focus index and grid pointer stay valid.

### `tests/input_test.zig`: 17 tests

Pure translation, 9 tests:

1. `plain Esc forwards 0x1b to the child instead of quitting or scrolling`
2. `Esc still forwards and never quits while the view is scrolled up`
3. `Alt+Esc forwards the xterm ESC ESC sequence`
4. `Ctrl+Shift+Q is the documented quit chord and writes nothing to the child`
5. `Ctrl+Shift+Q quits even when the child enabled kitty enhancement`
6. `Ctrl+Shift+End replaces Esc as the jump-to-live shortcut`
7. `kitty-enabled child receives Esc as CSI 27u`
8. `existing navigation and Ctrl shortcuts keep their bytes`
9. `key release without kitty event types is not forwarded twice`

Real PTY integration, 8 tests:

1. `PTY: a lone Esc reaches the child as exactly one 0x1b byte`
2. `PTY: Esc while scrolled up is forwarded, not consumed for scroll-to-bottom`
3. `PTY: Vim-style Esc then :q<Enter> arrives byte-exact`
4. `PTY: Alt+Esc delivers the two-byte ESC ESC prefix`
5. `PTY: Ctrl+Shift+Q does not reach the child and reports quit once`
6. `PTY: kitty-enabled child receives Esc on the wire as CSI 27u`
7. `PTY: quitting still works after Esc, so the terminal is not wedged`
8. `PTY: a child that only advances on Esc actually advances`

The integration harness runs a child that executes `stty raw -echo` and then `od -An -tx1 -v -w1`, prints `READY`, and reports every byte it receives as a hex line. The tests feed keys through `input.handleKey`, the same path the running application uses, and assert the exact hex bytes that arrive at the child. One test is behavioural rather than byte-level: the child blocks on a single raw byte and prints `ESCAPED_OK` only when that byte is `0x1b`.

## What the tests prove

- A pane can be spawned on a real PTY, drained and closed with no display, compositor or GPU.
- Focus and close operations preserve a valid focused pane.
- Esc is never consumed by Janus, including while the viewport is scrolled back, under the kitty protocol, and after another key.
- The documented application chords do not leak bytes to the child, and `Ctrl+Shift+Q` still quits when kitty enhancement is active.
- Navigation, Enter, Backspace, Tab, Ctrl+letter and Alt+letter produce the expected terminal bytes.
- Key releases are not duplicated to children that did not negotiate kitty event types.
- A child that waits for Esc receives it on the wire and can proceed.

## What is not covered

- **Pixels and rendering.** There is no golden-image, screenshot or GPU readback test. The Vulkan WSI, Vulkan-over-shm and software paths are exercised only by the manual smoke runs above.
- **Compositor interaction.** Keyboard layout, key repeat, focus changes, IME events, window close and clipboard ownership are handled by Phantom and are not driven in tests. The `ime` event is ignored by Janus entirely.
- **Selection and clipboard.** Cell hit-testing, selection text extraction, highlight quads and the Wayland data-device transfer have no automated test.
- **Paste.** Bracketed paste, plain paste and the file-drop path are untested.
- **Resize.** The `TIOCSWINSZ` call, `SIGWINCH` delivery to the child, grid reflow and the loss of scrollback on resize are untested.
- **Chrome.** The tab bar, theme button, new-pane button, status bar and context menu have no test.
- **Multi-pane key routing.** Focus cycling is tested directly on `App`, and `Ctrl+Tab` translation is tested as an action, but the two are not tested together through `onEvent`.
- **CLI validation.** `--shell`, `--help`, `--version` and the unknown-argument path were checked by hand, not by the suite.
- **VT conformance.** There is no `vttest`-style suite and no parser fuzzing. The tests use simple line output; SGR colours, alternate screen, scroll regions, wide characters and malformed sequences are not asserted.
- **Child exit.** The suite closes live panes but does not assert what happens to a pane after its child exits on its own.
- **Performance and memory.** `JANUS_BENCH` and `JANUS_EXIT` are diagnostic output. Nothing fails a build on a timing or RSS regression.
- **Standalone linkage.** `zig build standalone` is a separate step, not part of `zig build test`. CI runs it after the release build.
- **Leaks in a GUI session.** The test allocator checks the test paths only. There is no leak or resource check for a long-running interactive session.

## CI

`.github/workflows/ci.yml` runs on `ubuntu-24.04`, downloads Zig 0.17.1 with a SHA-256 check, then runs `zig build`, `zig build test --summary all`, `zig build -Doptimize=ReleaseSafe` and `zig build standalone`. The runner has no Wayland compositor, so CI proves the headless build, the test suite and the linkage check. It does not run the smoke commands, because they need a live session.

The test suite also assumes a POSIX `/bin/sh` plus `stty`, `od`, `dd`, `tr` and `sleep`. Those are present on the CI image and on the verification host. Different coreutils or shell behaviour is not part of the test matrix.
