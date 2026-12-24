# xl-window

Cross-platform windows, events and input for xlang, modeled on Rust's winit 0.30. The library
opens windows and delivers their events; it does not draw. A renderer (Metal, Vulkan, OpenGL,
wgpu, a software blitter) attaches to the native handle the library gives.

| Backend | State |
| --- | --- |
| macOS (AppKit), arm64 and x86_64 | Complete. Tested: unit tests, examples and an end-to-end test that posts real AppKit events, natively on arm64 and under Rosetta on x86_64. |
| Windows (Win32), x86_64 | Written in full; compiles and links (`--target x86_64-pc-windows-msvc`). Not yet run. |
| Linux (X11 through Xlib), x86_64 and aarch64 | Written in full; compiles to objects. Not yet run. |
| Linux (Wayland) | Not started; see "Missing". |

## Example

```
from "std" import Option, Result
from "github.com/hasirciogluhq/xl-window" import EventLoop, ActiveEventLoop, ApplicationHandler,
    Window, WindowId, WindowEvent, windowAttributes, logical

class App : ApplicationHandler {
    window: *Window

    override fn resumed(self, el: *ActiveEventLoop) {
        local attrs = windowAttributes()
        attrs.title = "hello"
        attrs.innerSize = Option.Some(logical(800.0, 600.0))
        switch el.createWindow(&attrs) {
            case Result.Ok(w) { self.window = w }
            case Result.Err(e) { el.exit() }
        }
    }

    override fn windowEvent(self, el: *ActiveEventLoop, id: WindowId, ev: *WindowEvent) {
        switch *ev {
            case WindowEvent.CloseRequested { el.exit() }
            case WindowEvent.RedrawRequested { /* draw a frame */ }
            default { }
        }
    }
}

@entry fn main() -> i32 {
    local el = EventLoop()
    local app = new App()
    local rc = el.runApp(app as *ApplicationHandler)
    delete app
    return rc
}
```

## API

Everything is exported from src/index.xl.

Event loop (src/event_loop.xl):

- `EventLoop`: `EventLoop()`, `isAvailable()`, `setControlFlow`, `createProxy`, `runApp(app)`.
  `runApp` returns when the application calls `exit`.
- `ApplicationHandler`: a class to derive from; every callback has an empty default:
  `newEvents(cause)`, `resumed`, `windowEvent(id, ev)`, `deviceEvent(device, ev)`,
  `proxyWakeUp`, `aboutToWait`, `suspended`, `exiting`, `memoryWarning`.
- `ActiveEventLoop` (passed to every callback): `createWindow(&attrs) -> Result<*Window, OsError>`,
  `setControlFlow`, `controlFlow`, `exit`, `exiting`, `nowNanos`, `primaryMonitor`,
  `availableMonitors`, `systemTheme`, `rawDisplayHandle`, `createProxy`.
- `ControlFlow`: `Poll`, `Wait`, `WaitUntil(nanos)` (in `nowNanos` units).
- `EventLoopProxy.wakeUp()`: wakes the loop from any thread; the loop calls `proxyWakeUp`.

Order of one loop iteration: `newEvents`, then the window and device events, then one
`RedrawRequested` per window that asked for it, then `aboutToWait`. A callback never runs
inside another: an event the platform sends while a callback runs (for example a `Resized`
caused by `requestInnerSize`) is delivered right after that callback returns.

Windows (src/window.xl):

- `WindowAttributes` from `windowAttributes()`: `title`, `innerSize`, `minInnerSize`,
  `maxInnerSize`, `position`, `resizable`, `enabledButtons`, `maximized`, `visible`,
  `transparent`, `decorations`, `fullscreen`, `windowLevel`, `preferredTheme`, `active`,
  `cursor`.
- `Window`: `id`, `isOpen`, `close` (also run by `delete`), `requestRedraw`,
  `prePresentNotify`, `scaleFactor`, `title`/`setTitle`, `innerSize`, `outerSize`,
  `requestInnerSize`, `setMinInnerSize`, `setMaxInnerSize`, `innerPosition`, `outerPosition`,
  `setOuterPosition`, `setVisible`/`isVisible`, `setResizable`/`isResizable`,
  `setMinimized`/`isMinimized`/`minimize`, `setMaximized`/`isMaximized`,
  `setFullscreen`/`fullscreen`, `setDecorations`/`isDecorated`, `setWindowLevel`,
  `setTransparent`, `focus`/`hasFocus`, `requestUserAttention`, `setTheme`/`theme`,
  `setCursorIcon`, `setCursorVisible`, `setCursorPosition`, `setCursorGrab`, `dragWindow`,
  `setImeAllowed`, `setImeCursorArea`, `currentMonitor`, `rawWindowHandle`,
  `rawDisplayHandle`.
