# Tender Mate app changes

The Android and web app use the hosted Tender API. This archive contains the full Flutter project. The previous fictional data and local test repository are isolated in test/support. The app reads live data.

## Dashboard restoration

This build uses the [original GitHub design](https://github.com/imranhei/tender-desk/tree/e847ec90a9d2fc217c03bb099958a30ac59d654c) for the tender list and its sheets. It keeps the two new screens, the working API connection, the centered loading indicator and the source and date filters. The app opens on the original Opening tab with the selected website already applied.

The new `lib/dashboard_theme.dart` contains the original Material theme. The route in `lib/websites_page.dart` scopes this theme to the dashboard. Changes to `lib/dashboard_page.dart`, `lib/tender_card.dart` and `lib/sheets.dart` restore the original presentation and keep date-only deadlines and manual CBD distances working. The calendar on the website picker and the dropdown on the dashboard share the same publication choices.

## Login and browser connection update

- Updated the API base in `lib/session.dart` to the verified deployment and adjusted the HTTP tests.
- Added `web_dev_config.yaml` and updated `run-web.bat` to use localhost port 5173.
- Updated `lib/login_page.dart` to hide the password when submitting. Updated the startup notes in `README.md` and `VERIFICATION.md`.
- The complete change list below is relative to the original Flutter project.

## New files

- `CHANGES.md`
- `android/app/src/main/res/drawable/ic_tender_mate.xml`
- `android/gradle/wrapper/gradle-wrapper.jar`
- `android/gradlew`
- `android/gradlew.bat`
- `lib/dashboard_theme.dart`
- `lib/login_page.dart`
- `lib/published_filter.dart`
- `lib/published_picker.dart`
- `lib/session.dart`
- `lib/style.dart`
- `lib/websites.dart`
- `lib/websites_page.dart`
- `test/mobile_test.dart`
- `test/support/demo_repository.dart`
- `test/support/demo_tenders.dart`
- `web_dev_config.yaml`

## Updated files

- `README.md`
- `VERIFICATION.md`
- `android/app/src/main/AndroidManifest.xml`
- `lib/dashboard_page.dart`
- `lib/main.dart`
- `lib/models.dart`
- `lib/nt_tender_repository.dart`
- `lib/sheets.dart`
- `lib/tender_card.dart`
- `lib/tender_repository.dart`
- `pubspec.yaml`
- `run-web.bat`
- `test/dashboard_test.dart`
- `test/demo_repository_test.dart`
- `web/index.html`
- `web/manifest.json`

## Moved files

- `lib/demo_tenders.dart` moved to `test/support/demo_tenders.dart`. A copy left behind by an older checkout is unused.
