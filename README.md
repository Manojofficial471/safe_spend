<div align="center">

# KaasuWise · காசுவைஸ்

**Know what's safe to spend today.**<br>
A private money tracker for Android and iOS, built with Flutter.

![Flutter](https://img.shields.io/badge/Flutter-3.41-02569B?logo=flutter&logoColor=white)
![Platforms](https://img.shields.io/badge/Android%20%7C%20iOS-13B9FD)
![Storage](https://img.shields.io/badge/data-stays%20on%20your%20phone-black)

<img src="docs/screenshots.png" alt="KaasuWise home, stats, savings jars and credit cards screens, shown with demo data" width="100%">

</div>

KaasuWise turns your monthly budget into one number: what you can safely spend today. Spend less and tomorrow's limit grows. Your money data is stored on your phone and never leaves it, with no account to create.

## Download

**Android 7 or newer:** [download KaasuWise.apk](https://github.com/Manojofficial471/safe_spend/releases/latest/download/KaasuWise.apk) and open it to install. Android may ask you to allow apps from your browser first. From version 1.0.1 the app tells you when a new version is out and can download it for you. That is the only thing it uses the internet for.

## Every rupee has an animation

Saving an entry plays one of six animations you can choose from, including a coin jar, a receipt printer and a card tap. They're drawn in Flutter with custom painters, with no image or video files.

<div align="center">
<img src="docs/animations.gif" alt="Coins dropping into a jar, a receipt printing, and a card tapping a payment terminal" width="820">
</div>

## Features

**Log spending fast**
- Scan any UPI QR code, pay in your UPI app, and log it when you come back
- Save repeat spends like "Tea ₹20" in one tap, learned from your history
- Add a spend from the home screen widget, a long press on the app icon, or by shaking your phone

**Stay on budget**
- A daily limit that rolls over as you spend more or less
- Prices shown as hours of work
- A 48-hour wait list for impulse buys, and a "worth it?" check afterwards
- Savings jars for your goals

**Never miss a due date**
- Bills, EMIs and autopay, with reminders
- Credit card billing cycles, dues and interest estimates

**Share and settle**
- Split a bill by QR code, with no internet needed
- Track who owes whom (udhaar)
- Separate budgets for occasions like weddings and trips

**Keep your data**
- Export and restore a backup file whenever you like

## Built with

| Area | Tools |
|---|---|
| State and navigation | GetX |
| Storage | SQLite (`sqflite`) |
| Charts and motion | `fl_chart`, `flutter_animate`, custom painters |
| UPI and QR codes | `mobile_scanner`, `qr_flutter`, `url_launcher` |
| Reminders | `flutter_local_notifications` |
| Home screen widgets | `home_widget`, SwiftUI on iOS, Kotlin on Android |

## Run it

```bash
git clone https://github.com/Manojofficial471/safe_spend.git
cd safe_spend
flutter pub get
flutter run
```

To run the tests, use `flutter test`.

## Build a release

| Build | Command | Internet permission |
|---|---|---|
| GitHub (updates itself) | `tool/build.sh github` | Yes, only to check for and download updates |
| Play Store | `tool/build.sh play` | No |

Before each release, raise both numbers in `version:` in `pubspec.yaml` (like `1.0.2+3`). Tag the GitHub release `v1.0.2` and name its file `KaasuWise.apk`, or the app won't find it.

## Project structure

```
lib/
├── controllers/   app state and budget calculations
├── core/          theme, animations, reminders, UPI, widgets
├── data/          models and the SQLite database
└── screens/       home, stats, jars, tools and onboarding
```

---

Made by [Manoj](https://github.com/Manojofficial471)
