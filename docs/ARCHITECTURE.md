# Architecture

dueNorth is split into a portable core and a thin macOS app.

```
+-------------------------------+      +-----------------------------------+
| App (AppKit, macOS only)      |      | Core (Swift package, no UI)       |
|                               |      |                                   |
|  AppDelegate, WidgetView      | ---> |  Models, due-date logic           |
|  Preferences, themes          |      |  Parsers (JSON -> models)         |
|  LiveData, SessionGrabber     |      |  BiblioCommonsClient              |
|  SignInWindowController       |      |  Protocols the platform fills in  |
+-------------------------------+      +-----------------------------------+
        |                                          |
        v                                          v
   WKWebView, Keychain (planned),            URLSession (swappable through
   NSUserNotification (planned)              the HTTPTransport protocol)
```

The rule: anything that touches the screen, the Keychain, notifications or the
web view lives in the app. Everything about the library's data lives in Core, so
another front end (or another platform) can reuse it.

## Core

| File | Responsibility |
| --- | --- |
| `Models.swift` | `Loan`, `Hold`, `HoldStatus`, `CatalogItem`, `Credentials`, and a small `Result<T>` (Swift 4.2 has none) |
| `DueDates.swift` | `urgency(for:)` returns overdue, dueToday, soon (3 days or less) or fine |
| `Parsing.swift` | `BiblioCommonsParser.loans/holds/outcome`; cleans titles such as "Title / [developed by] Studio." |
| `Client.swift` | `Session`, `PageStateParser`, `HTTPTransport`, `URLSessionTransport`, `BiblioCommonsClient` |
| `Protocols.swift` | `LibraryClient`, `CredentialStore`, `Notifier` |
| `FriendlyMessages.swift` | Shows the library's own wording for failures without guessing a cause |

### Key ideas

- **HTTP 200 does not mean success.** Renew and cancel can return 200 with a
  `failures` list. `ActionOutcome.isSuccess` is true only when that list is
  empty, and the failure text is passed through to the person.
- **Injected transport.** `BiblioCommonsClient` takes an `HTTPTransport`, so
  tests use a fake and never touch the network.
- **Tolerant parsing.** Unknown hold statuses are shown as readable text
  instead of failing (for example `IN_TRANSIT` becomes "In transit").
- **One place for site knowledge.** If the library changes its endpoints, only
  `Client.swift` and `Parsing.swift` should need edits.

### Tests

13 tests run with `swift test` from `Core/`:

- `DueDatesTests` (1): urgency buckets
- `ParsingTests` (5): loans, holds, outcomes, bad input
- `ClientTests` (6): session from page, signed-out page, request shape,
  renew body, cancel failure, expired session
- `RenewTests` (1): renew refusal message

All fixtures are made up. No test contains account data.

## App

| File | Responsibility |
| --- | --- |
| `AppDelegate.swift` | Creates the widget window, status item and menu; starts `LiveData`; refreshes every 30 minutes; fits the window to its content |
| `WidgetView.swift` | The vibrancy view: title, loans, holds, pin button |
| `Preferences.swift` | `Theme`, `WindowMode`, saved settings, change notification |
| `PreferencesWindowController.swift` | Preferences window and the borderless `WidgetWindow` class |
| `LiveData.swift` | `SessionGrabber` (reads the saved sign-in) and `LiveData` (loans, holds, status text) |
| `SignInWindowController.swift` | Web view on the login page; hands back a session when signed in |
| `MockData.swift` | Fake loans and holds for design work |

## How a refresh works

1. **Launch.** `LiveData.start()` calls `SessionGrabber.grab`.
2. **Session grab.** The grabber reads the library cookies from the web view's
   data store, requests the holds page with them, and `PageStateParser` pulls
   the access token, session id and account id out of the JSON embedded in the
   page.
3. **No session?** `LiveData` calls `onNeedsSignIn`, and `AppDelegate` opens the
   sign-in window. When the web view lands on a page that is not the login page,
   the grabber runs again and the session is handed to `LiveData.adopt`.
4. **Fetch.** `BiblioCommonsClient` requests checkouts and holds with the two
   auth headers and the parsers turn the JSON into `[Loan]` and `[Hold]`.
5. **Update.** `LiveData` posts a notification. `AppDelegate` rebuilds the
   widget if the data changed and updates the menu bar count.
6. **Expiry.** If the library answers 401 or 403, `LiveData` tries to restore the
   session once, then asks for sign-in. If it fails again within 20 seconds of a
   fresh sign-in, it stops and shows a message instead of looping.

## Window behavior

- **Always on top:** floating window level.
- **Desktop widget:** just above the desktop icons, on every Space.
- **Normal:** a regular window.
- The pin button and the Preferences window stay in sync through a notification.
- Corners are rounded with a vibrancy mask image, which avoids the square halo
  you get from clipping the layer.

## Planned structure

- `CredentialStore` gets a Keychain implementation in the app, used to autofill
  the login form.
- `Notifier` gets an `NSUserNotification` implementation for due-date reminders.
- `LibraryClient` grows search and place-hold methods for the catalog browser.
- Renew and Cancel buttons call `renew(_:)` and `cancel(_:)`, which already exist.
