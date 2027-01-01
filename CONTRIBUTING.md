# Contributing to Nomi

Install the Flutter SDK and Android toolchain listed in README.md, or Xcode for iOS. Run these commands from the repository root.

    flutter pub get --enforce-lockfile
    flutter test
    flutter run

Before a pull request, run dart format lib test, flutter analyze lib test and flutter test. Keep each change focused, explain its purpose, include regression tests and show UI changes using fictional data. Use flutter pub add for dependency resolution and commit the lockfile. Choose free and open-source dependencies suitable for F-Droid. Keep bank integrations, analytics and proprietary trackers out of the app.

For bugs, include the app version, OS version, reproduction steps, expected result and observed result. For feature requests, describe the task and how you would test it. Never attach real ledger data, backup files, signing credentials or recovery codes.

Contributions are licensed under GNU GPL version 3 or later.
