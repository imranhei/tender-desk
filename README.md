# Tender Desk — UI Tender Mate

A standalone Flutter app for testing the tender interface with **fictional sample data**. It needs no Python server, MySQL database, API URL, access key, login or tender-site connection.

## Run on your existing Android emulator

Extract this folder to, for example, `D:\Apps\tender_desk_ui_demo`, then open it in VS Code.

```powershell
cd D:\Apps\tender_desk_ui_demo
flutter pub get
flutter devices
flutter run -d emulator-5554
```

Use the actual device ID from `flutter devices`. If your emulator is not running, list it with `flutter emulators`, then launch it using its emulator ID:

```powershell
flutter emulators --launch YOUR_EMULATOR_ID
```

Replace `YOUR_EMULATOR_ID` with the ID shown by `flutter emulators`. The optional `setup.bat` only installs Flutter dependencies. Native Android files and the previous Kotlin cache settings are included. Keep using your installed Flutter/Android SDK and NDK.

### Chrome

```powershell
flutter run -d chrome
```

This version makes no tender API requests, so it has no third-party CORS dependency.

## What you can test

- Opening, Favorite and Closing Soon tabs with sample counts.
- Search and filtering by Ampec, TEC or IoT.
- Tender details, release/opening date, closing date, work type and source.
- Adding/removing favorites and using Discard.
- Editing company fit, manual CBD distance and assigned person.
- Local persistence across app restarts.
- Resetting sample data from the demo information/settings panel.

All tender references, descriptions, people and distances are examples. Sample dates are generated relative to first use/reset so that Closing Soon initially contains results. The same examples and your edits are then retained locally; resetting creates fresh sample dates. Initially there are 12 examples: 11 Opening, 3 Favorite and 4 Closing Soon. These lists overlap; one closed example appears only in Favorite.

## What changed from the backend version

- The Connection sheet was removed.
- Backend URL and access-key settings were removed.
- HTTP requests and external tender links were removed.
- The sync action became a local refresh.
- The header explicitly identifies the app as a demo.
- Favorites and edits belong to this device/browser, rather than a shared server.
- There is no 2 pm collection or automatic 10-day deletion in this UI-only version. Those services can be added with the backend later.

## Can I delete the old backend?

In the previous `tender_desk_nt` package you can remove:

- `backend/`
- `deploy/`
- `compose.yaml`

Keep the previous `flutter_app/` platform files if you still use that project. Its old Dart code expects a backend, so deleting the backend folder alone will not provide dummy data. This standalone demo package already contains the replacement Flutter code and does not need the old project folders or Python platform script.

The old source folder and any existing MySQL database are separate: deleting backend source files does not delete database records. This demo never connects to your database.

## Local demo storage

Changes are stored with `shared_preferences` on the emulator/device or in the current browser profile. They are not synchronized to other devices. **Reset demo data** resets only this app's demo records. It does not clear unrelated settings or touch a MySQL database.

## Add a backend later

The interface in `lib/tender_repository.dart` separates data access from the widgets. The included `DemoTenderRepository` supplies local examples. A future HTTP implementation can provide the same methods while keeping the dashboard, cards and editing forms.

## Main files

| File | Purpose |
| --- | --- |
| `lib/main.dart` | Starts the demo app and defines its theme |
| `lib/dashboard_page.dart` | Dashboard, tabs, refresh and demo information |
| `lib/tender_repository.dart` | Repository interface and local demo persistence |
| `lib/demo_tenders.dart` | Fictional sample tender definitions |
| `lib/tender_card.dart` | Tender list cards |
| `lib/sheets.dart` | Detail and editing sheets |
| `lib/models.dart` | Tender model and date formatting |

## Checks

```powershell
flutter analyze
flutter test
```

See `VERIFICATION.md` for checks performed on the delivered demo project.
