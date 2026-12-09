# Expense Tracker

A Flutter mobile app for tracking expenses and income. Fully offline: all data and photos stay on the phone.

## Features

- **Quick add**: built-in calculator keypad, most-used categories first, Today/Yesterday chips, "Save & new" for entering several in a row, one-tap category shortcuts on the home screen.
- **Expenses, income and transfers** between accounts (including credit card bill payments).
- **Accounts**: bank, cash, wallet/UPI, savings, investment, loan and credit cards (limit, utilisation, statement and due day). Net worth on the Accounts tab.
- **Categories**: 29 defaults; add, rename, recolour, change icon, reorder, hide or delete.
- **Recurring transactions**: daily/weekly/monthly/yearly (every N), optional end date; due entries are added automatically when the app opens.
- **Receipt photos** from camera or gallery, stored privately in the app; tap to view full screen with pinch zoom.
- **Insights**: interactive spending/income donut by category, 6-month income vs expense chart, daily average.
- Search and filter transactions, swipe to delete with undo, light/dark theme, accent colour and currency symbol.

Data is saved as JSON in the app's private documents folder (`expense_data.json`, with a `.bak` copy).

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
