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

## Linux

The native release workflow builds glibc libraries for Linux x64 and ARM64.
The Dart hook selects the matching library, verifies its SHA-256 digest and
bundles it as `libeira_ffi.so`. Linux downloads require a manifest that includes
the Linux assets (starting with native-v0.1.2). Musl builds are not provided.

To use a local build, configure the matching path in the application's
`pubspec.yaml`. Only the entry for the target architecture is needed.

```yaml
hooks:
  user_defines:
    eira_dart:
      local_linux_x64_so: native/linux-x64/libeira_ffi.so
      local_linux_arm64_so: native/linux-arm64/libeira_ffi.so
```

## Additional information

Eira language and runtime from [GitHub Repo](https://github.com/frostnova721/eira-lang)
