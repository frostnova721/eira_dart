import 'package:eira_dart/eira_dart.dart';

Future<void> main() async {
  final runtime = Eira.load('''
    ethereal spell fetchPrice(id: Num):: Promise<Num>;
    long spell subtotal(id: Num, quantity: Num):: Num {
      release (bide fetchPrice(id)) * quantity;
    }
  ''');

  try {
    // Simulate a price lookup without requiring a network connection.
    runtime.registerDeferred('fetchPrice', (args) async {
      const prices = {1: 12.5, 2: 8.0};
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return prices[args.single] ?? (throw StateError('Unknown product'));
    });
    runtime.start();

    // Wait for the Dart callback and the rest of the Eira spell to finish.
    print(await runtime.castAsync('subtotal', [1, 3])); // 37.5
  } finally {
    runtime.dispose();
  }
}
