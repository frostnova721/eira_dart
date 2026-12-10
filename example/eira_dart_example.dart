import 'package:eira_dart/eira_dart.dart';

void main() {
  final runtime = Eira.load(
    '''
    ethereal spell hostTriple(n: Num):: Num;
    spell triple(n: Num):: Num { release hostTriple(n); }
    spell double(n: Num):: Num { release n * 2; }
    ''',
  );

  runtime.registerSync("hostTriple", (args) {
    return (args.single as double) * 3;
  });

  try {
    runtime.start();
    final handle = runtime.beginCast('double', [21]);
    runtime.resume();

    final result = runtime.pollCast(handle);
    if (result.status != EiraStatus.done || result.value != 42.0) {
      throw StateError('Unexpected cast result: $result');
    }
    print('Dart got ${result.value} from Eira');

    final tripled = runtime.cast("triple", [3]);
    print("Dart got triple: $tripled");
  } finally {
    runtime.dispose();
  }
}