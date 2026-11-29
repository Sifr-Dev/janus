# Janus

<img src="assets/negative-mark.svg" alt="Negative" width="64" height="64">

**English** | [العربية](README.ar.md)

A GPU-native terminal built on Phantom, with PTY-backed panes that live in the application process.

<p>
  <a href="https://github.com/Sifr-Dev/janus/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/Sifr-Dev/janus/actions/workflows/ci.yml/badge.svg"></a>
  <img alt="Zig 0.17.1" src="https://img.shields.io/badge/ZIG-0.17.1-ffb86b?logo=zig&logoColor=white">
  <img alt="Tests: 19 passing" src="https://img.shields.io/badge/TESTS-19_PASSING-39c5cf">
  <img alt="License: MIT" src="https://img.shields.io/badge/LICENSE-MIT-2ea043">
</p>

> **Framework dependency:** Phantom (`Sifr-Dev/Phantom`), consumed as a
> build-time package pinned in `build.zig.zon` at commit `cfc3684`
> (Phantom 0.2.0). The framework modules are compiled into the binary; nothing
> installs, links or spawns Phantom at runtime. The app name and repository slug are unchanged.

## What it is

Janus is a native terminal for Linux. Each pane spawns a real PTY and owns its
VT parser and cell grid; there is no client/server terminal daemon and no
multiplexer engine process. The UI is rendered as GPU quads through the Phantom
framework, with a software compositor fallback.

Janus is not Nebula. Nebula is the separate multiplexer/engine product; Janus
opens panes directly and does not require Nebula at runtime.

## Current capabilities

- **In-process PTY panes** — `src/pane.zig` (spawn, read, write, resize, close),
  covered by `zig build test` (`JANUS_PANE_SPAWN`, `JANUS_PANE_CLOSED` in
  `tests/app_test.zig`).
- **Pane creation, focus cycling and closing** — `src/app.zig`;
  `tests/app_test.zig` asserts the focus and close order.
- **Exact key-to-PTY fidelity** — `tests/input_test.zig` (17 tests) checks the
  bytes a child receives, including real-PTY tests. A swallowed key fails the
  build.
- **Scrollback, drag selection and clipboard copy** — `src/select.zig`,
  `src/input.zig`; release-on-drag copy and `Ctrl+Shift+C`/`Ctrl+Shift+V` paths.
- **GPU rendering with software fallback** — `src/frame.zig`; a bounded run
  prints `render path = software-shm` or `vulkan-gpu-ui` and
  `WAYLAND_PROTOCOL_OK frames=60`.
- **Standalone executable** — `zig build dist` installs `zig-out/bin/janus`;
  `ldd` reports only the C loader and libc, with Wayland dlopen()d at runtime.
- **Embedded font** — the default font and its OFL license are compiled into the
  executable; no system font is required.

## Quick start

```sh
git clone https://github.com/Sifr-Dev/janus.git janus
cd janus
zig build                       # fetches Phantom from the pin in build.zig.zon
zig build dist -Doptimize=ReleaseSafe
./zig-out/bin/janus [--shell /path/to/shell]
```

Requirements: Zig 0.17.1, a Wayland compositor, and a Vulkan ICD or the software
path. The tests need no display, compositor or GPU. No Phantom checkout or
installation is needed: `zig build` fetches the pinned package.

## Phantom dependency

Phantom is a build-time Zig package, not a sibling checkout and not a runtime.
`build.zig.zon` pins the released commit:

```zig
.phantom = .{
    .url = "git+https://github.com/Sifr-Dev/Phantom#cfc3684d99c967220ff4cf9d0cdb9874833bc878",
    .hash = "phantom-0.2.0-MNCQvL0SEQC4TRxD0xep3cPDqch8lXQxxq7cygW6dH9G",
},
```

The `git+https` form is deliberate: a checkout puts `build.zig.zon` at the package
root, whereas a GitHub `archive/<sha>.tar.gz` download wraps everything in a
`Phantom-<sha>/` directory, which Zig treats as a package without a manifest.

`build.zig` consumes the dependency through the package graph:

```zig
const phantom = b.dependency("phantom", .{ .target = target, .optimize = optimize });
const term = phantom.module("phantom-term"); // also: "phantom", "phantom-audio"
```

Janus imports `phantom-term`, which re-exports the core runtime, input and UI
modules. The modules are compiled into `janus`; `ldd` shows only libc, libm and
the ELF loader (`zig build standalone` enforces this).

For local development against an unpacked Phantom checkout, override the
dependency temporarily — do not commit it:

```sh
zig fetch --save=phantom ../Phantom
zig build && zig build test
git checkout build.zig.zon      # restore the pinned release dependency
```

Bounded smoke run on an existing Wayland session:

```sh
PHANTOM_MAX_FRAMES=60 PHANTOM_FORCE_SOFTWARE=1 ./zig-out/bin/janus
```

## Verification

Run on this host (Ryzen 7 7435HS, RTX 4060 Laptop, Wayland, Zig 0.17.1):

```sh
zig build
zig build test --summary all
zig build -Doptimize=ReleaseSafe
zig build standalone            # ldd/NEEDED proof: system libraries only
```

Observed: build and release build exit 0; `zig build test` exits 0 with
**19 tests passed** — `tests/app_test.zig` 2 and `tests/input_test.zig` 17.
The bounded run above exits 0 after 60 frames on the software path, spawning a
real shell and reporting `rss_kb=27456`.

## Architecture

```
src/main.zig      entry point, CLI args, frame loop wiring
src/app.zig       pane collection, focus, layout and lifecycle
src/pane.zig      PTY spawn/read/write/resize/close, VT state per pane
src/frame.zig     convert grids and selection to Phantom draw quads
src/input.zig     key translation, shortcuts, paste and file-drop
src/select.zig    cell hit-testing, selection range and clipboard copy
tests/            application lifecycle and input-fidelity suites
```

## Keyboard semantics

Esc is a terminal key, not a Janus shortcut: a plain Esc is written to the
focused child's PTY as `0x1b` (or `CSI 27u` when the child enabled the kitty
keyboard protocol). Janus actions are modifier-gated:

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

## Limitations

- Rendering and interactive workflows have no automated regression suite; the
  tests cover pane state and key bytes, not pixels or a driven GUI session.
- Font metrics and terminal width have been checked on one compositor and display.
- No packaged distribution artifacts yet; the binary is built from source.
- Screen-reader/accessibility behavior is not implemented or claimed.
- No configuration file format; flags and fixed chords only.

## Roadmap (NOT IMPLEMENTED)

- Interactive, render-level regression coverage.
- Cross-compositor font/width verification.
- Distribution packages and signed release artifacts.
- A documented configuration format and accessibility support.

## License

MIT — see `LICENSE`.
