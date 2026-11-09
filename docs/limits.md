# Limits

**English** | [العربية](ar/limits.md)

Janus is deliberately narrow. This document lists what it supports, what it leaves out, and the behaviour a user should expect at the edges.

## Platform support

| Area | Support |
| --- | --- |
| Operating system | Linux only. The PTY layer uses `openpty`, `fork` and `login_tty`; the event and frame loop uses Linux syscalls directly. |
| Architecture | x86_64 is built and tested. No other architecture is in the test matrix. |
| C library | Built and tested against glibc. Other libc builds are not verified. |
| Display protocol | Wayland only. There is no X11 backend and no XWayland-specific path. |
| Compositor features | A compositor that provides `wl_shm` and `xdg_wm_base`. Vulkan is optional. |
| GPU | A Vulkan ICD enables the WSI path. Without one, or with `PHANTOM_FORCE_SOFTWARE=1`, Janus rasterizes into shared memory on the CPU. |
| Packaging | None. There are no distro packages, release archives or signed binaries. The application is built from source. |

The window defaults to 1120 by 700 logical pixels with an 18 px UI size. There is no font size, scale or window geometry setting.

## Terminal compatibility

Janus implements a VT100 and xterm subset in the parser owned by each pane. It is enough for shells, Vim, less, Git, and ordinary command output. It is not a complete xterm.

Supported:

- Cursor movement: CUP/HVP, CUU, CUD, CUF, CUB, CNL, CPL, CHA, VPA and absolute positioning.
- Erasing and editing: ED, EL, ECH, insert and delete characters, insert and delete lines.
- Scrolling: line feed, reverse index, scroll up and down, and DECSTBM scroll regions.
- Cursor state: save and restore, cursor visibility.
- Alternate screen: modes 1049, 1047 and 1048.
- SGR: reset, bold, underline flag, reverse, the 16-colour and bright ranges, 256-colour (`38;5` and `48;5`) and 24-bit colour (`38;2` and `48;2`).
- Bracketed paste: mode 2004, with paste wrapping in `CSI 200 ~` and `CSI 201 ~`.
- Synchronized output: mode 2026, including the DECRQM query and the two-second hold timeout.
- Kitty keyboard protocol: flag set, push and pop, plus the `CSI ? u` query.
- UTF-8 input with replacement characters for malformed sequences.
- OSC 0 and OSC 2 titles are parsed. OSC 7501 status is parsed and ignored.

Not supported:

- Italic, dim, blink and strikethrough. Their SGR codes are ignored.
- Underline rendering. The attribute is parsed and stored, but no underline quad is emitted.
- Bold typefaces. Bold changes the resolved colour instead of selecting a bold glyph.
- Double-width characters and combining marks. Every codepoint occupies one cell; wide glyphs and marks will misalign.
- DEC special graphics. The character set designation is consumed and ignored, so line-drawing sequences that depend on it appear as literal ASCII letters.
- Mouse reporting. Modes 1000, 1002, 1003 and 1006 are parsed and ignored, so a child never receives pointer events.
- The alternate screen has no scrollback, so the wheel does nothing there and is still not forwarded to the child.
- OSC 8 hyperlinks, OSC 52 clipboard access and terminal shell-integration marks.
- Inline images: sixel, iTerm2 images and the kitty graphics protocol are not parsed, and DCS payloads can be printed as text.
- Cursor shape requests (DECSCUSR), focus reporting and application keypad modes beyond consuming the sequence.
- A bell. BEL is ignored.
- Window title updates. OSC titles are parsed into a buffer that the Janus UI does not read; the Wayland title stays `janus`.
- Scrollback search, bookmarks or text reflow on resize.

Copy is limited to the visible screen rows. Scrolling changes which rows are visible, and therefore which rows can be selected. The 10,000-line scrollback ring is addressable with the wheel but not selected in one operation.

## Application behaviour

- Panes are tabs. One grid is visible, chosen from the tab bar. There are no splits, tiling, floating panes or nested layouts.
- There is no detach, reattach, session persistence or remote control. Janus is not a multiplexer server and accepts no second client.
- There is no configuration file, key rebinding, theme editor or font selection. Three themes are compiled in and cycled from the tab bar.
- `--shell` accepts one executable path and no arguments. A shell that needs login or custom flags must be wrapped in a script.
- IME events are ignored. Composing text through an input method does not work.
- There is no accessibility layer, screen-reader support or high-contrast mode beyond the three themes.
- Clipboard copy is best effort. It requires the compositor to expose a data-device manager; without one the copy is dropped. Paste depends on the compositor sending a paste event. There is no primary-selection copy and no middle-click paste.
- Resizing a pane keeps the last visible rows and discards older scrollback. History does not reflow.
- A child that exits leaves its pane in place with the last grid visible. The pane must be closed with `Ctrl+W` or the context menu.
- Each pane reserves its scrollback ring on creation, about 16 MB at the 100 by 30 startup geometry and more after a wider resize.
- The tab bar draws at most 32 pane chips. Additional panes remain reachable with `Ctrl+Tab` but have no chip.
- A frame has a budget of 65,536 quads. A frame that exceeds it fails instead of truncating silently.
- The window title is fixed at `janus`, and the application id is `janus`.
- Panes run with the user's full environment and privileges. Janus is not a sandbox.

## What it will not do

Janus will not replace tmux or screen, because it has no server, detach or session model. It will not run on X11, macOS or Windows. It will not display inline images, forward mouse input to terminal programs, render every xterm attribute, or expose an accessible interface. It is not a drop-in replacement for a full terminal emulator, and it is not packaged or released.
