import 'package:eira_dart/eira_dart.dart';

void main() {
  final runtime = Eira.load('''
    chant "Hello from Eira!";
    spell area(width: Num, height: Num):: Num { release width * height; }
  ''');

  try {
    runtime.start();
    print(runtime.cast('area', [6, 7])); // answer will be 42.0
  } finally {
    runtime.dispose();
  }
}
