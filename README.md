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

## Additional information

Eira language and runtime from [GitHub Repo](https://github.com/frostnova721/eira-lang)
