# wildhack

# WILD_CARD — Tiger Re-Identification & Field Monitoring App

A Flutter application built for wildlife monitoring and individual tiger re-identification, designed around offline-capable field workflows, local SQLite storage, and sighting/sync management.

## Key Features
* **Tiger Re-Identification & Registry:** Browse and register individual tigers (`tiger_registry_page.dart`, `tiger_registration_dialog.dart`) and view reference imagery (`tiger_reference_image.dart`).
* **Encounter & Sightings Ledger:** Record field encounters (`encounter_screen.dart`) and review historical logs (`sightings_ledger_page.dart`).
* **Offline-First Data & Sync:** Local SQLite persistence (`database_service.dart`, `assets/db/wildcard.db`) with session management (`session_service.dart`) and field sync workflows (`field_sync_page.dart`, `sync_service.dart`).
* **Model & Evaluation Utilities:** Includes `tflite_service.dart`, integration tests (`integration_test/tflite_database_integration_test.dart`), and evaluation scripts under `eval/` (`batch_eval.py`, `batch_report.md`).

## Project Structure
```text
lib/
├── main.dart
├── app_routes.dart
├── color.dart
├── models/          # Sync and data models
├── screens/         # Dashboard, encounter, registry, ledger, sync, auth
├── services/        # Database, session, sync, TFLite services
└── widgets/         # Reusable UI components
assets/
├── db/              # Local SQLite database (wildcard.db)
├── images/          # App backgrounds, icons, demo imagery
└── tiger_db_photo/  # Reference tiger images
eval/              # Batch evaluation scripts and reports
test/              # Unit, widget, DB, and pipeline inspection scripts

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
