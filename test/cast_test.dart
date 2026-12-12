import 'dart:async';
import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:eira_dart/src/bindings.dart' as native;

import 'package:eira_dart/eira_dart.dart';
import 'package:test/test.dart';

void main() {
  test('eira_new creates a runnable runtime', () {
    using((arena) {
      final rt = native.eiraNew('chant 1;'.toNativeUtf8(allocator: arena));
      expect(rt, isNot(nullptr));
      try {
        expect(native.eiraStart(rt), 0);
      } finally {
        native.eiraFree(rt);
      }
    });
  });

  test('loads a provider with a host-supplied SDK scroll', () {
    final rt = Eira.load(
      'tether provins.math; spell answer():: Num { release double(21); }',
      modules: {'provins.math': 'forge ethereal spell double(n: Num):: Num;'},
    );
    addTearDown(rt.dispose);
    rt.registerSync('provins.math.double', (args) => (args.single as double) * 2);
    rt.start();
    expect(rt.cast('answer'), 42.0);
  });

  test('missing SDK scrolls report a compiler diagnostic', () {
    expect(() => Eira.load('tether provins.math;'), throwsFormatException);
  });

  test('sync callbacks reply with values and propagate errors', () {
    final rt = EiraRuntime.load('''
      ethereal spell host(n: Num):: Num;
      spell invoke(n: Num):: Num { release host(n); }
    ''');
    addTearDown(rt.dispose);
    rt.registerSync('host', (args) => (args.single as double) * 2);
    rt.start();
    expect(rt.cast('invoke', [21]), 42.0);
    rt.registerSync('host', (_) => throw StateError('host failed'));
    expect(
      () => rt.cast('invoke', [1]),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'diagnostic',
          contains('host failed'),
        ),
      ),
    );
    rt.registerSync('host', (_) {
      rt.dispose();
      return 0;
    });
    expect(() => rt.cast('invoke', [1]), throwsStateError);
    rt.registerSync('host', (_) => 3);
    expect(rt.cast('invoke', [1]), 3.0);
  });

  const source = '''
    ethereal spell fetch(n: Num):: Promise<Num>;
    spell double(n: Num):: Num { release n * 2; }
    long spell page(n: Num):: Num { release bide fetch(n); }
  ''';

  test('sync preflight and independent deferred and manual casts', () async {
    final rt = EiraRuntime.load(source);
    addTearDown(rt.dispose);
    final requests = <double, Completer<double>>{};
    rt.registerDeferred('fetch', (args) {
      final key = args.single as double;
      if (requests.containsKey(key)) throw StateError('Duplicate fetch');
      return (requests[key] = Completer<double>()).future;
    });
    rt.start();
    expect(() => rt.cast('page', [1]), throwsStateError);
    final first = rt.castAsync('page', [1]);
    final second = rt.castAsync('page', [2]);
    final manual = rt.beginCast('double', [4]);
    expect(rt.cast('double', [21]), 42.0);
    expect(rt.pollCast(manual).value, 8.0);
    expect(await rt.castAsync('double', [2]), 4.0);
    await Future<void>.delayed(Duration.zero);
    expect(requests.keys, unorderedEquals([1, 2]));
    final failure = expectLater(
      second,
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('offline'),
        ),
      ),
    );
    requests[2]!.completeError(StateError('offline'));
    await failure;
    requests[1]!.complete(9);
    expect(await first, 9.0);
  });

  test('dispose rejects pending casts and ignores a late response', () async {
    final rt = EiraRuntime.load(source);
    addTearDown(rt.dispose);
    final reply = Completer<double>();
    final started = Completer<void>();
    rt.registerDeferred('fetch', (_) {
      started.complete();
      return reply.future;
    });
    rt.start();
    final failure = expectLater(rt.castAsync('page', [7]), throwsStateError);
    await started.future;
    rt.dispose();
    reply.complete(10);
    await failure;
    await Future<void>.delayed(Duration.zero);
  });
}
