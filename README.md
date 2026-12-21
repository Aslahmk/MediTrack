# MediTrack — Smart Medicine Reminder & Medication Tracker

An offline-first Flutter Android application for organizing existing prescribed medications, scheduling local reminders, tracking intake history, monitoring medicine stock, and reviewing adherence reports.

> **Disclaimer:** MediTrack is a personal medication tracking and reminder tool only. It does not diagnose conditions, prescribe medicines, recommend dosages, or replace advice from a qualified healthcare professional.

## Tech Stack

- **Flutter** 3.19.5+ / **Dart** 3.3+ (Null Safety)
- **Material 3** (Light, Dark & System themes, Teal `#0D9488` design system)
- **State management:** `flutter_riverpod`
- **Local database:** `sqflite` + `path` (foreign keys, unique constraints, transactions)
- **Preferences:** `shared_preferences`
- **Navigation:** `go_router` (`StatefulShellRoute` bottom nav)
- **Notifications:** `flutter_local_notifications` + `timezone` + `flutter_timezone`
- **Charts & Calendar:** `fl_chart`, `table_calendar`, `intl`

## Features Implemented

1. **Onboarding & Local Profile** — Privacy overview, name capture, persisted completion.
2. **Home Dashboard** — Personalized greeting, daily adherence progress, scheduled/taken/pending/skipped/missed counts, upcoming reminder, low-stock warning banner, today's schedule with quick actions.
3. **Medicine Management** — Add, edit, search, archive/restore (preserving history), delete with confirmation, active/archived filter, medicine types, display colors, full input validation.
4. **Medication Scheduling** — Daily or selected weekday schedules, multiple reminder times per day via native time picker, start/end dates or ongoing schedules, automatic notification rescheduling on edit/archive/delete.
5. **Local Notifications** — Android notification channels, runtime permission request, exact-alarm check with inexact fallback, Taken / Skip / Snooze actions (foreground & background), configurable snooze interval, tap-to-open navigation, Test Notification button in Settings.
6. **Intake Tracking** — Pending, Taken, Skipped, Missed (2-hour tracking window), UTC timestamps in SQLite, snooze without marking taken, intake correction with automatic stock reconciliation.
7. **Calendar** — Interactive monthly `table_calendar` with status dot indicators and daily dose list.
8. **Medication History** — Chronological log with search, status filters, date range picker; preserves archived medicine history.
9. **Analytics & Reports** — `fl_chart` weekly stacked bar chart, 7-day adherence trend line chart, today/weekly/monthly cards, medicine-specific stats, transparent adherence formula excluding future pending doses.
10. **Refill Tracking** — Idempotent stock deduction on `Taken`, automatic reversal on correction, non-negative stock guardrails, refill dialog, stock movement ledger, low-stock warnings.
11. **Settings** — Profile editing, Light/Dark/System themes, notification permission status, sound/vibration/snooze preferences, Test Notification, optional Demo Data loader (fictional records, reminders disabled by default), About/Privacy, Reset local data with explicit confirmation.

## Project Structure

```text
lib/
  core/
    constants/     # App constants, colors, disclaimers, channels
    router/        # go_router navigation & bottom nav shell
    theme/         # Material 3 light & dark themes
    utils/         # Date/timezone helpers, ID hashing, validators
  database/        # SQLite helper, schema v1, foreign keys, indexes
  models/          # Profile, Medicine, Schedule, DoseRecord, StockMovement, Analytics
  providers/       # Riverpod providers & AppActionsController
  repositories/    # SQLite & SharedPreferences data access
  screens/         # Onboarding, Home, Medicines, Calendar, History, Reports, Settings
  services/        # NotificationService, DoseSchedulerService, DemoDataService
  widgets/         # Reusable cards, chips, dialogs, empty states
  app.dart
  main.dart
```

## Setup & Build Commands

```powershell
flutter pub get
dart format .
flutter analyze
flutter test
flutter build apk --release
```

## Android Permissions

Configured in `android/app/src/main/AndroidManifest.xml`:

- `POST_NOTIFICATIONS` — Required on Android 13+ to show reminder notifications.
- `RECEIVE_BOOT_COMPLETED` — Reschedules reminders after device reboot.
- `SCHEDULE_EXACT_ALARM` — Enables exact alarm timing when permitted by the user/OS. When denied, MediTrack falls back to `inexactAllowWhileIdle`.
- `VIBRATE` — Optional reminder vibration.

## Known Limitations

- Android Doze mode, OEM battery optimizations, force-stopping the app, or disabled exact-alarm permissions can delay or suppress scheduled notifications. MediTrack cannot guarantee exact delivery.
- Offline-only MVP: no cloud backup, sync, or multi-device support.
- Release builds are currently signed with the default debug key in `android/app/build.gradle` for local testing. Configure a release keystore before publishing.
