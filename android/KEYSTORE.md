# Release keystore

Release builds read `android/key.properties` (gitignored). If that file is missing, the release build is signed with the debug key so CI and local checks can still produce an APK.

Create a keystore once and keep it outside the repo:

```bash
keytool -genkey -v -keystore ~/voya-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias voya
```

Copy `android/key.properties.example` to `android/key.properties` and set `storeFile` to the keystore path. Do not commit the keystore or `key.properties`.
