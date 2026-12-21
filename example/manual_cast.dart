import 'package:eira_dart/eira_dart.dart';

void main() {
  /// This example shows how to call the functions in eira manually
  /// You can use .cast() in normal cases, this example is for advanced usecases! 
  final runtime = Eira.load('spell double(n: Num):: Num { release n * 2; }');
  try {
    runtime.start();
    // Queue two independent calls before advancing the runtime.
    final first = runtime.beginCast('double', [21]);
    final second = runtime.beginCast('double', [5]);
    runtime.resume();

    for (final handle in [first, second]) {
      final result = runtime.pollCast(handle);
      // These ordinary spells have no deferred work to wait for.
      if (result.status != EiraStatus.done) {
        throw StateError('Cast $handle unexpectedly suspended');
      }
      print(result.value); // prints 42.0, then 10.0
    }
  } finally {
    runtime.dispose();
  }
}
