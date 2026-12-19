# API notes

What is known about the BiblioCommons web endpoints dueNorth uses. These are
the same endpoints the library website calls in the browser. They are **not a
documented public API**, were worked out by watching the site's own traffic, and
can change at any time. Use them at your own risk (see the disclaimer in the
README).

Placeholders are used below: `<library>` is the library's slug (for MORE it is
`more`), and `<accountId>`, `<token>` and `<sessionId>` come from a signed-in
session. Never commit real values.

## Base URL

```
https://gateway.bibliocommons.com/v2/libraries/<library>/
```

Every request also carries `locale=en-US` as a query parameter.

## Authentication

Requests to the gateway need two headers:

| Header | Value |
| --- | --- |
| `x-access-token` | `<token>`: the `bc_access_token` cookie, also `auth.authToken` in the page JSON |
| `x-session-id` | `<sessionId>`: the `session_id` cookie, also `auth.sessionId` in the page JSON |

The browser also sends cookies to the gateway. dueNorth passes them along as an
optional fallback. The newest captures contain no cookie header at all (probably
because the browser's export strips it), so they do not show whether the two
headers alone are enough.

The typeahead endpoint (`bibs/search/suggest`) was called without either header
in the capture.

### Where the session comes from

Request the holds page with the signed-in cookies:

```
GET https://more.bibliocommons.com/v2/holds
```

The HTML contains one script tag:

```html
<script type="application/json" data-iso-key="_0"> { ... } </script>
```

Useful paths inside that JSON:

- `auth.authToken` and `auth.sessionId`
- `entities.accounts` (the account id is the `id` of the entry; the entry also
  holds the account's notification email, which digital holds need)
- `entities.holds` (the same hold data the gateway returns)

### Session lifetime

The login cookies are session cookies, so a signed-in web view is expected to
lose them when the app quits. The `remember_me` cookie only remembers the
username for the login form.

The server-side session is believed to expire after roughly 10 to 15 minutes of
inactivity. This has not been timed yet (see TODO.md).

## Endpoints

| Purpose | Request |
| --- | --- |
| Checkouts | `GET checkouts?accountId=<accountId>&size=25&status=OUT&page=1&sort=status&materialType=` |
| Holds | `GET holds?accountId=<accountId>&size=25&status=&page=1&sort=&materialType=` |
| Counts and totals | `GET borrowing/summaries?accountId=<accountId>` |
| Renew | `PATCH checkouts` |
| Cancel hold | `DELETE holds` |
| Place hold | `POST holds` |
| Suspend or reactivate a hold | `PATCH holds` |
| Formats for a digital item | `GET bibs/digital_formats/<libraryId>/<metadataId>` |
| Search | `POST bibs/search` |
| Typeahead | `GET bibs/search/suggest?query=<text>&searchType=KEYWORD` |
| Related searches | `GET bibs/search/probes?query=<text>&searchType=<type>` |
| Ratings | `GET ugc/ratings?metadataIds=<id>` |

### Request bodies

Renew (`PATCH checkouts`):

```json
{ "accountId": 0, "checkoutIds": ["<checkoutId>"], "renew": true }
```

Cancel (`DELETE holds`):

```json
{ "accountId": 0, "holdIds": ["<holdId>"], "metadataIds": ["<metadataId>"] }
```

Place a physical hold (`POST holds`):

```json
{
  "metadataId": "<metadataId>",
  "materialType": "PHYSICAL",
  "accountId": 0,
  "enableSingleClickHolds": false,
  "materialParams": { "branchId": "<branch>", "expiryDate": null, "errorMessageLocale": "en-US" }
}
```

Place a digital hold (`POST holds`): the same shape with `"materialType":
"DIGITAL"` and different `materialParams`:

```json
{ "email": "<notification email>", "format": null, "errorMessageLocale": "en-US" }
```

Suspend a hold (`PATCH holds`):

```json
{
  "holdIds": ["<holdId>"],
  "accountId": 0,
  "suspended": { "startDate": null, "endDate": "<ISO 8601 date-time with offset>", "status": true }
}
```

Reactivate a hold: the same body with `"suspended": { "status": false }`.

### Search

```json
{ "query": "text", "searchType": "keyword", "view": "grouped" }
```

- `searchType` values seen: `keyword`, `title`, `author`, `series`, `subject`,
  `tag`.
- `f_FORMAT` (for example `"VIDEO_GAME"`) filters by format.
- Results come 20 per page. `catalogSearch.pagination` has `count`, `limit`,
  `page` and `pages`.
- `catalogSearch.sortBys` lists `relevancy`, `newly_acquired`, `title`, `author`,
  `published_date` and `ugc_rating`, with an `applied` flag on each.
- `catalogSearch.fields` holds the facets. The `FORMAT` facet lists each format
  with a count and a `groupIds` tag.

Format values and groups seen:

| Format | Group |
| --- | --- |
| `BK`, `GRAPHIC_NOVEL`, `EBOOK` | `BOOKS` |
| `LPRINT` | `BOOKS` and `ACCESSIBLE_FORMATS` |
| `VIDEO_GAME` | `GAMES_INTERACTIVE_MEDIA` |
| `DVD`, `BLURAY` | `MOVIES_TV_VIDEO` |
| `EAUDIOBOOK`, `BOOK_CD` | `AUDIOBOOKS_SPOKEN_WORD` |
| `MUSIC_CD` | `MUSIC_SOUND` |
| `MAG_ONLINE` | `JOURNALS_MAGAZINES` |
| `KIT` | `OTHER` |

The group names match the sidebar on the library site.

Typeahead returns up to five suggestions:

```json
{ "suggestions": [ { "text": "...", "overlapStart": 0, "overlapEnd": 1 } ] }
```

The part of the search response that lists the result items has not been seen
yet, because the captures cut response bodies at 3000 characters.

## Response shapes

### Checkouts

- `entities.checkouts`, keyed by checkout id. Fields seen: `checkoutId`,
  `metadataId`, `bibTitle`, `dueDate` (`YYYY-MM-DD`), `status` (`OUT`),
  `timesRenewed`, `actions`, `materialType`, `barcode`, `branch`, `callNumber`,
  `fines`, `format`, `copy`, `volume`, `checkInEnabled`, `downloadable`.
- `entities.bibs`, keyed by metadata id, with:
  - `briefInfo`: title, subtitle, authors, series, format, description,
    `rating` (`averageRating` out of 100, `totalCount`) and more
  - `availability`: `status`, `statusType`, `circulationType`, `heldCopies`,
    `availableCopies`, `totalCopies`, `onOrderCopies`, `libraryUseOnly`,
    `singleBranch`
  - `policy`: `holdable`, `materialType`, `provider` and a `materialPolicy`
    block of feature flags such as `supportsSuspendHold`
- `borrowing.checkouts.items` and `borrowing.checkouts.pagination` for paging.
- `actions` has included `renew` and `updateFormat`. The site lists `renew`
  even for items that were already renewed or that the library refuses to
  renew, so the list alone does not mean a renew will succeed.

### Holds

- `entities.holds`, keyed by hold id. Fields seen: `holdsId`, `metadataId`,
  `bibTitle`, `status`, `holdsPosition`, `holdText`, `actions`, `pickupLocation`,
  `pickupByDate`, `expiryDate`, `holdPlacedDate`, `materialType`.
- Statuses seen: `READY_FOR_PICKUP`, `NOT_YET_AVAILABLE`, `IN_TRANSIT`,
  `SUSPENDED`.
- `holdsPosition` is `-1` for every physical hold seen so far. Digital holds
  report real queue positions (a number above zero). A suspended hold still
  reports a position together with status `SUSPENDED`.
- `actions` has included `cancel`, `suspend`, `updateLocation` and, for a
  suspended hold, `activate`.
- `borrowing.holds` has `items`, `pagination` and `sortOptions`.

### Summaries

`borrowing.summaries` has:

- `checkedout`: `nextDue` (`date` and `status`, for example `COMING_DUE`),
  `total`, `status` (counts per status such as `COMING_DUE` and `OUT`, split by
  `PHYSICAL`) and `quotas`
- `holds`: `totalOperative`, `status` (counts per hold status) and `quotas`
- `fines`: `totalAccrued`, `totalFines`, `totalCredits`
- `interlibraryLoans`

`quotas` entries have `type`, `remaining` and `total`. The meaning of a quota
with `remaining` and `total` both 0 has not been worked out.

### Action results (renew, cancel, place, suspend)

A request can come back with HTTP 200 and still have failed. Check `failures`.
An empty list means it worked.

Failure:

```json
{
  "failures": [
    { "id": "<id>", "errorResponseDTO": { "message": "ON HOLD", "classification": "RenewFailed" } }
  ]
}
```

Successful renew: the response carries the updated checkout, so the new due
date is available without another request:

```json
{
  "borrowing": { "checkouts": { "items": ["<checkoutId>"] } },
  "entities": { "checkouts": { "<checkoutId>": { "dueDate": "YYYY-MM-DD", "timesRenewed": 1 } } },
  "failures": []
}
```

(Only the interesting fields are shown. The real entry has the full checkout.)

Successful cancel: `{ "failures": [] }`.

Successful place hold: `successCount` and the new hold in `entities.holds`.

Successful suspend or reactivate: the updated hold in `entities.holds` and
`"failures": []`.

Refusals seen so far:

- Renew, message `ON HOLD`, classification `RenewFailed`. The same checkout was
  refused on two different days, while a different item renewed successfully in
  between. The cause is not confirmed. It may mean other people are waiting for
  the item, but that has not been proven.
- Cancel of a physical hold that was not yet available: `Unable to modify hold,
  it is not yet available.` even though the hold listed `cancel` in its
  `actions`. Cancelling a digital hold worked.

## Not known yet

- What "ON HOLD" really means on a refused renew.
- The part of a search response that lists the result items.
- Whether a physical hold ever reports a real queue position.
- The login form's field names (the app logs them to the Xcode console when the
  login page loads, so they can be used for autofill).
- How long a session lasts before the gateway answers 401 or 403, and exactly
  what the failure looks like.
- Whether the gateway accepts the two headers without cookies.
- What the zero-valued hold quota means.

## Handling captures safely

Browser captures and copied responses contain live tokens and a list of what
you borrow.

- Never commit them or paste them where others can see them.
- `tools/redact_har.py` removes cookies, tokens and values you pass it, but
  always read the output yourself.
- The script cuts response bodies at 3000 characters. For a full response, copy
  it from DevTools (Copy response) into a file on your own machine.
- Log out of the library site after sharing anything that might have included a
  session, which ends that session on the server.