- `RawWindowHandle`: `AppKit(NSView*, NSWindow*)`, `Win32(HWND, HINSTANCE)`,
  `Xlib(window, visual id)`, `Wayland(wl_surface*)`. `RawDisplayHandle`: `AppKit`, `Windows`,
  `Xlib(Display*, screen)`, `Wayland(wl_display*)`.
- `Theme`, `CursorIcon` (the CSS cursor set), `Fullscreen` (`Windowed`, `Borderless`),
  `WindowLevel`, `CursorGrabMode` (`None`, `Confined`, `Locked`), `UserAttentionType`,
  `MonitorInfo`, `OsError`.

Events (src/event.xl):

- `WindowEvent`: `Resized`, `Moved`, `CloseRequested`, `Destroyed`, `DroppedFile`,
  `HoveredFile`, `HoveredFileCancelled`, `Focused`, `KeyboardInput`, `ModifiersChanged`,
  `Ime`, `CursorMoved`, `CursorEntered`, `CursorLeft`, `MouseWheel`, `MouseInput`,
  `PinchGesture`, `RotationGesture`, `Touch`, `ScaleFactorChanged`, `ThemeChanged`,
  `Occluded`, `RedrawRequested`.
- `DeviceEvent`: `Added`, `Removed`, `MouseMotion`, `MouseWheel`, `Motion`, `Button`, `Key`.
- `KeyEvent` (`physicalKey`, `logicalKey`, `text`, `location`, `state`, `repeat`),
  `ElementState`, `MouseButton`, `MouseScrollDelta` (`LineDelta`, `PixelDelta`), `TouchPhase`,
  `Touch`, `Ime` (`Enabled`, `Preedit`, `Commit`, `Disabled`), `StartCause`, `DeviceId`.
- A `str` in an event (key text, IME text, file paths) is valid during the callback only.

Keyboard (src/keyboard.xl): `KeyCode` (194 physical keys: the full US layout, the
international keys, navigation, numpad, media, F1-F35), `NamedKey`, `Key` (`Named`,
`Character`, `Dead`, `Unidentified`), `PhysicalKey`, `KeyLocation`, `ModifiersState`
(`shift`, `control`, `alt`, `superKey`), `Modifiers` (with left/right bits), and the helpers
`keyCodeName`, `namedKeyName`, `keyLocationOf`, `namedKeyOf`, `usLayoutText`.

Sizes (src/dpi.xl): `PhysicalSize`, `LogicalSize`, `PhysicalPosition`, `PhysicalPositionF64`,
`LogicalPosition`, `Size`, `Position`, with `toLogical`/`toPhysical` and `logical(w, h)`,
`physical(w, h)`. Events report physical pixels; positions are from the top-left, y down.

## Building

The package is a module root: a program imports `"github.com/hasirciogluhq/xl-window"` (with
`xl`) or the src directory by path. scripts/build.sh calls xlc with the stdlib of the package
cache:

```
XLC=/path/to/xlc scripts/build.sh examples/window.xl -o window
XLC=/path/to/xlc scripts/build.sh examples/window.xl --target x86_64-apple-darwin -o window-x64
XLC=/path/to/xlc scripts/build.sh examples/window.xl --target x86_64-pc-windows-msvc -o window.exe
XLC=/path/to/xlc scripts/build.sh examples/window.xl --target x86_64-unknown-linux-gnu --emit=obj -o window.o
```

- macOS needs an xlc that loads the `@library` libraries of every reached module (xlc main
  from commit e89c97e on; release v1.0.0-rc.16 and older do not load AppKit and the program
  fails at start).
- Linux: xlc links Linux programs statically and has no dynamic ELF linking yet, so an X11
  program is linked by the system C driver: on a Linux host,
  `scripts/build.sh examples/window.xl --crt --link-arg -lX11 -o window`.

Examples: examples/window.xl (one window, `--frames N`), examples/input_logger.xl (prints
every event, `--seconds N`, `--poll`), examples/multi_window.xl (several windows, `--auto`).

Tests:

```
scripts/build.sh test/dpi.test.xl -o /tmp/dpi && /tmp/dpi
scripts/build.sh test/keyboard.test.xl -o /tmp/kb && /tmp/kb
scripts/build.sh test/keymap_windows.test.xl -o /tmp/kw && /tmp/kw
scripts/build.sh test/keymap_linux.test.xl -o /tmp/kl && /tmp/kl
scripts/build.sh test/macos_events.xl -o /tmp/me && /tmp/me    # macOS, needs a GUI session
```

