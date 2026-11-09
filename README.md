# Janus

<p align="center"><img src="assets/brand/product.svg" alt="Janus" width="64" height="64"></p>

**English** | [العربية](README.ar.md)

Janus is a GPU-rendered terminal for Linux. Its panes are real PTY children, and each pane's VT parser and cell grid live inside the application process. There is no terminal daemon and no multiplexer engine.

<p>
  <a href="https://github.com/Sifr-Dev/janus/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/Sifr-Dev/janus/actions/workflows/ci.yml/badge.svg"></a>
  <img alt="Zig 0.17.1" src="https://img.shields.io/badge/ZIG-0.17.1-ffb86b?logo=zig&logoColor=white">
  <img alt="Tests: 19 passing" src="https://img.shields.io/badge/TESTS-19_PASSING-39c5cf">
  <img alt="License: MIT" src="https://img.shields.io/badge/LICENSE-MIT-2ea043">
</p>

## What it is

Janus runs as one process on a Wayland session. The window, GPU device, text atlas and event loop come from Phantom, the framework it is built on. Each pane is a child process attached to a pseudo-terminal, and the terminal state for that pane lives inside Janus: parser, cell grid, scrollback and selection.

The code calls them panes; the tab bar treats them as tabs. One grid is visible at a time. Janus does not split the window into tilings.

Janus is for Linux and Wayland users who want a small terminal whose runtime footprint is the binary, libc, the compositor and an optional Vulkan driver. It is also a readable reference application for Phantom. It suits people who need Vim, less and readline to receive exactly the bytes they expect from the keyboard.

Janus is not the right tool for session persistence, remote detach, split layouts, inline images, mouse-aware terminal programs, X11, macOS or Windows. [docs/limits.md](docs/limits.md) states the boundary in full.

## Janus and Phantom

Phantom is the framework: a Wayland protocol client, window and surface handling, a Vulkan device and swapchain, shader and text atlas, immediate-mode widgets, and the PTY, VT and grid primitives. Janus is the application: the pane list, focus, tab bar, theme choice, selection and clipboard policy, key semantics and startup shell.

Phantom is a Zig package pinned in `build.zig.zon`. It is not a sibling checkout, a shared library or a runtime service. Zig fetches the release archive and compiles the modules into the binary. Nothing installs Phantom, links a Phantom library, starts a Phantom daemon or reads a Phantom filesystem tree at runtime. The `standalone` build step enforces that last property.

```zig
.phantom = .{
    .url = "https://github.com/Sifr-Dev/Phantom/releases/download/v0.3.0-rc.2/phantom-0.3.0-rc.2.tar.gz",
    .hash = "phantom-0.3.0-rc.2-MNCQvOmVFABVrRk5Rjw5ZFdWkHvMFWRoclPjgQHBKD1w",
},
```

The archive is immutable and hash-pinned, so a build consumes the framework bytes that were published, not whatever a branch contained that day.

```zig
const phantom = b.dependency("phantom", .{ .target = target, .optimize = optimize });
const term = phantom.module("phantom-term");
```

The `phantom-term` module re-exports the core runtime, input, UI, PTY, VT and grid modules. Janus imports that single module and builds its own application code on top.

Janus is not Nebula. Nebula is the separate multiplexer and engine product. Janus opens its panes directly and does not use Nebula at runtime.

## What it does

- **PTY panes as tabs.** `Ctrl+T` starts `$SHELL` (or the path passed with `--shell`), `Ctrl+W` closes the focused pane, and `Ctrl+Tab` cycles. Each child runs in its own process on a fresh PTY, and its pane holds a live VT parser and cell grid.
- **Exact key delivery.** Plain Esc reaches the focused child as `0x1b`, Alt+Esc as `ESC ESC`, and a child that enables the kitty keyboard protocol receives the encoded form. Janus chords are modifier-gated so they cannot steal keys from Vim or readline.
- **Scrollback and selection.** Every pane keeps a 10,000-line ring. The wheel scrolls it, dragging selects cells and copies on release, and `Ctrl+Shift+C` / `Ctrl+Shift+V` copy and paste.
- **GPU rendering with a software path.** Phantom turns Janus quads into pixels through Vulkan when an ICD and swapchain are available, and through shared memory otherwise. A bounded run reports `render path = vulkan-wsi` on the GPU path or `render path = software-shm` with `PHANTOM_FORCE_SOFTWARE=1`. Three themes ship in the binary.
- **Standalone executable.** `zig build dist` installs `zig-out/bin/janus`. `ldd` lists libm, libc and the ELF loader only: the Wayland protocol client is compiled in, and libvulkan is loaded with `dlopen` when the GPU path is used.
- **Embedded font.** The default font (Instrument Sans, SIL Open Font License) is compiled into the executable, so no system font is required.
- **Small CLI.** `--shell PATH` selects the startup shell; `--help` and `--version` print usage and the version.

