# dueNorth TODO

## Done

- [x] Core package: models, due-date urgency, parsers, client, 13 tests
- [x] Mac app shell: vibrancy widget, draggable, remembers its position
- [x] Preferences: five themes, rounded corners, window mode
- [x] Pin button, kept in sync with Preferences
- [x] Sign-in through a web view; session read from the saved cookies
- [x] Live loans and holds in the widget, auto-sized to fit
- [x] Menu bar count, right-click menu, refresh every 30 minutes
- [x] Docs: README (with disclaimer), architecture, API notes

## Sessions and staying signed in

The library's session probably expires after about 10 to 15 minutes of
inactivity. The app refreshes every 30 minutes, so the session can expire
between refreshes and the sign-in window reappears.

- [ ] Time the real session lifetime (sign in, then check after 5, 10, 15, 20
      minutes whether the website still works) and record it in docs/API-NOTES.md
- [ ] "Stay signed in" preference: on by default, can be turned off
- [ ] Keep-alive: while "Stay signed in" is on, refresh more often than the
      session timeout (for example every 5 to 8 minutes) so the session never
      goes idle. When it is off, keep the relaxed 30-minute refresh and let the
      session expire normally
- [ ] Back off politely: slow down or stop polling after errors, and pause while
      the Mac is asleep
- [ ] Silent re-login from the Keychain when a session does expire (needs the
      login form field names: look for the `dueNorth login form:` line in the
      Xcode console)
- [ ] Persist the sign-in across app launches (the login cookies are session
      cookies, so today you sign in once per launch)

## Next

- [ ] Renew buttons on loans, Cancel buttons on holds
      (decide: show on hover, or always)
- [ ] After a successful renew, update the row from the response (it contains
      the updated checkout with the new due date), no full refresh needed
- [ ] Show the library's own message when a renew or cancel is refused
- [ ] Suspend and reactivate buttons for holds
- [ ] Status line in the widget when signed out or when a refresh fails
- [ ] Refresh when the widget is shown, not only on the timer
- [ ] Widget position persistence (verify setFrameAutosaveName actually restores; reported 2026-12-23)
- [ ] Due-date reminders (NSUserNotification on 10.13)

## Known issues

- [ ] A suspended hold is shown as "#N in line" instead of "Suspended"
      (the library reports a position and status SUSPENDED together; the
      parser checks the position first)
- [ ] Core's `ActionOutcome.successCount` is 0 for renew and cancel successes,
      because those responses have no `successCount` field

## Ideas from the captures

- [ ] Header line from `borrowing/summaries`: next due date, how many are
      coming due, fines
- [ ] Show copies waiting per loan from the bib `availability` fields
      (`heldCopies`, `availableCopies`, `totalCopies`). This may also help
      explain why some renews are refused with "ON HOLD"
- [ ] Show queue positions for digital holds (they are real numbers; physical
      holds have shown -1 so far)
- [ ] Show the average rating when the library has one

## Catalog browser

- [x] Catalog search window: cards, thumbs/placeholders, Hold right-aligned, click-for-detail card (summary/edition/publisher/copies/branches), resize reflow (2026-12-23)
- [ ] Search typeahead suggestions (the suggest endpoint needed no
      auth headers in the capture)
- [ ] Search type picker: keyword, title, author, series, subject, tag
- [ ] Results with format, availability and hold counts
- [ ] Format filters, with a preference for which formats to show (Books, Video
      Games, ...) plus an "everything else" toggle
- [ ] Sort options (relevance, newly acquired, title, author, published date,
      rating) and paging (20 per page)
- [ ] Place a physical hold, and a digital hold (needs the account's
      notification email), and show the library's response

## Needs a capture

- [ ] A full search results response (the redacted dumps cut bodies at 3000
      characters, so the result list itself has not been seen). Copy the
      response from DevTools to a file instead
- [ ] Another refused renew with the item's availability numbers alongside it,
      to learn what "ON HOLD" means
- [ ] A physical hold that has a real queue position
- [ ] What happens when the session expires mid-use (which status code, which
      body)

## Housekeeping

- [ ] Add a screenshot to `docs/images/widget.png` (use MockData so it does not
      show what you borrow) and enable it in the README
- [x] App icon assets (compass over book, 2026-12-23)
- [x] AppIcon in Dock (⇧⌘K clean), template StatusIcon menu bar, Dock toggle in right-click menu (2026-12-23)
- [ ] Decide whether to track the generated Core Xcode project
- [ ] Pick a license

## Later

- [ ] Revisit theme palettes
- [ ] Other platforms: Core has no UI code, so the models, parsers and client
      can be reused
- [ ] Dark theme (last)
