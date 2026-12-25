# xl-window

Windows, input and desktop integration for xlang on macOS, Windows and Linux. The window and event types follow Rust's
winit 0.30. The library opens windows and delivers their events; it does not draw. A renderer (Metal, Vulkan, OpenGL, a
software blitter) attaches to the native handle the library gives.

| Platform | Backend | How it is tested |
| --- | --- | --- |
| macOS, arm64 and x86_64 | AppKit | unit tests, examples and an end-to-end test with real AppKit events, on arm64 |
| Windows 10 1607 or newer, x86_64 | Win32 | the same under Wine |
| Linux, x86_64 and aarch64 | X11 (Xlib) | the same on a virtual X server, with and without a window manager, on aarch64 |

There is no Wayland backend. On a Wayland desktop the X11 backend needs XWayland, which is not tested.

## Example

```
from "std" import Option, Result, String
from "github.com/hasirciogluhq/xl-window" import EventLoop, ActiveEventLoop, ApplicationHandler,
    Window, WindowId, WindowEvent, windowAttributes, logical

class App : ApplicationHandler {
    window: *Window

    override fn resumed(self, el: *ActiveEventLoop) {
        local attrs = windowAttributes()
        attrs.title = String("hello")
        attrs.innerSize = Option.Some(logical(800.0, 600.0))
        switch el.createWindow(&attrs) {
            case Result.Ok(w) { self.window = w }
            case Result.Err(e) { el.exit() }
        }
    }

    override fn windowEvent(self, el: *ActiveEventLoop, id: WindowId, ev: *WindowEvent) {
        switch *ev {
            case WindowEvent.CloseRequested { el.exit() }
            case WindowEvent.RedrawRequested {
                // Draw a frame here.
            }
            default { }
        }
    }

    override fn exiting(self, el: *ActiveEventLoop) {
        if self.window != nil { delete self.window }
        self.window = nil
    }
}

@entry fn main() -> i32 {
    local el = EventLoop()
    local app = new App()
    defer delete app
    return el.runApp(app as *ApplicationHandler)
}
```

A program with a loop of its own, such as a game, takes the events itself instead of calling `runApp`:

```
fn run(el: *EventLoop) {
    while true {
        while true {
            switch el.pollEvent() {
                case Option.Some(ev) {
                    switch ev {
                        case Event.Window(id, windowEvent) { handle(id, &windowEvent) }
                        case Event.ExitRequested { return }
                        default { }
                    }
                }
                case Option.None { break }
            }
        }
        step()
    }
}
```

`pollEvent` never waits. `waitEvent(timeoutNanos)` waits for an event that long, with -1 without a limit. Both give a window
that asked for a redraw one `RedrawRequested` before the `None`. A window is made with `createWindow(&attrs)`.

More in `examples/`: `window.xl` (one window), `multi_window.xl`, `input_logger.xl` (prints every event) and `desktop.xl`
(menu bar, context menu, tray icon, Dock, clipboard, global shortcut).

## API

Everything is exported from `src/index.xl`; the `index.xl` of each folder documents its functions.

| Module | What it has |
| --- | --- |
| `loop` | `EventLoop` with `runApp`, or `pollEvent` and `waitEvent` that return an `Event`; `ActiveEventLoop`, `ApplicationHandler`, `ControlFlow`, `EventLoopProxy` |
| `window` | `Window`, `WindowAttributes`: size, position, state, title bar, icon, theme, transparency, material, level, parent |
| `event` | `WindowEvent`, `DeviceEvent`, `GamepadEvent`, `AppEvent` |
| `input` | `KeyCode`, `NamedKey`, `Key`, `Modifiers`, and `Accelerator` with `parseAccelerator(&String("CmdOrCtrl+Shift+K"))` |
| `cursor` | `CursorIcon`, `CursorGrabMode`; the window has the functions, also for a cursor image |
| `gamepad` | `rumbleGamepad`; the events come to `ApplicationHandler.gamepadEvent` or as `Event.Gamepad` |
| `monitor`, `theme` | `availableMonitors`, `primaryMonitor`, `videoModes`, `systemTheme` |
| `menu` | `Menu`, `StandardAction`, `setAppMenu`, `setWindowMenu`, `showContextMenu`, `setMenuItem*` |
| `tray` | `createTrayIcon`, `TrayIcon`: the menu bar on macOS, the notification area on Windows |
| `dock` | `setDockIcon`, `setDockBadge`, `setDockProgress`, `setDockMenu`, `setDockVisible`, `setTaskbarOverlay` |
| `dialog` | `showMessage`, `openFile`, `openFiles`, `openFolder`, `saveFile` |
| `clipboard` | text, images and copied files |
| `shortcut` | `registerShortcut`: global keyboard shortcuts |
| `notification` | `showNotification`, `removeNotification` |
| `system` | `openUrl`, `openPath`, `revealPath`, `beep`, `accentColor`, `preferredLanguage`, `idleNanos`, `keepAwake`, `activateApp`, `hideApp` |
| `dpi`, `image`, `handle`, `error` | sizes and positions, `Image`, native handles for a renderer, `OsError` |

Rules that hold on every platform:

