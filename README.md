# SuRoom

A CS310 project that helps students find empty rooms at Sabancı University.

## Versions

- Flutter 3.47.5 (stable channel)
- Dart 3.13.4

Check your version with:

```
flutter --version
```

## Setup

1. Clone the repository:

```
git clone https://github.com/haneskicioglu/SuRoom.git
cd SuRoom
```

2. Install dependencies:

```
flutter pub get
```

## Run on Android Emulator

1. List the available emulators:

```
flutter emulators
```

The output shows one line per emulator. The first column is the emulator ID, for example:

```
Medium_Phone_API_36 • Medium Phone API 36 • Google • android
```

2. Start an emulator using its ID from that output:

```
flutter emulators --launch Medium_Phone_API_36
```

If no emulators are listed, create a virtual device in Android Studio (Device Manager) first.

3. Check that the emulator is detected, then run the app:

```
flutter devices
flutter run
```

## Run on iOS Simulator (macOS only)

1. Open the simulator and check that it is detected:

```
open -a Simulator
flutter devices
```

2. Run the app:

```
flutter run
```

If more than one device is connected, choose one with `flutter run -d <device_id>`.

## Data Source Setup

No setup is required. The app uses two hosted services:

- **SuRoom backend API** at `https://suroom.youcantdrop.com/api`. It provides room search, room details, schedules, campus events, and room claims. The backend is already deployed; its source code is in the `backend/` folder for reference.
- **Firebase Authentication** for sign-in. The Firebase configuration files are included in the repository (`lib/firebase_options.dart`, `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`).

An internet connection is required.

## Accounts

- Registration is limited to Sabancı University student email addresses.
- Claiming a room requires a verified email address.



# Team Collaborators:

Duru Halıcı - [dru211](https://github.com/dru211)

Han Eskicioğlu - [haneskicioglu](https://github.com/haneskicioglu) / [LastPotatos](https://github.com/LastPotatos)

Hüseyin Efe Çağlar - [YouTube-101](https://github.com/YouTube-101)

Yağız Toprak - [topraksSu](https://github.com/topraksSu)

