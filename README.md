# Film Stock

Film Stock is a Flutter app for previewing and exporting photos with film-stock looks. It loads a bundled catalog of HALD LUT images, applies them with a Flutter fragment shader, and lets users select or share an image into the app.

## Requirements

- Flutter SDK with Dart 3.7.2 or newer, as specified in `pubspec.yaml`.
- Android Studio and the Android SDK for Android builds.
- macOS with Xcode for iOS builds.
- A device or emulator with GPU support for testing the shader-based filters.

There is no backend or API key to configure.

## Setup and run

1. Install Flutter and the native toolchain for your target platform.
2. From the project root, fetch the Dart and Flutter dependencies:

   ```sh
   flutter pub get
   ```

3. Add the required LUT files described below.
4. Start an emulator or connect a device, then run:

   ```sh
   flutter run
   ```

To build a release, use the relevant `flutter build` target after completing the platform-specific signing setup.

## Required project files and assets

- `assets/json/metadata.json` is the film-stock catalog. Each record points to a LUT image by its relative asset path.
- `assets/hald_clut/` must contain all **293 PNG LUT files** referenced by `metadata.json`, preserving their paths and names (including the `bw/` and `color/` brand subfolders). The shader expects 512 × 512 HALD LUT images. **These files are not included in the current checkout**: the directory is excluded by `.gitignore`. Obtain and add the files before running or building the app; otherwise the catalog's filters cannot load.
- `shaders/hald_lookup.frag` is the filter shader and is registered as an asset in `pubspec.yaml`.
- `pubspec.yaml` declares the dependencies, shader, and asset directories; `pubspec.lock` records resolved dependency versions.
- `assets/images/noir-pic-logo.png` is used if regenerating launcher icons. Existing platform icons are already present, so this source image is not needed just to run the app.

When adding or changing catalog entries, keep each `path` in `metadata.json` aligned with an existing LUT file and ensure its directory is declared under `flutter.assets` in `pubspec.yaml`.

## Platform setup

- **Android:** Image sharing is registered in `android/app/src/main/AndroidManifest.xml`. Debug builds do not need signing files. For a signed release, prepare a private keystore and `android/key.properties` with `keyAlias`, `keyPassword`, `storeFile`, and `storePassword` matching `android/app/build.gradle.kts`. Keep the keystore and properties file out of source control; `key.properties` is ignored by Git.
- **iOS:** Install Xcode and configure the app's signing team and provisioning profile in Xcode before creating a device or store release.

The app's image picker, image export, and share-receiving behavior use the Flutter plugins declared in `pubspec.yaml`; check each plugin's platform support when targeting desktop or web.
