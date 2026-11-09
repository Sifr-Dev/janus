# Architecture

**English** | [العربية](ar/architecture.md)

Janus is a terminal application, not a terminal server. It owns the window, the pane list and the key semantics, while Phantom supplies the platform layer and the terminal primitives. This document describes how those pieces fit and where the process boundaries are.

## Process model

Janus is one Linux process. It owns one Wayland connection and runs one event and frame loop. Panes are not threads, sockets or worker processes: a pane is a child process attached to a pseudo-terminal, and its terminal state is held in the Janus process.

There are three ways the process ends:

- `Ctrl+Shift+Q` is translated to a quit request.
- Closing the last pane quits. The input action reports quit when the pane list becomes empty, and the frame loop also requests quit if it observes an empty list.
- A compositor close event requests quit.

On exit, `App.deinit` walks the pane list. Each pane closes its PTY master and releases its grid. Closing a live PTY sends `SIGHUP` and `SIGKILL` to the child, reaps it, and closes the master descriptor. No pane outlives the application and no daemon is left behind.

Each pane child is created with `fork`, `login_tty` and `execvp`. The child becomes a session leader with the slave side as its controlling terminal. It inherits the environment of Janus and runs as the same user, so a pane is not a sandbox.

## PTY handling

`src/pane.zig` wraps one `Pty`, one `vt.Parser` and one `grid.Grid`:

```text
Pane
  id       monotonically increasing pane number
  pty      master fd, child pid, liveness
  parser   VT state machine and UTF-8 decoder
  grid     cells, scrollback ring, cursor, modes
  alive    false after EOF, EIO or a read error
```

Spawn uses `openpty` with an initial window size, `fork`, `login_tty` and `execvp`. The master descriptor is set to non-blocking. The slave descriptor is closed in the parent immediately, so the only handle Janus keeps is the master.

Each frame, `App.drainPanes` reads every live pane. A read uses a 64 KiB stack buffer and repeats until the master returns `EAGAIN`. A zero-length read or `EIO` means the child closed the PTY; the pane is marked dead and the loop stops reading it. The bytes that were read are fed to that pane's parser, which drives the cell grid and may set two query flags:

- `kbd_query` asks for the kitty keyboard flags. Janus answers with `CSI ? <flags> u`.
- `mode_2026_query` asks whether synchronized output is enabled. Janus answers with `CSI ? 2026 ; <state> $ y`.

Both replies are written back to the same PTY.

Resize uses `TIOCSWINSZ` on the master. The kernel delivers `SIGWINCH` to the child. The grid is resized to the new cell dimensions in the same event handler.

Writes loop until the whole buffer is accepted. On `EAGAIN` the writer polls for writability with a one-second timeout, which bounds a blocked write when a child stops reading.

## Pane lifecycle

`App` holds `panes: ArrayList(Pane)`, a `focused` index and `next_pane_id`. The application starts with one shell pane:

- The startup program is `--shell PATH` when supplied, otherwise `$SHELL`, otherwise `/bin/sh`.
- Before the window reports its real size, a new pane is sized at 100 columns by 30 rows. The first resize event recomputes the geometry from the font cell metrics and reflows every pane.
- `Ctrl+T`, the `+` button in the tab bar, and the context menu spawn a pane and focus it.
- `Ctrl+W` and the context menu close the focused pane. The pane is removed from the list, its child is signalled and reaped, and the focus index is adjusted so it always points at a valid pane when one remains.
- `Ctrl+Tab` and `Ctrl+Shift+Tab` cycle focus with a modulo step over the pane count.

A child that exits is marked dead but remains in the list. Its last grid stays visible and the status bar counts it as inactive until the pane is closed. Janus does not close a pane automatically on child exit.

Panes are tabs. The tab bar renders one chip per pane, up to 32 chips, and the frame renders only the focused grid. There is no split geometry, no nested layout tree and no second grid on screen. The pane id, not an OSC title, labels the chip.

The theme index is application-wide. The tab bar button cycles through the three themes compiled into Phantom's renderer, and every pane uses the current theme.

## Input and selection

`src/input.zig` keeps key translation pure. `translateKey` maps one `KeyEvent` to a `KeyAction` without side effects; `handleKey` then applies the action. This is what lets the tests drive the production key path with no Wayland runtime attached.

The translation order is:

1. Reserved Janus chords: `Ctrl+Shift+Q` and `Ctrl+Shift+End`.
2. Kitty encoding when the child enabled keyboard flags.
3. Release handling. A key release is dropped unless the child negotiated kitty event types, which prevents a duplicate press byte.
4. Plain Esc, Alt+Esc, navigation keys, printable text and application chords.

