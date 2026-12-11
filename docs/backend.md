# Backend contract

This document is for people who write or change a backend. Application code uses only the
public API in src/index.xl.

## Layout

- src/platform/index.xl picks one backend with `#if os == ...`.
- src/platform/macos, src/platform/windows, src/platform/linux hold one backend each. Each
  has an index.xl that exports the functions below, and nothing else that the core uses.
- src/platform/keymap holds the pure key tables (native key code to `KeyCode`). They have
  no OS calls, so they compile on every target and the unit tests check all of them on any
  host.

## What the core gives a backend (src/core.xl)

- `coreWindowEvent(id: u64, ev: *WindowEvent)`: deliver a window event. Safe to call from a
  native callback at any time; when the handler is already running the event is queued and
  delivered after it returns.
- `coreDeviceEvent(device: u64, ev: *DeviceEvent)`: the same for device events.
- `coreIntern(p: *u8, n: usize) -> str` and `coreInternStr(s: str) -> str`: copy event text
  (key text, IME text, file paths) into storage that lives until the end of the loop
  iteration. Every `str` in an event MUST come from here or be a literal.
- `coreRequestRedraw(id)`: the platform asked for a repaint (expose, WM_PAINT). The core
  sends one `RedrawRequested` before `aboutToWait`.
- `coreRedrawNow(id, force) -> bool`: send `RedrawRequested` at once (for platforms that run
  a nested loop during a live resize).
- `coreWindowClosed(id)`: the native window is gone without `Window.close` (for example the
  OS destroyed it). Sends `Destroyed`.
- `coreSetError(code, message)`: the reason a `pwCreate` returned nil.
- `coreExitRequested() -> bool`, `coreWindowAlive(id) -> bool`.

## What a backend gives the core

Process level:

- `platformInit() -> bool`: connect to the display server, register classes. False when
  there is no display.
- `platformNowNanos() -> i64`: a monotonic clock.
- `platformPump(timeoutNanos: i64)`: wait for the first event at most `timeoutNanos` (-1:
  forever, 0: do not wait), then handle every event that is ready and return. Native events
  are translated and delivered through the core functions above.
- `platformWakeUp()`: make a waiting `platformPump` return. MUST be safe from any thread.
- `platformShutdown()`: release what `platformInit` took.
- `platformMonitors(out: *Vec<MonitorInfo>)`, `platformPrimaryMonitor() -> Option<MonitorInfo>`,
  `platformSystemTheme() -> Option<Theme>`, `platformRawDisplayHandle() -> RawDisplayHandle`.

One window, `w` being what `pwCreate` returned:

- `pwCreate(attrs: *WindowAttributes, id: u64) -> *void`: create the window and keep `id`
  for the events. Nil on failure, after `coreSetError`.
- `pwDestroy(w)`: destroy the native window and free `w`. The core sends `Destroyed`.
- `pwTitle(w) -> str`, `pwSetTitle(w, str)`.
- `pwInnerSize(w)`, `pwOuterSize(w)` -> `PhysicalSize`; `pwInnerPosition(w)`,
  `pwOuterPosition(w)` -> `PhysicalPosition`; `pwSetOuterPosition(w, Position)`.
- `pwRequestInnerSize(w, Size) -> bool`, `pwSetMinInnerSize(w, Option<Size>)`,
  `pwSetMaxInnerSize(w, Option<Size>)`.
- `pwScaleFactor(w) -> f64`.
- `pwSetVisible`, `pwIsVisible`, `pwSetResizable`, `pwIsResizable`, `pwSetMinimized`,
  `pwIsMinimized`, `pwSetMaximized`, `pwIsMaximized`, `pwSetDecorations`, `pwIsDecorated`,
  `pwSetTransparent`.
- `pwSetFullscreen(w, Fullscreen)`, `pwFullscreen(w) -> Fullscreen`,
  `pwSetWindowLevel(w, WindowLevel)`.
- `pwFocus(w)`, `pwHasFocus(w) -> bool`,
  `pwRequestUserAttention(w, Option<UserAttentionType>)`.
- `pwSetTheme(w, Option<Theme>)`, `pwTheme(w) -> Theme`.
- `pwSetCursorIcon(w, CursorIcon)`, `pwSetCursorVisible(w, bool)`,
  `pwSetCursorPosition(w, Position) -> bool`, `pwSetCursorGrab(w, CursorGrabMode) -> bool`,
  `pwDragWindow(w) -> bool`, `pwSetImeAllowed(w, bool)`,
  `pwSetImeCursorArea(w, Position, Size)`.
- `pwCurrentMonitor(w) -> Option<MonitorInfo>`, `pwRawWindowHandle(w) -> RawWindowHandle`.
- `pwRequestRedraw(w)`: a hint; the core already keeps the request. MAY do nothing.

## Rules for the events

- Sizes and positions are physical pixels. Positions are from the top-left, y down.
- After creation a backend MUST NOT send `Resized` for the initial size; the application
  reads `Window.innerSize`.
- `CloseRequested` never closes the window by itself.
- Keyboard: send `ModifiersChanged` before the `KeyboardInput` of a modifier key; fill
  `physicalKey` from the keymap table, `logicalKey` from the layout (named keys through
  `namedKeyOf`), `text` with what the key types ("" for none), `location` with
  `keyLocationOf`.
- Scroll: `LineDelta` for a notched wheel (one notch is 1.0), `PixelDelta` for a touchpad.
  Positive y means the content moves down (the wheel turned away from the user).
