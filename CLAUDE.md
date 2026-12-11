# SuitFlow App: working rules

Flutter mobile app for SuitFlow, a multi-tenant app where suit businesses buy or
manufacture suits, keep them in a warehouse, issue stock to village
representatives, and settle accounts with them. The Laravel backend lives in the
`suitflow-api` repository, and the API is the source of truth for field names and
behaviour. Work only in the two SuitFlow repos.

Read `README.md` and the docs in `suitflow-api/docs` (requirements, architecture,
roadmap) before changing anything.

## Stack

- Flutter, Dart ^3.13, Material 3 (light and dark themes).
- Riverpod 3.x for state and dependency injection, go_router for navigation,
  Dio for HTTP, flutter_secure_storage for the API token.
- Drift for the offline database comes later (representatives work in villages
  with poor signal).

## Structure

- Feature-first: `lib/features/<feature>/{presentation,data,domain}`.
- `lib/app/` holds the app widget, router and theme.
- `lib/core/` holds config (`Env`), network (`api_client`, `ApiException`),
  storage (`token_storage`), and shared utils and widgets.
- Features do not import each other's internals.
- The API address comes from `--dart-define=API_BASE_URL`; the default is
  `http://10.0.2.2:8000/api/v1` (Android emulator). Release builds must use https.

## Auth and navigation

- Auth state is `AuthController`, an `AsyncNotifier` of `AuthUser?`.
- go_router redirects signed-out users to `/login` and signed-in users to `/home`.
- The login screen takes "Email or phone" (the API field is `login`).
- Each business role (business admin, warehouse, production, representative,
  accountant) uses the same app with its own screens. The super admin is not in
  this app: they use the web dashboard at `/admin` in `suitflow-api`, so build no
  super admin screens here. What a user sees is driven
  by the roles and permissions the API returns, which are data and can change
  without a release. Never hard-code role names into screen logic beyond reading
  that data.

## Design system (from day one)

The UI, theme and styling are a first-class part of the build, not an afterthought.

- All colours, type, spacing, radii and elevation come from central tokens in
  `lib/app/theme/`. No raw hex values, magic numbers or ad hoc `TextStyle`s in
  screens.
- Light and dark themes must both look polished; the dark look is the reference
  from the client's sketches.
- Semantic colours for the business domain: blue for trading, orange for
  manufacturing, teal for inventory and accounts. Use them as named roles.
- Shared widgets live in `lib/core/widgets/` (buttons, inputs, cards, list tiles,
  empty, error and loading states). Screens compose these instead of restyling.
- Design for small phones and poor connectivity: clear loading and offline
  states, large touch targets, minimal typing.
- Keep RTL possible: use `EdgeInsetsDirectional` and `AlignmentDirectional`, and
  keep user-facing strings out of widget code so Urdu can be added later.

## Language and access (done)

- Every user-facing string lives in `lib/core/l10n/app_strings.dart` (English and
  Urdu); widgets never hold literal text. The language button switches live and
  the layout flips to RTL. The choice is remembered (`LanguageStorage`) and Urdu
  text uses the bundled Noto Nastaliq Urdu font (`assets/fonts`, applied by
  `AppTheme.forUrdu`; OFL licence in `assets/fonts/OFL.txt`).
- Home tiles come from `lib/features/dashboard/domain/home_sections.dart`: a tile
  shows when the user holds any of its permissions. Add a module's tile there.
- `AuthController` signs in, restores the saved session (401 clears the token;
  no signal shows a retry and keeps it) and refuses super admin accounts.
- Tests fake `AuthRepository` and `TokenStorage` (`test/support/fakes.dart`).

## Module screens (done)

- Every business module is one entry in `lib/features/modules/domain/modules.dart`
  (API path, view and manage permissions, business option, form fields, extra
  actions). One list, form, detail and report screen in
  `lib/features/modules/presentation/` serve them all; add a module by adding an
  entry, its labels in `module_strings.dart` (English and Urdu) and a home tile.
- Business options come from `/auth/me` (`business.features`, in
  `AuthUser.features`). An option the super admin switched off hides the tile,
  field, choice or action that needs it; unknown options count as on.
- New sales and recoveries get a `client_uuid` (`newClientUuid()`), so a retried
  upload is saved once. The offline database and sync queue are still to build.
- Tests fake `ResourceRepository` (`FakeResourceRepository` in
  `test/support/fakes.dart`).

## Dashboard, ledgers, PDFs and pickers (done)

- Home is the dashboard: `dashboardProvider` (`GET dashboard`) drawn by
  `DashboardView` (tape chart, `StatTile`, `RankRow`, `SplitBar`), quick-action
  chips, then the module tiles. Blocks the API omits are not drawn. Pull to
  refresh and a refresh button on every page.
- Customer and supplier ledgers open `LedgerScreen` (`ActionScreen` on
  `ModuleAction`) with a PDF statement (`lib/core/pdf/`, `pdfOutputProvider`;
  tests use `FakePdfOutput`). PDFs are Latin only: Nastaliq is not supported by
  the `pdf` package.
