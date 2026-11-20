# Release keystore

`flutter build apk --release` and `flutter build appbundle` require `android/key.properties` (gitignored). If that file is missing, the release task stops with an error instead of signing the store build with the debug key.

Demo and local installs keep working on the debug key:

```bash
flutter run
flutter build apk --debug
```

Create a keystore once and keep it outside the repo:

```bash
keytool -genkey -v -keystore ~/voya-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias voya
```

Copy `android/key.properties.example` to `android/key.properties` and set `storeFile` to the keystore path. Do not commit the keystore or `key.properties`.