The key tables of every backend are pure functions (src/platform/keymap), so their tests run
on any host.

## Backends

docs/backend.md is the contract between the core (src/core.xl, src/event_loop.xl) and a
backend.

- macOS: AppKit through the Objective-C runtime. The NSWindow subclass, the NSView subclass
  (keyboard, mouse, scroll, gestures, drag and drop, cursor rects, NSTextInputClient for IME)
  and the window delegate are built at start-up with objc_allocateClassPair; their methods
  are xlang functions. The loop pumps NSApp's queue itself. Each objc_msgSend prototype has
  its own declaration (`@mangle("objc_msgSend")`), with objc_msgSend_stret for NSRect results
  on x86_64.
- Windows: Win32, per-monitor DPI awareness v2, a WndProc in xlang, raw input for mouse
  motion, WM_DPICHANGED, WM_DROPFILES, dark mode through DWM.
- Linux: Xlib with EWMH hints (fullscreen, maximize, above/below, attention, move), XIM for
  text, Xft.dpi for the scale factor, an eventfd to wake the loop.

## Missing

- Windows and X11 have not run yet: they are compiled and linked only (macOS is the only
  backend checked at run time).
- Wayland: no backend. It needs libwayland-client (wl_display, wl_registry, wl_compositor,
  xdg_wm_base and xdg_toplevel for windows, wl_seat with wl_pointer and wl_keyboard, xkbcommon
  for keymaps, fractional-scale and xdg-decoration protocols) and a dynamic ELF link.
- Exclusive fullscreen (video mode changes) and monitor selection for fullscreen.
- Window icons, resize increments, content protection, blur, window menus, custom cursor
  images, touch events (only gestures on macOS), tablet pressure.
- IME: macOS reports `Preedit` and `Commit` with the cursor at the end of the composed text;
  Windows and X11 report no `Ime` events (X11 delivers composed text as key text).
- Windows: transparent windows, `HoveredFile`, `CursorGrabMode.Locked`.
- X11: `DeviceEvent.MouseMotion` (needs XInput2), `CursorGrabMode.Locked`, drag and drop of
  files, the system theme (always Light), `ScaleFactorChanged` (Xft.dpi is read once),
  `setTransparent` after creation, `enabledButtons`, Xcursor themes, several monitors (needs
  XRandR).
- Windows: the close button cannot be disabled through `enabledButtons`; Windows 10 1607 or
  newer is required.
- macOS: `CursorGrabMode.Confined` (AppKit has no confinement).
- `suspended` and `memoryWarning` are never sent (desktop platforms).

## Releases

Releases are made by [release-please](https://github.com/googleapis/release-please) from [Conventional Commits](https://www.conventionalcommits.org/) on `main` (`feat: ...`, `fix: ...`). It keeps a release pull request open; merging it writes `CHANGELOG.md`, tags the merge commit and creates the GitHub release.

## Compiler issues

Found while writing this package, with xlc main at commit e89c97e:

- On arm64 (AAPCS64), a `@repr(c)` struct made of nested float structs is passed and returned
  wrongly in `declare` calls: `struct R { o: P, s: S }` with `P` and `S` two `f64` pairs is
  not treated as a homogeneous float aggregate. The flat form `{ x, y, w, h: f64 }` works, as
  does the nested form on x86_64. The macOS backend therefore declares NSRect flat.
  Reproduction (librt.dylib from `R echo_rect(R r) { return r; }` in C, with `R` the same
  nested struct): the program prints garbage on arm64 and `10 20 30 40` on x86_64.

  ```
  from "std" import println
  @repr(c) struct P { x: f64, y: f64 }
  @repr(c) struct S { w: f64, h: f64 }
  @repr(c) struct R { o: P, s: S }
  @library("rt") declare fn echo_rect(r: R) -> R
  @entry fn main() -> i32 {
      local e = echo_rect(R { o: P { x: 10.0, y: 20.0 }, s: S { w: 30.0, h: 40.0 } })
      println("{} {} {} {}", e.o.x, e.o.y, e.s.w, e.s.h)
      return 0
  }
  ```
- An `export(c)` function that takes or returns a struct by value cannot be a function value
  (E0778, documented). An Objective-C method that returns an NSRect or takes an NSRange needs
  one; the macOS backend reaches the symbol through a second `@mangle("name") declare fn`
  without parameters and takes its address.
