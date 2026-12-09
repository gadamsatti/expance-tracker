# Expense Tracker

A Flutter mobile app for tracking expenses.

## Download

Grab the latest Android APK from the [Releases page](../../releases/latest).
You may need to allow "Install unknown apps" on your phone.

## Releasing a new build

Push a version tag and GitHub Actions builds the APK and attaches it to a GitHub Release:

```sh
git tag v0.1.1
git push origin v0.1.1
```

Or run the **Build & Release APK** workflow manually from the Actions tab and enter a tag.

## Development

```sh
flutter pub get
flutter run
flutter test
```
