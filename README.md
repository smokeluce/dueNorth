![dueNorth](Assets/icon.png)

# dueNorth

![Platform](https://img.shields.io/badge/platform-macOS%2010.13%2B-lightgrey)
![Swift](https://img.shields.io/badge/Swift-4.2-orange)
![Xcode](https://img.shields.io/badge/Xcode-10.1-blue)
![UI](https://img.shields.io/badge/UI-AppKit-informational)
![Core tests](https://img.shields.io/badge/core%20tests-13%20passing-brightgreen)
![Library system](https://img.shields.io/badge/library-BiblioCommons-red)
![Status](https://img.shields.io/badge/status-early%20development-yellow)

A native macOS widget for your library account. It shows what you have checked
out, what is due when, and what you have on hold, in a translucent, draggable
window that can float on top or sit on the desktop.

Built for macOS High Sierra (10.13) with AppKit, and designed so the logic can
move to other platforms later.

Made in Eau Claire, for MORE libraries across western Wisconsin — and
likely any BiblioCommons system with a different subdomain.

<!-- Add a screenshot at docs/images/widget.png and uncomment the next line.
     Tip: use MockData for the screenshot so it does not show what you borrow.
![dueNorth widget](docs/images/widget.png)
-->

> **Unofficial.** dueNorth is not affiliated with BiblioCommons or any library.
> It talks to the same web endpoints the library website uses, which are not a
> documented public API and can change without notice. It is meant for use with
> your own account.

## Features

Working now:

- Sign in through a built-in web view (no password handled by the app)
- Live loans and holds, sorted by due date, with color-coded urgency dots
- Widget sizes itself to its content
- Menu bar item with a due-soon count; right-click for Refresh, Sign in/out,
  Preferences, Quit
- Automatic refresh every 30 minutes
- Preferences: five themes, rounded or square corners, window mode (always on
  top, desktop widget, or normal window)
- Pin button on the widget to switch between on top and on the desktop

Planned (see [TODO.md](TODO.md)):

- Renew buttons on loans and Cancel buttons on holds
- A "Stay signed in" option (on by default, can be turned off) with session
  keep-alive, and Keychain-backed autofill so you do not sign in every launch
- Due-date reminders and notifications
- Catalog search, format filters, and placing holds

## Requirements

- macOS 10.13 or later
- Xcode 10.1 (Swift 4.2). Newer Xcode versions do not run on High Sierra.

## Build and run

1. Open the workspace, not an individual project:

   ```
   open dueNorth.xcworkspace
   ```

   The sidebar should list two projects: `dueNorthCore` and `dueNorth`.

2. Choose the **dueNorth** scheme with the **My Mac** destination.
3. If App Sandbox is enabled for the app target (Capabilities), tick
   **Outgoing Connections (Client)**. Without it the sign-in window cannot load.
4. Build and run (Cmd-R).

On first launch there is no saved sign-in, so the sign-in window opens on the
library login page. Sign in as you normally would. When you reach your holds
page the window closes and the widget fills in.

## Run the tests

The Core package has its own tests and does not need Xcode:

```
cd Core
swift test
```

Expect 13 tests, 0 failures.

## Project layout

```
Core/                 Swift package, no UI. Portable logic and tests.
  Sources/dueNorthCore/
    Models.swift          Loan, Hold, CatalogItem, Credentials, Result
    DueDates.swift        Due-date urgency (overdue, today, soon, fine)
    Parsing.swift         JSON -> models; renew/cancel/hold outcomes
    Client.swift          Session, page-state parser, HTTP transport, client
    Protocols.swift       LibraryClient, CredentialStore, Notifier
    FriendlyMessages.swift  Readable wording for library error messages
  Tests/dueNorthCoreTests/
App/dueNorth/         The macOS app (AppKit)
  dueNorth/
    AppDelegate.swift     Window, status item, menu, refresh timer
    WidgetView.swift      The vibrancy widget
    Preferences.swift     Themes, window modes, saved settings
    PreferencesWindowController.swift
    LiveData.swift        Session grab from the web view; loans/holds state
    SignInWindowController.swift  Web view on the library login page
    MockData.swift        Fake data for design work
docs/                 Architecture and API notes
tools/redact_har.py   Scrubs secrets from browser captures
```

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how the pieces fit
together and [docs/API-NOTES.md](docs/API-NOTES.md) for what is known about the
library's web endpoints.

## Privacy and security

- dueNorth does not ask for or store your card number or PIN yet. Sign-in
  happens inside a web view, and macOS keeps that web view's cookies.
- The session token lives in memory only. Choosing **Sign out** clears the
  library's saved web data.
- Nothing is sent anywhere except the library's own servers.
- Keep raw browser captures (HAR files) and copied responses private. They
  contain live session tokens and a list of what you borrow. Use
  `tools/redact_har.py` before sharing anything, and check the output yourself.

## Development notes

- Target is Swift 4.2: no implicit returns from single-expression functions, no
  standard-library `Result` (Core defines its own), no SwiftUI.
- The official capitalization is `dueNorth`.
- The library site is reached through one protocol, `LibraryClient`. If the site
  changes, `Client.swift` and `Parsing.swift` are the only files that should
  need fixing.
- If you regenerate the Core Xcode project with `swift package
  generate-xcodeproj`, quit Xcode first and check afterwards that the workspace
  still lists both projects.

## Disclaimer

dueNorth is an unofficial personal project, provided as is and without warranty
of any kind. You use it at your own risk. The author is not responsible for any
issue with your library account that results from using this app, including (but
not limited to) problems with holds, renewals, fines or lockouts, or a decision
by your library or BiblioCommons to restrict your account.

The app signs in as you and sends requests to the library's website the way a
browser would. Automated access like this may be restricted by the library's or
BiblioCommons' terms of use, so check them before you rely on the app. Please
keep refresh intervals reasonable.

## License

None yet. All rights reserved by the author.
