# SuitFlow App

Flutter mobile app for **SuitFlow**, a multi-business app for suit businesses
that buy or manufacture suits and sell them through village representatives.

The backend lives in the `suitflow-api` repository (Laravel).

## Stack

- Flutter, Material 3 (light and dark themes)
- Riverpod (state and dependency injection)
- go_router (navigation)
- Dio (HTTP) and flutter_secure_storage (API token)

## Setup

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

### API address

The default API address is `http://10.0.2.2:8000/api/v1`, which is the host
machine as seen from the Android emulator (run `php artisan serve` in the API
project). Override it for a real device or another server:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api/v1
```

Debug builds allow plain `http`; release builds must use `https`.

## Project layout

```
lib/
  main.dart
  app/                 # app widget, router, theme
  core/
    config/            # Env (API address)
    network/           # Dio client, ApiException
    storage/           # secure token storage
    utils/, widgets/   # shared helpers and widgets
  features/            # one folder per feature
    auth/              # presentation / data / domain
    dashboard/
    inventory/ purchases/ production/ distribution/
    sales/ accounts/ reports/ users/ settings/
```

Each feature keeps its own screens (`presentation`), API and local storage code
(`data`), and models (`domain`). Features do not import each other's internals.

## Conventions

- Field names and endpoints follow the API docs in `suitflow-api/docs`.
- Run `flutter analyze` and `flutter test` before committing.