## Build and quick start

Requirements: Zig 0.17.1 (the version pinned by `minimum_zig_version` and by CI), Linux on x86_64, a Wayland compositor, and a Vulkan ICD or the software path. The tests need no display, compositor or GPU.

From a checkout of this repository:

```sh
zig build
zig build test --summary all
zig build dist -Doptimize=ReleaseSafe
./zig-out/bin/janus --version
PHANTOM_MAX_FRAMES=60 ./zig-out/bin/janus
```

The first build fetches and compiles the pinned Phantom package; no Phantom checkout is needed. The last command opens a window on the current Wayland session, spawns a shell and exits after 60 presented frames. Remove `PHANTOM_MAX_FRAMES` for normal interactive use, and add `PHANTOM_FORCE_SOFTWARE=1` to exercise the software path. Janus uses `$SHELL`, then `/bin/sh`, unless `--shell` names another program.

## Verification

On 2 December 2026, on a Ryzen 7 7435HS with an RTX 4060 Laptop GPU, Wayland and Zig 0.17.1, `zig build`, the ReleaseSafe build, `zig build dist` and `zig build standalone` all exited 0. `zig build test --summary all` reported **19 of 19 tests passed**: 2 application tests in `tests/app_test.zig` and 17 input tests in `tests/input_test.zig`. Both smoke runs, GPU and software, printed `WAYLAND_PROTOCOL_OK frames=60` and exited 0.

The full inventory, the exact observed output and the uncovered areas are in [docs/verification.md](docs/verification.md).

## Architecture

The frame loop drains every pane's PTY, feeds the bytes to that pane's VT parser, builds the background, tab bar, selection and focused grid as quads, and hands the quad list to Phantom for presentation. The process model, PTY handling, pane lifecycle and GPU path are described in [docs/architecture.md](docs/architecture.md).

```text
src/main.zig      entry point, CLI arguments, runtime options
src/app.zig       pane collection, focus, spawn, close, frame drain
src/pane.zig      one PTY child, one VT parser, one grid
src/frame.zig     drain, mode 2026 hold, chrome, selection, glyph quads
src/input.zig     key translation, shortcuts, paste, resize, mouse
src/select.zig    cell hit-testing, selection text, clipboard copy, highlight
src/bench.zig     frame accounting
src/util.zig      $SHELL lookup and RSS reading
tests/            application lifecycle and input fidelity suites
```

The Arabic editions of the architecture, verification and limits pages are
under [docs/ar/](docs/ar/architecture.md).

## Keyboard

Esc belongs to the terminal, not to Janus. A plain Esc is written to the focused child's PTY as `0x1b`, or as `CSI 27u` when the child enabled the kitty keyboard protocol. Janus actions use modifier-gated chords:

| Chord | Action |
| --- | --- |
| `Ctrl+Shift+Q` | Quit Janus |
| `Ctrl+T` | New pane |
| `Ctrl+W` | Close pane |
| `Ctrl+Tab` / `Ctrl+Shift+Tab` | Cycle panes |
| `Ctrl+Shift+C` / `Ctrl+Shift+V` | Copy selection / paste |
| `Ctrl+Shift+End` | Jump to live output |
| wheel | Scrollback |
| drag-select | Copy selection on release |

## What it does not do

- Janus runs only on Linux with Wayland. There is no X11 backend and no macOS or Windows support.
- Panes are tabs. There are no split panes, tiled layouts or floating windows.
- There is no detach, session restore, remote control or multiplexer server.
- There is no configuration file, key rebinding or font selection. `--shell` accepts a program path but not arguments.
- Child programs do not receive mouse reports. The wheel always scrolls Janus history, and clicks are used for selection and menu actions.
- Rendering, resizing, selection, clipboard transfer, paste and the GUI workflow are outside the automated test suite.
- Janus is not packaged or released. Build it from source.

[docs/limits.md](docs/limits.md) covers platform support, terminal compatibility and the remaining boundaries.

<p align="center"><picture><source media="(prefers-color-scheme: light)" srcset="assets/brand/lockup-horizontal-light.svg"><img src="assets/brand/lockup-horizontal-dark.svg" alt="Sifr" width="240"></picture><br><sub><a href="https://sifr.is-a.dev/p/janus/">Janus</a> · part of <a href="https://sifr.is-a.dev">Sifr</a></sub></p>

## License

MIT. Copyright (c) 2026 Mohamed Salahy. See [LICENSE](LICENSE).
