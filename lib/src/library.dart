import "package:eira_dart/src/runtime.dart";

/// Entry point for loading Eira scripts.
final class Eira {
  /// Loads a provider with optional SDK sources such as `example.network`.
  static EiraRuntime load(String source, {Map<String, String> modules = const {}}) =>
      EiraRuntime.load(source, modules: modules);
}
