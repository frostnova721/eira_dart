import 'package:eira_dart/eira_dart.dart';

void main() {
  // You can declare the modules with their name and eira code!
  final runtime = Eira.load(
    '''
    tether example.math;
    spell answer():: Num { release double(21); }
    ''',
    modules: {'example.math': 'forge ethereal spell double(n: Num):: Num;'},
  );

  try {
    // Dart uses the full module name. The script can call "double" directly.
    runtime.registerSync('example.math.double', (args) {
      return (args.single as double) * 2;
    });
    runtime.start();
    print(runtime.cast('answer')); // 42.0
  } finally {
    runtime.dispose();
  }
}
