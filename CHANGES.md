# Tender Mate 2.3.1

- Added a blue tick to the yellow Android launcher icon and matching raised login badge.
- Replaced the glass login panel with a simple white layout and username/password fields. Username sign-in uses the server’s username parameter. Existing email accounts, password reset, and encrypted Remember me credentials remain supported.
- Added date comparison badges and totals. Website rows with zero in both periods are excluded from the dashboard. The original website filter still lists all configured sources.
- Preserved the original tender dashboard, green theme, cards, tabs and search. Added a fixed back arrow at the left and a share icon at the right of the tender detail sheet. The share icon opens a full PNG preview.
- Included the current assessment and original link in the image. Preserved server assessment data when the details endpoint omits it. Saved device edits have priority.
- Added Android image sharing via temporary content URIs, WhatsApp Business support and a system sharing fallback.
- Updated Windows build and emulator commands, added Android file checks, and aligned Gradle and Kotlin with Flutter 3.41.9.
