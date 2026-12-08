# driver_app

A cargo application with integrated GNSS spoofing feature.

## Getting Started

Use the user account created for the driver by an administrator. A linked `driverId`
is required: staff/admin accounts are rejected, their mobile session is revoked
when reachable, and the device token is cleared. The same check
applies to saved sessions. This app check does not replace backend authorization.
Login uses email and password; terminal IDs, public signup, email recovery, and
“remember me” are not supported by the backend. Temporary passwords must be changed
at first login.
Sessions are stored securely and checked with `/api/v1/auth/me` when the app starts.
Expired/revoked sessions require signing in again.

For a standard Android emulator, use the host alias `10.0.2.2`:

```sh
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

For a physical phone, use your backend computer's reachable LAN IP, not `localhost`
or `10.0.2.2`, and ensure the backend listens on the network interface:

```sh
flutter run --dart-define=API_BASE_URL=http://192.168.1.100:8000/api/v1
```

`API_BASE_URL` includes `/api/v1`, matching `ApiConfig`. Rebuild/relaunch after
changing it. Debug/profile builds allow HTTP for local development; release builds
should use an HTTPS API URL. Ask the backend owner to apply its existing database
migrations before testing shared driver accounts. No backend changes are needed
for this mobile integration.

## Fleet map sharing

The **Journeys** tab shows exact pickup and delivery pins, addresses, and entrance
instructions before departure. **Navigate to pickup/delivery** opens the saved
coordinates in Google Maps or a browser; **View stops on offline map** shows both
pins on the installed Pakistan map. An assignment fetched while signed in can
be read during a connection loss; dispatch changes may not be reflected until
you refresh online. Starting and completing still require a server connection.

Open the **Journeys** tab after dispatch assigns a journey. Tap **Start journey**
to activate it and automatically share phone GPS; there is no separate map
button. Tap **Confirm delivery** to end the journey and stop sharing. Pull down
to refresh if the assignment is not listed yet. If dispatch started the journey,
or the app was fully closed and reopened mid-trip, tap **Resume location sharing**.

Sharing works across screens while Android keeps the app in the foreground.
It pauses when the app is backgrounded, and resumes after the server confirms
the same ongoing journey. The app sends new fixes roughly every ten seconds
when available; raw GNSS measurements are not required. The separate GNSS
research screen remains available for manual collection.

Checks: `flutter analyze` and `flutter test`.

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
