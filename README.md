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

2. Start one (use an ID from the list above):

```
flutter emulators --launch <emulator_id>
```

If the list is empty, create a virtual device in Android Studio (Device Manager) first.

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

## Accounts

- Registration is limited to Sabancı University student email addresses.
- Claiming a room requires a verified email address.



# Team Collaborators:

Duru Halıcı - [dru211](https://github.com/dru211)

Han Eskicioğlu - [haneskicioglu](https://github.com/haneskicioglu) / [LastPotatos](https://github.com/LastPotatos)

Hüseyin Efe Çağlar - [YouTube-101](https://github.com/YouTube-101)

Yağız Toprak - [topraksSu](https://github.com/topraksSu)

