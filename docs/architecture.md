# Architecture

This document is for people who change the library. Applications use only what `src/index.xl` exports.

## Layout

One folder per feature. `src/<feature>/index.xl` is the public API with its types and documentation, the same on every
platform; `macos.xl`, `windows.xl` and `linux.xl` beside it are the backends. The index picks one with `#if os` and calls it
as `backend.name(...)`.

| Folder | What it does |
| --- | --- |
| `core` | the window registry and the event queue; no OS calls |
| `loop` | `EventLoop`, `ActiveEventLoop`, `ApplicationHandler`; the backend waits for native events |
| `window` | `Window` and its attributes |
| `input` | `InputState`: every rule about keyboard, mouse and focus events; backends only read native events |
| `input/keymap` | pure key tables: native key code to `KeyCode` |
| `gamepad` | the gamepads; the pump of the loop polls them |
| `cursor`, `monitor`, `theme` | the mouse cursor, the monitors, light and dark |
| `menu`, `tray`, `dock` | menu bar and context menus, tray icons, Dock and task bar |
| `dialog`, `clipboard`, `shortcut`, `notification`, `system` | one desktop service each |
| `platform/<os>` | what several backends of one OS share: foreign functions, constants, the application object |

`dpi.xl`, `event.xl`, `error.xl`, `handle.xl` and `image.xl` hold the types all of them use.

## Dependencies

- `core`, `dpi`, `event`, `error`, `handle`, `image` and `input/index` import no backend, so their tests run on any host.
- A backend may import `core`, the shared types, `platform/<os>` and the types of its own `index.xl`. It imports another
  feature's backend only where the platform ties the two together (the pump hands X11 selection events to the clipboard; the
  tray and the Dock show a native menu that the menu backend builds).
- `menu`, `tray`, `dock`, `dialog` do not import `window`: they take a `RawWindowHandle`.

## Tests

- Unit tests are `@test fn` in an `#if test` block at the end of the file they test. An ordinary build leaves the block out.
- `test/<os>_events.xl` drives real windows from end to end. `test/run.sh` runs everything.
- Tests MUST NOT show a window or take the focus on macOS. In headless mode (`XL_WINDOW_HEADLESS=1`, and always in a test
  build) windows are created and answer as if they were shown, and stay off the screen.

## Text

- Text is a std `String`. A function that only reads it takes `*String`, one that keeps it takes `String`.
- `str` is for quoted constants and for the border in `platform/<os>`. UTF-16, `char *`, handles and COM objects MUST NOT
  leave a backend; `RawWindowHandle` and `RawDisplayHandle` are the exceptions.
- An event owns its text. The handler gets the event lent.

## Core functions a backend calls

- `windowEvent(id, ev)`, `deviceEvent(device, ev)`, `gamepadEvent(id, ev)`, `appEvent(ev)`: deliver an event. Safe inside a native callback at any
  time: while the handler runs, the event is queued.
- `requestRedraw(id)`: the platform asked for a repaint. `redrawNow(id)`: sends a pending redraw at once, for a platform
  that runs its own loop during a live resize.
- `windowClosed(id)`: the platform destroyed the window without `Window.close`.
- `requestExit()`, `exitRequested()`.

A backend does not know who takes the events. `runApp` registers a handler with `start`, and an event goes to it at once.
`pollEvent` calls `startPulling`: every event is queued then, and `next` takes the oldest.

## Contract of a backend

The index is the contract: a backend exports each function the index calls, with that signature. These points are not
visible in the signatures.

Loop: `init() -> Option<OsError>`, `nowNanos() -> i64`, `pump(timeoutNanos: i64)`, `wakeUp()`, `shutdown()`,
`rawDisplayHandle()`.

- `pump` waits for the first event at most `timeoutNanos` (-1: no limit, 0: do not wait), handles every event that is ready,
  and returns early when `core.exitRequested()`.
- `wakeUp` MUST be safe from any thread.
- `shutdown` runs after every window is closed. It releases what `init` took. Every function MUST stay callable afterwards
  and do nothing.

Window: `create(attrs: *WindowAttributes, id: u64) -> Result<*void, OsError>`, `destroy(native)`, and one function per method
of `Window`.

- `create` MUST NOT send events for the initial size, position, theme or scale. It calls `InputState.open` last.
- `destroy` may be called from inside any event callback, so the backend code that sent the event is still running.
  `destroy` closes the `InputState` and puts the record on a list that the next `pump` and `shutdown` free. Code that goes
  on after sending an event MUST NOT touch the native window without checking that the record is still open.
- A `Window` may be destroyed after `shutdown`.

## Windows

- The Win32 declarations are in `platform/windows/win32.xl`. A struct is `@repr(c)` and a `staticAssert` holds its size.
- What the system gives back is a class with `drop`: `FileDrops` (the OLE drop target), `ModeChange` (the video mode),
  `WaitTimer`, `Gamepads`. The window record holds the first two until WM_DESTROY.
- The message-only window of the loop gets what belongs to no window: raw input, devices, sleep, display changes.
- An API that Windows 10 1607 does not have is taken with `GetProcAddress`; without it the feature is `unsupported`.

## Rules for the events

- Sizes and positions are physical pixels. Positions are from the top-left, y down.
- `CloseRequested` never closes the window by itself.
- `ScaleFactorChanged` comes before the `Resized` it causes.
- `logicalKey` comes from the layout, named keys through `logicalKeyOf`; `text` is what the key types, never
  a control character.
- Scroll: `LineDelta` for a notched wheel (one notch is 1.0), `PixelDelta` for a touchpad. The delta is the way the content
  moves, so a scroll to the right has a negative x.
- A feature the platform does not have returns false, `None` or an error made with `unsupported`. It never panics and never
  claims to have worked.
