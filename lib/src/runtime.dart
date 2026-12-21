import 'dart:async';
import 'dart:convert';
import "dart:ffi";

import "package:eira_dart/src/codec.dart";
import "package:ffi/ffi.dart";

import "bindings.dart" as native;

/// Whether a runtime operation has finished or is waiting for more work.
enum EiraStatus {
  /// The operation completed.
  done,

  /// Call [EiraRuntime.resume] after pending work completes.
  waiting,
}

/// A native Eira runtime. Call [dispose] when finished with it.
final class EiraRuntime {
  Pointer<native.NativeRuntime> _handle;
  EiraRuntime._(this._handle);
  final _pending = <int, Completer<Object?>>{};
  final _closeCallbacks = <String, void Function()>{};
  bool _inSyncCallback = false;

  /// Compiles [source] with optional SDK scrolls keyed by full tether name.
  factory EiraRuntime.load(String source, {Map<String, String> modules = const {}}) {
    if (source.contains("\u0000")) {
      throw ArgumentError('Eira source contains a NUL character.');
    }

    return using((arena) {
      final sourcePtr = source.toNativeUtf8(allocator: arena);
      final errorSlot = arena<Pointer<Utf8>>();
      final moduleCount = modules.length;
      final moduleArray = moduleCount == 0
          ? nullptr.cast<native.NativeModule>()
          : arena<native.NativeModule>(moduleCount);

      var index = 0;
      for (final module in modules.entries) {
        if (module.key.isEmpty || module.key.contains('\u0000')) {
          throw ArgumentError('Eira module names must be nonempty and contain no NUL.');
        }
        if (module.value.contains('\u0000')) {
          throw ArgumentError('Eira module "${module.key}" contains a NUL character.');
        }
        moduleArray[index]
          ..name = module.key.toNativeUtf8(allocator: arena)
          ..source = module.value.toNativeUtf8(allocator: arena);
        index++;
      }

      try {
        final handle = native.eiraLoad(sourcePtr, moduleArray, moduleCount, errorSlot);
        if (handle == nullptr) {
          final error = errorSlot.value;
          throw FormatException(error == nullptr ? "Could not load Eira source." : error.toDartString());
        }

        return EiraRuntime._(handle);
      } finally {
        if (errorSlot.value != nullptr) native.eiraFreeError(errorSlot.value);
      }
    });
  }

  Pointer<native.NativeRuntime> get _liveHandle {
    if (_inSyncCallback) {
      throw StateError('Cannot re-enter this Eira runtime during a sync callback.');
    }
    if (_handle == nullptr) {
      throw StateError("This EiraRuntime has already been disposed!");
    }
    return _handle;
  }

  /// Runs the loaded script after host callbacks have been registered.
  EiraStatus start() => _readStatus(native.eiraStart(_liveHandle));

  /// Advances the runtime and resolves any completed [castAsync] calls.
  EiraStatus resume() {
    final rt = _liveHandle;
    try {
      final status = _readStatus(native.eiraResume(rt));
      for (final id in _pending.keys.toList()) {
        final completer = _pending[id]!;
        try {
          final result = pollCast(id);
          if (result.status == EiraStatus.waiting) continue;
          _pending.remove(id);
          completer.complete(result.value);
        } catch (error, stack) {
          _pending.remove(id);
          completer.completeError(error, stack);
        }
      }
      return status;
    } catch (error, stack) {
      _failPending(error, stack);
      rethrow;
    }
  }

  void _failPending(Object error, StackTrace stack) {
    for (final completer in _pending.values) {
      completer.completeError(error, stack);
    }
    _pending.clear();
  }

  /// Runs an ordinary spell to completion. Long spells require castAsync.
  Object? cast(String name, [List<Object?> args = const []]) {
    _checkName(name);
    final isLong = using((arena) {
      final out = arena<Bool>();
      _readStatus(native.eiraIsLong(_liveHandle, name.toNativeUtf8(allocator: arena), args.length, out));
      return out.value;
    });
    if (isLong) throw StateError("'$name' is a long spell. Use castAsync().");
    final id = beginCast(name, args);
    resume();
    final result = pollCast(id);
    if (result.status != EiraStatus.done) {
      throw StateError("Ordinary spell '$name' suspended.");
    }
    return result.value;
  }

  /// Completes with this cast's result, including after deferred host work.
  Future<Object?> castAsync(String name, [List<Object?> args = const []]) async {
    final id = beginCast(name, args);
    final completer = _pending[id] = Completer<Object?>();
    try {
      resume();
    } catch (_) {
      // resume has delivered the scheduler failure to all managed futures.
    }
    return completer.future;
  }

  void _checkName(String name) {
    if (name.contains('\u0000')) {
      throw ArgumentError.value(name, 'name', 'Contains a NUL character');
    }
  }

