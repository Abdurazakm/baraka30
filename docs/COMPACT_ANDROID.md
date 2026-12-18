# Compact Android builds

Run from the repository root with the Flutter and Android toolchains configured.

```sh
flutter pub get
flutter build apk --flavor qa --release --dart-define=BARAKA_COMPACT=true --split-per-abi --split-debug-info=build/compact-symbols
```

Use the four signed files in `build/app/outputs/apk/qa/release`. Install one
APK per device. Use arm64-v8a on most phones, armeabi-v7a on 32-bit ARM,
and x86_64 on 64-bit Intel devices. The larger universal APK includes all
three. Keep the symbols with the build. The QA flavor uses a development
certificate and the Baraka Test app identity. Production publication remains
subject to the normal release checks. Omit the compact flag for the full build.

On Windows, verify the packages with the installed build tools.

```powershell
python tool/check_compact_apk.py "$env:LOCALAPPDATA\Android\Sdk\build-tools\36.1.0" build/app/outputs/apk/qa/release
```

The size check applies to each processor-specific APK in bytes. Installed
storage also includes unpacked libraries and any downloads.

## Maintaining downloads

The compact app reads a list of paths, lengths and SHA-256 digests from
`assets/data/downloads.json`. Each file is fetched from the public repository
at a fixed commit. Keep that commit accessible to previously installed apps.
To update a collection, publish the reviewed resources first, then update
`REVISION` in `tool/compact_assets.py` and run `python tool/compact_assets.py`
with the corresponding asset files checked out. The generator compares each
file with the committed Git blob. Check the file count in
`test/content_store_test.dart` when changing the collection.

Before distribution, test a fresh install offline, then connect and download
a collection. Pause it, leave the screen and resume from Offline downloads.
Restart offline and open the saved items. Test a full Azan after saving a
recording, and verify that a missing recording falls back to the chime.
Perform these checks on Android 8 and a recent Android device.
