# FreshHearth app (Android + iPhone)

The app opens **https://freshhearth.ie**, so every website update (pushed to `main`) shows in the app straight away. No new app build is needed for menu, price or design changes.

## Android
GitHub builds it automatically (`.github/workflows/android-app.yml`) whenever the `app` branch changes, or when you press **Run workflow** in the Actions tab.
Each build creates a **Release** on GitHub with:
- `FreshHearth.apk`: install it on any Android phone, or send it to customers
- `FreshHearth-play.aab`: the file for the Google Play Store (signed once the Play signing key is added as repository secrets)

## iPhone
The iPhone project is created with `npx cap add ios`. Building for the App Store needs an Apple Developer account (€99 a year) and a Mac (or the macOS GitHub runner with Apple certificates).
