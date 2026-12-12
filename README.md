# eira_dart

A package for running Eira code on dart.

## Features

- Runs eira code on dart!

## Getting started

- Add the dependency
- thats about it!

## Usage

- Import the dependency

```dart
import "package:eira_dart/eira_dart.dart";
```

- Execute a script like this

```dart
// Initiate the runtime with a eira code or script
EiraRuntime runtime = Eira.load('chant "hello"');

// start the VM
runtime.start();

// dispose for freeing the memory
runtime.dispose();
```

Thats about it, you've run an eira script!

## Updating the native Eira release

Set the full `eira-lang` commit SHA and a fresh `native-vX.Y.Z` tag in
`.github/eira-source.json`. Merge the change into the default branch, then run
**Build and release Eira native libraries** from that branch in GitHub Actions.
Enable **Allow GitHub Actions to create and approve pull requests** in the repository's Actions settings.

The workflow builds Windows x64 and Android ARM64 libraries from the pinned source,
runs the Dart tests on Windows, and publishes both assets and their SHA-256 manifest
to an `eira_dart` GitHub release. Merge the generated manifest PR before publishing the
Dart package. If PR creation fails after publication, open a PR from the generated
`release/` branch. Published tags are never overwritten.

The build hook verifies each download against `hook/eira_release.json`. Until the
first release is pinned, set `local_dll` or `local_android_arm64_so` under
`hooks.user_defines.eira_dart` in the consuming project's `pubspec.yaml`.

## Additional information

Eira language and runtime from [GitHub Repo](https://github.com/frostnova721/eira-lang)
