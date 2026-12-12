import "dart:ffi";

import "package:ffi/ffi.dart";

final class NativeRuntime extends Opaque {}

final class NativeReply extends Opaque {}

final class NativeModule extends Struct {
  external Pointer<Utf8> name;
  external Pointer<Utf8> source;
}

const _asset = "package:eira_dart/src/bindings.dart";

@Native<Pointer<NativeRuntime> Function(Pointer<Utf8>)>(
  symbol: 'eira_new',
  assetId: _asset,
)
external Pointer<NativeRuntime> eiraNew(Pointer<Utf8> source);

typedef SyncCallback = Void Function(
  Uint64,
  Pointer<NativeReply>,
  Pointer<Uint8>,
  Size,
);

@Native<
  Int Function(
    Pointer<NativeRuntime>,
    Pointer<Utf8>,
    Uint64,
    Pointer<NativeFunction<SyncCallback>>,
  )
>(symbol: 'eira_register_sync', assetId: _asset)
external int eiraRegisterSync(
  Pointer<NativeRuntime> rt,
  Pointer<Utf8> name,
  int tag,
  Pointer<NativeFunction<SyncCallback>> callback,
);

@Native<Void Function(Pointer<NativeReply>, Bool, Pointer<Uint8>, Size)>(
  symbol: 'eira_reply',
  assetId: _asset,
)
external void eiraReply(
  Pointer<NativeReply> reply,
  bool ok,
  Pointer<Uint8> bytes,
  int len,
);

@Native<
  Pointer<NativeRuntime> Function(
    Pointer<Utf8>,
    Pointer<NativeModule>,
    Size,
    Pointer<Pointer<Utf8>>,
  )
>(symbol: "eira_load", assetId: _asset)
external Pointer<NativeRuntime> eiraLoad(
  Pointer<Utf8> source,
  Pointer<NativeModule> modules,
  int moduleCount,
  Pointer<Pointer<Utf8>> outError,
);

@Native<Void Function(Pointer<NativeRuntime>)>(
  symbol: "eira_free",
  assetId: _asset,
)
external void eiraFree(Pointer<NativeRuntime> runtime);

@Native<Void Function(Pointer<Utf8>)>(
  symbol: "eira_free_error",
  assetId: _asset,
)
external void eiraFreeError(Pointer<Utf8> error);

@Native<Int Function(Pointer<NativeRuntime>)>(
  symbol: "eira_start",
  assetId: _asset,
)
external int eiraStart(Pointer<NativeRuntime> runtime);

@Native<Int Function(Pointer<NativeRuntime>)>(
  symbol: "eira_resume",
  assetId: _asset,
)
external int eiraResume(Pointer<NativeRuntime> runtime);

@Native<Pointer<Utf8> Function(Pointer<NativeRuntime>)>(
  symbol: "eira_get_error",
  assetId: _asset,
)
external Pointer<Utf8> eiraGetError(Pointer<NativeRuntime> runtime);

@Native<
  Int Function(
    Pointer<NativeRuntime>,
    Pointer<Utf8>,
    Pointer<Uint8>,
    Size,
    Pointer<Uint64>,
  )
>(symbol: "eira_cast", assetId: _asset)
external int eiraCast(
  Pointer<NativeRuntime> runtime,
  Pointer<Utf8> name,
  Pointer<Uint8> args,
  int argsLen,
  Pointer<Uint64> outHandle,
);

@Native<
  Int Function(
    Pointer<NativeRuntime>,
    Uint64,
    Pointer<Pointer<Uint8>>,
    Pointer<Size> outLen,
  )
>(symbol: "eira_result", assetId: _asset)
external int eiraResult(
  Pointer<NativeRuntime> runtime,
  int handle,
  Pointer<Pointer<Uint8>> outBytes,
  Pointer<Size> outLen,
);

@Native<
  Int Function(Pointer<NativeRuntime>, Pointer<Utf8>, Size, Pointer<Bool>)
>(symbol: 'eira_is_long', assetId: _asset)
external int eiraIsLong(
  Pointer<NativeRuntime> rt,
  Pointer<Utf8> name,
  int count,
  Pointer<Bool> out,
);

typedef DeferredCallback = Void Function(Uint64, Uint64, Pointer<Uint8>, Size);

@Native<
  Int Function(
    Pointer<NativeRuntime>,
    Pointer<Utf8>,
    Uint64,
    Pointer<NativeFunction<DeferredCallback>>,
  )
>(symbol: 'eira_register_deferred', assetId: _asset)
external int eiraRegisterDeferred(
  Pointer<NativeRuntime> rt,
  Pointer<Utf8> name,
  int tag,
  Pointer<NativeFunction<DeferredCallback>> callback,
);

@Native<
  Void Function(Pointer<NativeRuntime>, Uint64, Bool, Pointer<Uint8>, Size)
>(symbol: 'eira_complete', assetId: _asset)
external void eiraComplete(
  Pointer<NativeRuntime> rt,
  int ticket,
  bool ok,
  Pointer<Uint8> bytes,
  int len,
);
