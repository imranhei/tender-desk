# Tender Mate 2.3.1

This is the complete Flutter app for Android and web. It connects directly to **https://tenderai.ampecportal.com**. Your existing server and database stay in place.

## Windows build

Extract the entire ZIP into a fresh folder. In the folder containing `pubspec.yaml`, run the following in PowerShell.

```powershell
.\build-apk.bat
```

The script checks the Android folder, keeps the Pub cache beside the project on the same drive and opens the output folder after a successful build. The release APK is at `build/app/outputs/flutter-apk/app-release.apk`. The project retains the existing development signing configuration. Configure your own release key before publishing. Keep your previous signing key if you are updating an installed copy.

The Android configuration targets Flutter 3.41.9, Java 17, Android SDK platforms 35 and 36, Build Tools 35.0.0, Gradle 8.14, Android Gradle Plugin 8.11.1 and Kotlin 2.2.20. Use `flutter doctor -v` to check your local installation. The first build requires Internet access for packages and Gradle dependencies.

## Sign in and share

Use the account username assigned by the administrator. You can also sign in using your registered email if your account has no username.

- On a trusted Android device, check **Remember me** before signing in. The app saves the username and password in encrypted device storage after successful authentication. It pre-fills the next login. Anyone with access to the unlocked app can use these credentials. Uncheck the box or select **Account → Forget saved login** to remove them. Signing out alone keeps the saved login.
- The dashboard compares Today with the last ten calendar dates including today. Tap a badge to open the original green list filtered by website and period. A website name opens the first period with results. All websites combines the sources. The calendar changes the first period.
- Open a tender and tap the **share icon at the upper right** of the detail popup. The back arrow at the upper left returns to your list. Check the image before tapping Share and selecting a recipient. WhatsApp opens first, then WhatsApp Business if installed instead. The Android share sheet is the fallback. No message is automatically sent.
- The image includes internal assignments, Fit with, distance and scope. Missing fields show a fallback. The app labels office distance separately from manual CBD distance. Very long records use multiple numbered PNGs. Share files reside in the app cache. It removes files over one hour old on the next Android activity start or export.
- Browser testing keeps browser autofill and image previews. App-managed password storage and WhatsApp handoff are Android features.

## Existing tender list

Login uses a simple white layout with a yellow button and blue check icon. Tender websites retains the existing white and yellow design. After choosing a website you see the original green Tender Mate dashboard from [tender-desk on GitHub](https://github.com/imranhei/tender-desk/tree/e847ec90a9d2fc217c03bb099958a30ac59d654c). The three buttons, rounded search field, compact cards, editor and About dialog use the original design. The detail sheet adds fixed back and share controls.

- Tap a website to start on **Opening** with its filter already selected. The first list and the three tab counters use the selected website and publication dates.
- Tap the filter icon inside the search field to switch websites or change the publication dates. **Clear filter** removes the website selection. The current publication dates stay selected. Select **All dates** to see earlier tenders.
- Tap Back to return to the website picker. Use your initials to open account options or sign out.

## Run in Chrome on Windows

Open this project folder in VS Code. Stop any previous Flutter session completely. Remove any old API or port override from your personal run configuration. Start Chrome with the included script or run these PowerShell commands from the folder containing `pubspec.yaml`.

```powershell
flutter pub get
flutter run -d chrome --web-hostname=localhost --web-port=5173
```

Open `http://localhost:5173`. Flutter 3.50.3 also reads the included `web_dev_config.yaml`. This pins the development server to the origin allowed by the deployed API. If port 5173 is in use, close the earlier development server before restarting. No backend configuration change is needed for this origin.

## Run on Android in VS Code on Windows

1. Extract the ZIP. Open the enclosed `tender-desk-main` folder, which contains `pubspec.yaml`.
2. Start the Android emulator. In the VS Code terminal, run the following commands.

```powershell
.\run-emulator.bat emulator-5554
```

If Flutter lists a different device ID, use that ID. You can also run `.\run-emulator.bat`. This version targets Flutter 3.41.9 and Dart 3.11.5. Use your existing Android SDK and JDK 17 setup.

3. Sign in with your existing Tender Mate API account. No API key, password or database file is included. A new app process requires a fresh sign-in. The session refreshes while the app is open. Password recovery depends on your server's reset settings.
4. Tap a website to see its tenders. Use the calendar on the website screen or the search filter on the dashboard for **Today**, **Custom date range** or **All dates**. Tap **All websites** to browse every source. The source menu switches between NT, VendorPanel, VIC and the other websites returned by the API.

If replacing a checkout, back up your local changes and signing configuration first. The easiest option is to run this extracted folder as a complete project. The Android application ID is unchanged. To keep earlier on-device edits, update the app with the same signing key and avoid clearing app data.

## How the API is used

The app signs in through `POST /api/auth/login` using username and password. Existing email logins remain supported, and password recovery uses the registered email. It uses the existing access and refresh token flow and calls `POST /api/tenders/all` with the bearer token. The server resolves today's publication date.

**Today’s badges** use this body.

```json
{
  "summary_only": true,
  "source_id": "all",
  "published_date": "today"
}
```

The app combines two sets of `source_counts` by source ID and hides websites with zero in both periods. It sums those counts for All websites. This excludes the reserved manual and all IDs. The workflow counts come from `tab_counts`. A closing-soon tender may also be open, so the tab counts are never added together.

**The selected website** opens the original Opening tab for the current publication filter. The total badge counts all matching publications, so closed tenders can make this total higher than the open count.

```json
{
  "source_id": "nt_tenders",
  "tab": "opening",
  "published_date": "today"
}
```

**Custom publication dates** send a start and end date as calendar dates. For example, this is the request for open tenders across all websites from 1–17 December 2026.

```json
{
  "source_id": "all",
  "tab": "opening",
  "published_from": "2026-12-01",
  "published_to": "2026-12-17"
}
```

These two date fields replace `published_date`. All dates omits all three. Changing dates updates the website counts, workflow tabs and list. Search and page requests keep the active source, tab and date filters. Further pages use the opaque `next_cursor`. The app uses the existing paginated list format with `results`, `total` on page one, `has_more` and `next_cursor`. Detail requests keep the separate NT and shared tender routes.

The Today screen refreshes when resumed and at midnight in Bangladesh. Pull down to refresh manually. Opening the app reads API data and does not start collection.

## Account and saved work

Favorites, assignments, company fit and manual CBD distances remain local to this device, now separated by user ID and API address. Use **All dates** to see saved tenders published on other days. If the initials menu offers **Import earlier device edits**, use it only for your own edits on the same installation and API address. Existing account edits have priority. Clearing storage or uninstalling the app can remove these edits.

## Connection and build notes

- Both debug and release builds use the hosted HTTPS API by default. The base URL lives in `lib/session.dart`. There is no local server setup for normal use.
- If you need to point the emulator at a matching local API, use `flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8080`. Use the server root without `/api`.
- For Chrome, run `.\run-web.bat` from this folder.
- A connection error can mean a network, server or HTTPS certificate issue. Confirm the API host is reachable from the emulator. The app keeps certificate verification enabled.
- The Android project retains the original development signing configuration. Use your own release keystore before publishing to Google Play. The ZIP contains Flutter source, not a signed APK.

See [VERIFICATION.md](VERIFICATION.md) for tests and [CHANGES.md](CHANGES.md) for the file list.
