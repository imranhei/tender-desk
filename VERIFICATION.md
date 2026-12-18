# Tender Mate verification

The included tests exercise the app with controlled API responses. No live credentials or production records are part of these tests.

## Repeatable checks

From the project root, use Flutter 3.50.3 with Dart 3.14.3.

```powershell
flutter pub get
dart analyze
flutter test
flutter build web --no-web-resources-cdn
```

## Dashboard checks

- The app uses the original green dashboard theme from the GitHub main branch at `e847ec9`. Widget checks verify the original 48-pixel toolbar, the order of the three buttons and search field, the filter inside search and the color of the editor sheet.
- Tests select NT Tenders, VendorPanel, Victoria Tenders and All websites. They cover source-specific first requests, switching sites and tabs, zero results, clearing the filter and returning to the website picker.

## Coverage

- The provided summary fixture returns 12 VendorPanel tenders, 7 NT tenders and 4 websites with zero. The app shows 19 in All websites. Opening, Favorite and Closing Soon display separate totals.
- Tests assert the exact publication summary and custom list bodies, plus source selection, search, cursor continuation, date reset, stale response handling and retry.
- Widget tests cover sign-in, sign-out, account separation, password recovery, previous edits, a centered progress indicator, date picker, tabs, details and favorites. Screen widths include 320, 390 and 768 logical pixels.
- A separate local HTTP check used Flask with a temporary database and simulated publication filters. It covered invalid and valid sign-in, 56 generated tenders over two pages, separate NT and shared details, favorites, date filters and sign-out. This temporary test server is excluded from the app.
- The deployed HTTPS service returned a successful health check. The public API description lists the publication filters. Live OPTIONS checks confirmed that both the login and tender endpoints allow http://localhost:5173. No account credentials were sent to the hosted API and no hosted data was changed. The authenticated workflow was tested using local fixtures. Android emulator execution was unavailable here.

## Check on your emulator

Sign in, open VendorPanel and confirm only VP records appear. Switch to NT. Choose a custom publication range and verify the results, then return to Today. Pick All dates if you want to browse older favorites. Counts on the live system will vary with the publication date and source data.