- Suits are chosen with `SuitPicker`: by product and quantity; scan, range and
  paste appear only when the business has `barcode_labels`. Stock list has a
  selection mode for bulk label printing (`printLabels`).

## Look and navigation (done)

- Bright, modern look: soft grey canvas with white rounded cards in light mode,
  a dark gradient header band (`GradientHeader`, tokens `AppColors.midnight*`,
  `onHeader*`), rose primary, pill buttons, round-icon grid on Home.
- `HomeShell` is the signed-in screen: Home plus a `FloatingNavBar` whose
  groups come from `NavGroups` (sell, stock, money, more); a group with nothing
  the person may open is hidden. Add a module's section id to a group there.
- A Scaffold's `bottomNavigationBar` must not use a plain `Center` (it fills the
  height); use `heightFactor: 1`.

## Filters, reports, receipts, sign-in and limits (done)

- Lists: a module sets `dateFilter` and `quickFilters` in `modules.dart`;
  `FilterBar` (today, this week, this month, picked range, choices, All) sends
  `from`, `to` and the choice as query parameters. Reports with dates pass the
  same range.
- Reports: `buildReportBlocks` turns any report JSON into figures and tables.
  On screen (`report_visuals.dart`) figures are cards (with a paid/due split
  bar) and a table becomes a chart (day bars for dates, ranked bars otherwise)
  plus one card per row; the PDF (`buildReportPdf`) keeps bordered tables with
  a shaded header and page numbers. New report fields need no new screen.
- Receipts: the `sale_receipts` option (super admin switch) shows a print button
  on a sale; `buildReceiptPdf` makes an 80 mm roll receipt. PDFs are Latin only,
  so Urdu names print as `?`.
- Sign-in: gradient top, logo (`assets/icon/suitflow_icon.png`), one entrance
  animation and a shake on error. No looping animation, so tests settle.
- Input limits live in `FieldLimits` (digits only for money, 13 digits, three
  decimals, text 255, notes 1000). Forms are one card with a pinned save button.

## Quality

- Run `flutter analyze --no-fatal-infos` and `flutter test` before committing.
  CI runs the same two commands.
- Add widget tests for every screen and unit tests for logic.
- Money is integer minor units or fixed decimals, never doubles.

## Git workflow

- Commit directly to `main` in small commits with conventional messages
  (`feat:`, `fix:`, `docs:`, `chore:`). Run `git pull --rebase` before each push.
- After each push, read the GitHub Actions run and fix any red job before
  starting new work.
- Never commit `.env` files, keys, passwords or tokens.

## Build order

Follow `suitflow-api/docs/03-roadmap.md`. Screens are built after the API
endpoint they depend on exists. Before building, raise the open decisions with the
owner: roles package, commission model, offline sync conflict rules, Urdu/RTL
from the start or later, and credit sales / returns / stock write-offs.

## Forms, details, filter counts and receipts (done)

- Add forms (`ModuleFormScreen`) group fields into cards (the suit picker in its
  own card) and pair short fields (dates, amounts, choices) side by side. Save
  is a large full-width button; sales also get "Save & print" (`submitAndPrint`,
  needs `sale_receipts`) that opens the till receipt after the sale is saved.
- A sale's customer is optional (walk-in, cash only: credit is offered only once
  a customer is chosen, `FieldSpec.optionNeeds`). Recoveries pick from customers
  who owe (`lookupQuery: {'owing': 1}`).
- Detail pages use `RecordView`: header with status chips and actions, figure
  cards (total, paid, due...), a facts card, and related records as cards.
- Filter chips show how many records they would list: the list screen asks
  `per_page=1` per chip and reads `meta.total` (`PagedResult.total`); tests'
  `FakeResourceRepository` keeps those out of `listCalls` (see `countQueries`).
- Receipts have two layouts (`ReceiptLayout.roll` 80 mm, `a4` invoice).
- Edit and delete: a module sets `canDelete` (API has `DELETE path/{id}`), and
  optionally `editAny` and `editFields` (a recovery or settlement edit form omits
  the customer or representative). The detail page shows edit and delete by
  permission; delete asks first and shows the API's reason when a record is in use.

## Undoing stock-moving records (done)

- Sales, purchases, distributions and production batches set `canDelete`,
  `impact` and `editFields` in `modules.dart`. Before deleting, the detail page
  asks `GET path/{id}/impact` and lists the effects (stock, balances, payments)
  in the confirm dialog; if the API reports blockers (a suit already sold or
  issued, fabric already used) the dialog shows them and offers no delete button.
- After a delete or an edit, the effects the API returns are shown in a toast
  (`effects-toast`). `ApiResourceRepository` keeps a response's `effects` next
  to its `data`.
- Edit forms only offer fields that move nothing (a sale's customer, date, paid
  on credit sales and note; a purchase's reference, date and notes; a
  distribution's date and note; a batch's start date and notes). To change
  suits or quantities, delete and record again.