  /// Registers a host spell that returns its value while the VM is executing.
  void registerSync(String name, Object? Function(List<Object?>) handler) {
    final rt = _liveHandle;
    _checkName(name);
    final callback = NativeCallable<native.SyncCallback>.isolateLocal((
      int tag,
      Pointer<native.NativeReply> reply,
      Pointer<Uint8> bytes,
      int len,
    ) {
      _inSyncCallback = true;
      try {
        late List<int> payload;
        var ok = true;
        try {
          final args = EiraCodec.decode(bytes.asTypedList(len)) as List<Object?>;
          payload = EiraCodec.encode(handler(args));
        } catch (error) {
          ok = false;
          try {
            payload = utf8.encode(error.toString());
          } catch (_) {
            payload = utf8.encode('Dart sync callback failed.');
          }
        }
        using((arena) {
          final ptr = arena<Uint8>(payload.isEmpty ? 1 : payload.length);
          ptr.asTypedList(payload.length).setAll(0, payload);
          native.eiraReply(reply, ok, ptr, payload.length);
        });
      } finally {
        _inSyncCallback = false;
      }
    });
    try {
      using(
        (arena) =>
            _readStatus(native.eiraRegisterSync(rt, name.toNativeUtf8(allocator: arena), 0, callback.nativeFunction)),
      );
    } catch (_) {
      callback.close();
      rethrow;
    }
    _closeCallbacks[name]?.call();
    _closeCallbacks[name] = callback.close;
  }

  /// Registers a Dart handler before module startup. Its result settles the native ticket.
  void registerDeferred(String name, FutureOr<Object?> Function(List<Object?>) handler) {
    final rt = _liveHandle;
    _checkName(name);
    final callback = NativeCallable<native.DeferredCallback>.isolateLocal((
      int tag,
      int ticket,
      Pointer<Uint8> bytes,
      int len,
    ) {
      // Rust owns the argument buffer only until this callback returns.
      // Finish decoding now, and invoke user code after Rust yields the VM.
      try {
        final args = EiraCodec.decode(bytes.asTypedList(len)) as List<Object?>;
        scheduleMicrotask(() async {
          if (_handle == nullptr) return;
          late List<int> payload;
          var ok = true;
          try {
            payload = EiraCodec.encode(await handler(args));
          } catch (error) {
            ok = false;
            payload = utf8.encode(error.toString());
          }
          _complete(ticket, ok, payload);
        });
      } catch (error) {
        scheduleMicrotask(() => _complete(ticket, false, utf8.encode(error.toString())));
      }
    });
    try {
      using(
        (arena) => _readStatus(
          native.eiraRegisterDeferred(rt, name.toNativeUtf8(allocator: arena), 0, callback.nativeFunction),
        ),
      );
    } catch (_) {
      callback.close();
      rethrow;
    }
    _closeCallbacks[name]?.call();
    _closeCallbacks[name] = callback.close;
  }

  void _complete(int ticket, bool ok, List<int> bytes) {
    if (_handle == nullptr) return;
    using((arena) {
      final ptr = arena<Uint8>(bytes.isEmpty ? 1 : bytes.length);
      ptr.asTypedList(bytes.length).setAll(0, bytes);
      native.eiraComplete(_handle, ticket, ok, ptr, bytes.length);
    });
    // Advanced callers drive their own casts when no convenience future is pending.
    if (_pending.isNotEmpty) {
      try {
        resume();
      } catch (_) {
        // resume already completed the affected futures with the error.
      }
    }
  }

  EiraStatus _readStatus(int statusCode) {
    switch (statusCode) {
      case 0:
        return EiraStatus.done;
      case 1:
        return EiraStatus.waiting;
      case 2:
        {
          final msg = native.eiraGetError(_handle).toDartString();
          throw StateError(msg);
        }
      default:
        throw StateError("Unknown Eira Status code: $statusCode");
    }
  }

  /// Starts a spell and returns a handle for [pollCast].
  int beginCast(String name, [List<Object?> args = const []]) {
    final runtime = _liveHandle;
    _checkName(name);

    final encoded = EiraCodec.encode(args);

    return using((arena) {
      final namePtr = name.toNativeUtf8(allocator: arena);
      final argsPtr = arena<Uint8>(encoded.length);
      argsPtr.asTypedList(encoded.length).setAll(0, encoded);

      final outHandle = arena<Uint64>();
      final status = native.eiraCast(runtime, namePtr, argsPtr, encoded.length, outHandle);
      _readStatus(status); // Throws with Eira's diagnostic on ERROR.
      return outHandle.value;
    });
  }

  /// Checks a manual cast after [resume]. The value is null while waiting.
  ({EiraStatus status, Object? value}) pollCast(int handle) {
    final runtime = _liveHandle;

    return using((arena) {
      final outBytes = arena<Pointer<Uint8>>();
      final outLen = arena<Size>();

      final status = _readStatus(native.eiraResult(runtime, handle, outBytes, outLen));

      if (status == EiraStatus.waiting) {
        return (status: status, value: null);
      }

      final bytes = outBytes.value.asTypedList(outLen.value);
      return (status: status, value: EiraCodec.decode(bytes));
    });
  }

  /// Frees native resources and fails pending casts. Safe to call repeatedly.
  void dispose() {
    if (_handle == nullptr) return;
    if (_inSyncCallback) {
      throw StateError('Cannot dispose this Eira runtime during a sync callback.');
    }
    _failPending(StateError('Eira runtime disposed'), StackTrace.current);
    native.eiraFree(_handle);
    _handle = nullptr;
    for (final close in _closeCallbacks.values) {
      close();
    }
    _closeCallbacks.clear();
  }
}
