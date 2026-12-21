# Verification

Flutter 3.41.9 and Dart 3.11.5 were used for the checks below.

- Dart static analysis found no issues.
- All 48 Flutter tests passed. Tests include username login, login recovery, successful and failed credential saving, clearing remembered credentials, today and ten-day requests across calendar boundaries, source selection, workflow fields, PNG encoding, long descriptions, share confirmation and paging.
- The simplified login screen and fixed detail header were rendered and visually inspected with test data. The previous count table and PNG renderer are unchanged.
- The Android Kotlin activity compiled against Android SDK 36. The native share action was tested at the Flutter method-channel boundary. Real WhatsApp delivery and device persistence still need a physical device or a configured Android emulator.
- The deployed health endpoint reported a connected database. The summary endpoint returned HTTP 401 without authorization. Tests use controlled responses and contain no real account credentials.

## Check on Android

1. Run the included build script from the extracted project folder.
2. Sign in using your username with Remember me checked. Sign out, check the masked password and sign back in. Use Account → Forget saved login and verify the next login is blank.
3. Compare badges with the server. Test a website with ten-day data and no new tenders today.
4. Set a tender as a favorite and edit the assignment, fit and distance. Reopen details and tap the top-right share icon to preview the PNG. Check that the top-left arrow returns to the tender list.
5. Check the scope and internal data before choosing a recipient. Cancel from WhatsApp to test returning to Tender Mate.