- One loop iteration is `newEvents`, the events, one `RedrawRequested` for each window that asked, then `aboutToWait`.
- An event that comes while a window or device event is handled is delivered after that callback, not inside it.
- Events use physical pixels, from the top-left, y down.
- Text is a `String` everywhere. A `*String` parameter is only read; a `String` parameter, field or result has a new owner.
- `switch *ev` lends what is in the event: `case WindowEvent.DroppedFile(path) { open(&path) }`. Text that is kept is a
  `path.clone()`.
- A window may be closed in any callback, also in one of its own events.
- What a platform does not have returns `false`, `None` or an error for which `isUnsupported()` is true.

## Platform support

| Feature | macOS | Windows | Linux (X11) |
| --- | --- | --- | --- |
| Menus | app menu, context menu | window menu, context menu | no |
| Tray icon | yes, also with a text | yes | no |
| Dock or task bar | icon, badge, progress, menu, hide | progress, overlay icon | no |
| Dialogs | yes | yes | no |
| Notifications | yes, from an app bundle | as balloons of the tray | no |
| Clipboard | text, images, files | text, images, files | text, files (read) |
| Global shortcuts | yes | yes | yes |
| Title bar style `Hidden` | yes | yes | yes, without a frame |
| Title bar style `Overlay` | yes | no | no |
| Background material | yes | Windows 11 22H2 | no |
| `CursorGrabMode.Confined` | no | yes | yes |
| Files dragged onto a window | yes | yes | yes |
| Pen: pressure, tilt, eraser | no | yes | no |
| Gamepads | no | XInput, up to four, with rumble | no |
| A `DeviceId` for each mouse | no | yes, in `DeviceEvent` | no |
| Exclusive fullscreen (`setExclusiveFullscreen`) | no | yes | no |
| `SystemSuspended`, `SystemResumed` | no | yes | no |

macOS:

- Desktop and Notification Center widgets (WidgetKit) need an app extension in Swift, so a library cannot provide them.
- Notifications need a bundle identifier. The first one may be lost while the user is asked for permission.
- `Window.setIcon` returns false: a window has no icon there. The buttons of dialogs are in English.

Windows:

- While the user moves or resizes a window or has a menu open, Windows runs its own loop. Events and redraws go on;
  `aboutToWait`, `proxyWakeUp`, `WaitUntil` and the gamepads wait until it ends.
- A pen sends `WindowEvent.Pen` and also moves the cursor and clicks, so a program that ignores the event can be used with
  one.
- Exclusive fullscreen takes one of the `videoModes` of a monitor. The user's mode comes back, and the window is minimized,
  while another program is in front.
- `WaitUntil` is exact to about half a millisecond from Windows 10 1803 on, and up to 16 ms late before it.
- A window with a parent is minimized and destroyed with it. A key pressed with Alt has no text.

Linux:

- Optional libraries, loaded when present: libXrandr (monitors), libXcursor (cursor images), libXi (`MouseMotion`, locked
  cursor), libXext (`setCursorHitTest`), libXss (`idleNanos`, `keepAwake`). `xdg-open` opens URLs and paths.
- Copied text is gone when the program ends, unless a clipboard manager runs. Reading waits for the program that owns the
  clipboard, about a second for one that does not answer.
- The scale factor (`Xft.dpi`) and the theme (`GTK_THEME`) are read, but their changes are not reported.
- Transparency is chosen when the window is created.

Not on any platform: a choice of monitor for fullscreen. `suspended` and `memoryWarning` are never called.

## Building

```
xl pkg install
xl run examples/window.xl
xl build examples/window.xl --target x86_64-pc-windows-msvc -o window.exe
```

- Programs for macOS are built on a Mac, because they link AppKit.
- Programs for Linux are built on Linux and link libX11 (Debian and Ubuntu: `libx11-dev`):
  `xl build examples/window.xl --crt dynamic --link-arg -lX11 -o window`.

## Tests

```
test/run.sh                          # everything: unit tests, a type-check of every backend, examples, end-to-end test
xvfb-run -a test/run.sh              # Linux: on a virtual X server
xl test --test src/core/index.xl     # the unit tests of one file (Linux: add --crt dynamic --link-arg -lX11)
```

- A unit test is a `@test fn` at the end of the file it tests.
- On macOS nothing comes on the screen and no focus is taken: the script sets `XL_WINDOW_HEADLESS=1`, which works for any
  program of the library. `test/run.sh --gui` shows the windows.

`docs/architecture.md` describes the layout of the source and the contract of a backend.

## Releases

Releases are made by [release-please](https://github.com/googleapis/release-please) from
[Conventional Commits](https://www.conventionalcommits.org/) on `main` (`feat: ...`, `fix: ...`). It keeps a release pull
request open; merging it writes `CHANGELOG.md`, tags the merge commit and creates the GitHub release.

## Compiler issue

With xlc 1.0.0-rc.22 on arm64, a `@repr(c)` struct made of nested float structs is passed and returned wrongly in `declare`
calls: `struct R { o: P, s: S }` with `P` and `S` two `f64` pairs is not treated as a homogeneous float aggregate. The flat
form `{ x, y, w, h: f64 }` works, so the macOS backend declares NSRect flat.