## Cached pages (done)

- `resourceRepositoryProvider` wraps the API in `CachingResourceRepository`: a
  list, record or report that was loaded once is answered from memory (same
  path, query and page) until the person refreshes (refresh button, pull down,
  retry: `clearCache()`), saves, edits, deletes or runs an action (every `send`
  clears it), or signs in or out. A failed read is not kept. Nothing is stored
  on disk; closing the app forgets it. A new screen that reloads on a refresh
  gesture must call `ref.read(resourceRepositoryProvider).clearCache()` first.
- `FakeResourceRepository` counts `clearCalls`.

## Android release build (done)

- Release builds run R8; `android/app/proguard-rules.pro` keeps ML Kit's start-up
  classes, without which the camera scan fails with "getClass() on a null object
  reference" (only in release APKs, not `flutter run`). Keep the rules when
  changing the build or the scanner package.

## Business profile, branded header and dashboard figures (done)

- `AuthUser.profile` (from `/auth/me` `business`) feeds `BrandedAppBar` (logo and
  business name on every page) and `BusinessProfileScreen` (More group, needs
  `settings.view` / `settings.manage`). The logo comes from `businessLogoProvider`.
- Dashboard amounts all print through `_money` ("PKR 1,250" / Urdu "روپے"); the
  "Finished suits" card shows ready-to-sell counts and value, where they are, and
  `production.finished_month` / `finished_total`.

## Picking suits: scan or list (done)

- `SuitPicker` (sales, distributions) always offers "Pick from list"
  (`SuitListSheet`: searchable `stock-items`, status chips, tick many, load
  more); ticked suits go out as `stock_item_ids` (a suit also scanned is sent
  once). Scan, range and paste still need `barcode_labels`.
- A sale return uses `FieldType.saleItems` (`SaleItemsPicker`): the sale's own
  suits are ticked in a list (already returned ones are locked), with Scan when
  barcodes are on. `ModuleFormScreen.record` carries the sale.
- Text fields for new barcodes (purchases, batch completion) have a scan button.

## Branded PDFs and letterhead (done)

- `PdfBrand` (`lib/core/pdf/pdf_brand.dart`) carries the business name, contact
  lines, tax number, footer note and logo; `loadPdfBrand(ref)` builds it from
  `AuthUser.profile` and `businessLogoProvider`. Reports, ledgers and receipts
  take an optional `brand`: logo and details in the header, the footer note, and
  a faint logo watermark on A4 pages. The 80 mm roll shows a small logo and the
  details but no watermark.
- `buildLetterheadPdf` prints a blank A4 letterhead (header, watermark, footer);
  the business profile page has a "Print letterhead" button. A logo that cannot
  be decoded is left out, never an error. PDFs stay Latin only.

## One look with the floating bar (done)

- Chips (filters, choices, picked suits) and quiet/outlined buttons use the
  bar's colours from the theme (`AppColors.mintSoft` / `mint` on light,
  `darkNav` on dark, midnight ink, pill shapes, no outline). Set it in
  `app_theme.dart` only; screens do not restyle chips or buttons.
- Scanner (`BarcodeScanScreen`): an aiming frame with a line; a new code turns it
  green with a tick and the code (`scan-tick`), a repeat shows amber
  (`scan-dup`), and the last codes are listed as ticked chips.

## Simpler home (done)

- The 7-day bar chart is gone. Home reads top to bottom: greeting header,
  quick-action chips, summary (`DashboardView(part: summary)`: today's sales with
  yesterday / last 7 days / this month as plain PKR figures, then the finished
  suits card), the module grid, then the details (`part: details`: overview
  tiles, cash vs credit, stock, top products, debtors, recent sales).

## Offline queue (done, first version)

- For a representative (`AuthUser.representativeId`) with `offline_sync` on
  (`offlineQueueEnabled`): a sale, recovery or sale return that fails for lack of
  signal (`ApiException.statusCode == null`) is kept in the outbox
  (`features/offline`) instead of erroring, and the form closes with a "saved on
  this phone" message. A module or action opts in with `offline: true`; forms
  take `offlinePath`. Records carry `client_uuid`, so a retry never doubles.
- `OutboxController` uploads oldest first (`OutboxRunner` in `HomeShell`: on
  open, on resume, every 30 s while enabled). No signal, 401 or 5xx keep a record
  waiting; any other refusal marks it **failed** with the server's reason. The
  Home banner opens `OutboxScreen` (retry, delete). Storage is
  `OfflineStore` (shared_preferences, keys scoped per user via `owner`); tests
  use `MemoryOfflineStore`.
- `OfflineReadRepository` keeps products, customers, stock-items and sales lists
  on the phone and answers from them when there is no signal. The app opens from
  the last signed-in user when offline (`AuthController`).
- Still to do: printing a receipt for a record still in the outbox; a periodic
  background refresh of the saved lists (they refresh whenever a screen loads
  them online).
