# wildhack

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Install a fresh Android development build

The debug app copies `assets/db/wildcard.db` into its writable app database on
each startup. To install the latest bundled database and pipeline on a phone:

1. Uninstall the existing WildHack app from Android Settings > Apps. This also
   removes the app's local database and locally recorded sightings.
2. From the project directory, run:

   ```powershell
   flutter clean
   flutter pub get
   flutter run
   ```
