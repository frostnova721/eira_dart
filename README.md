# eira_dart

Run [Eira](https://github.com/frostnova721/eira-lang) scripts in Dart, call
Eira functions (spells), and let scripts call back into Dart.

## Installation

Use Dart 3.13.1 or later in the Dart 3 series.

```sh
dart pub add eira_dart
```

## Run a script

```dart
import 'package:eira_dart/eira_dart.dart';

void main() {
  final runtime = Eira.load('chant "hello";');
  try {
    runtime.start();
  } finally {
    runtime.dispose();
  }
}
```

`Eira.load` compiles the script and throws a `FormatException` on a compile
error. To provide imported modules, pass a `modules` map keyed by the full
name used in each Eira `tether` statement.

> [!NOTE]
> Eira is a language under active development.
> Expect missing features, occasional bugs and breaking changes!

## Call spells and register Dart callbacks

Register callbacks before `start()`. Use `cast` for ordinary spells and
`castAsync` for long spells (async functions) that can wait for a Dart future.

```dart
import 'package:eira_dart/eira_dart.dart';

Future<void> main() async {
  final runtime = Eira.load('''
    ethereal spell triple(n: Num):: Num;
    ethereal spell fetch(n: Num):: Promise<Num>;
    spell scale(n: Num):: Num { release triple(n); }
    long spell page(n: Num):: Num { release bide fetch(n); }
  ''');
  try {
    runtime.registerSync('triple', (args) => (args.single as double) * 3);
    runtime.registerDeferred('fetch', (args) async => args.single);
    runtime.start();

    print(runtime.cast('scale', [3])); // 9.0
    print(await runtime.castAsync('page', [42])); // 42.0
  } finally {
    runtime.dispose();
  }
}
```

Eira numbers arrive in Dart as `double` values. A synchronous callback cannot
re-enter or dispose its own runtime. Await outstanding calls before disposal
because disposing the runtime fails pending casts with a `StateError`.

## Runnable examples

From the repository root, run `dart pub get` and then choose an example.

| Example | Command |
| --- | --- |
| [Run a script and calculate an area](example/eira_dart_example.dart) | `dart run example/eira_dart_example.dart` |
| [Supply a module with a synchronous Dart callback](example/modules.dart) | `dart run example/modules.dart` |
| [Wait for an asynchronous price lookup](example/async_callback.dart) | `dart run example/async_callback.dart` |
| [Queue two calls with beginCast, resume, and pollCast](example/manual_cast.dart) | `dart run example/manual_cast.dart` |

## Native libraries

On the first build for a target, the build hook downloads the matching binary
from the GitHub release pinned in the [release manifest](hook/eira_release.json).
It verifies the binary's SHA-256 digest and bundles it with the application.

| Platform | Architecture | Local override key |
| --- | --- | --- |
| Windows | x64 | `local_dll` |
| Linux (glibc) | x64 | `local_linux_x64_so` |
| Linux (glibc) | ARM64 | `local_linux_arm64_so` |
| Android | armeabi-v7a | `local_android_arm_so` |
| Android | arm64-v8a | `local_android_arm64_so` |
| Android | x86_64 | `local_android_x64_so` |

Linux musl, macOS, iOS, and web builds are unsupported at the moment.

To use a local library instead of downloading one, set the matching key in
your application's `pubspec.yaml`. For example, on Linux x64 use the following
configuration. Local overrides bypass the download and checksum verification.

```yaml
hooks:
  user_defines:
    eira_dart:
      local_linux_x64_so: native/linux-x64/libeira_ffi.so
```

## License

Both [eira_dart](LICENSE) and the [current Eira runtime](https://github.com/frostnova721/eira-lang/blob/master/LICENSE)
use the MIT License.