If no pane is focused, the two reserved chords are still handled; every other translation returns no action. Shortcut bytes are never written to the child.

Paste arrives as an event carrying text. When the child enabled bracketed paste, Janus wraps the text in `CSI 200 ~` and `CSI 201 ~`. If the text is a newline-separated list of paths, a file-drop convention, the paths are joined with spaces and pasted without brackets.

Mouse handling is Janus-owned. The wheel scrolls the focused grid's history rather than being forwarded to the child. A left press starts a selection and maps pixel coordinates to cells using the atlas cell metrics and a 38-pixel grid origin (34-pixel tab bar plus 4 pixels). Dragging extends the selection, and release copies it. The context menu offers copy, paste, new pane and close pane.

Selection text is extracted from the visible screen rows, not the scrollback ring. Scrolling before selecting changes what can be copied. Copy writes UTF-8 text to the Wayland data device when the compositor exposes one; otherwise the copy is dropped silently.

Resize reflows every live pane: the PTY gets the new size and the grid is rebuilt. The rebuilt grid keeps the last visible rows and drops old scrollback. A resize therefore shortens history rather than reflowing it.

## Rendering and the GPU path

The frame loop is `App.onFrame`, called by the Phantom runtime. It does four things:

1. Drain every pane's PTY into its parser.
2. If the focused grid has synchronized output enabled (mode 2026), skip the rest of the frame until the child clears it. A two-second timer force-releases the hold so a broken child cannot freeze the window.
3. Quit if the pane list has become empty.
4. Build the frame: a background quad, the tab bar and status bar through Phantom's immediate-mode widgets, selection highlight quads, and the focused grid's glyph quads. The resulting slice is assigned to `rt.extra_quads` for Phantom to present.

The application provides a 65,536-quad buffer. The renderer returns `error.TooManyQuads` if a frame exceeds it, so very large grids or selections fail the frame rather than overrunning memory.

Phantom chooses the presentation path at startup:

- `vulkan-wsi`: a Vulkan device was created, the text pipeline is live, and a swapchain presents directly to the Wayland surface.
- `vulkan-gpu-ui-shm`: the Vulkan text and UI pipeline is present, and frames are presented through a shared-memory buffer.
- `software-shm`: no Vulkan text pipeline; the same quad list is rasterized on the CPU into a shared-memory buffer.

Vulkan is loaded with `dlopen("libvulkan.so.1")`, so the executable has no link-time dependency on it. The Wayland protocol client is compiled directly into the binary; Janus does not link libwayland.

Text comes from an atlas built from the font embedded in the Phantom package, Instrument Sans. No system font lookup is performed. Cell width is the advance of `M`; cell height is the atlas line height.

Frame accounting is built in. Every 120 frames Janus prints `JANUS_BENCH` with the rolling average `onFrame` time, RSS and bytes read. At shutdown it prints `JANUS_EXIT` with total frames, total time and RSS. These counters are diagnostic output, not a benchmark gate.

## Module boundaries

| File | Responsibility |
| --- | --- |
| `src/main.zig` | CLI parsing, allocator and quad buffer setup, runtime options |
| `src/app.zig` | Pane collection, focus, spawn and close, PTY drain, framework hooks |
| `src/pane.zig` | PTY spawn and writes, VT feed, kitty and mode 2026 replies |
| `src/frame.zig` | Per-frame drain, mode 2026 hold, chrome, selection, glyphs, accounting |
| `src/input.zig` | Key translation, shortcut actions, paste, wheel, mouse, resize |
| `src/select.zig` | Pixel-to-cell mapping, selection text, clipboard copy, highlight quads |
| `src/bench.zig` | Frame counter and periodic `JANUS_BENCH` line |
| `src/util.zig` | `$SHELL` lookup and `/proc/self/status` RSS read |

Phantom provides the Wayland client, runtime, input events, Vulkan device and swapchain, text atlas, widgets, and the PTY, VT and grid types. The dependency is the `phantom-term` module of the pinned package. Janus does not patch or vendor Phantom, and no Phantom code is copied into this repository.

## Dependency boundary

`build.zig.zon` pins the immutable Phantom 0.3.0-rc.2 release archive by URL and package hash. `build.zig` consumes it through the package graph:

```zig
const phantom_dep = b.dependency("phantom", .{ .target = target, .optimize = optimize });
const term = phantom_dep.module("phantom-term");
```

The same module is imported by the application, the test binaries and the standalone check's executable. The `standalone` step runs `tools/check-standalone.sh`, which fails if `ldd` or `readelf -d` shows a Phantom library, a non-system `NEEDED` entry, or a dynamic Phantom symbol. The expected result is libm, libc and the ELF loader, nothing else.
