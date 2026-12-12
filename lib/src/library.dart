import "package:eira_dart/src/runtime.dart";

final class Eira {
  /// Loads a provider with optional SDK sources such as `provins.network`.
  static EiraRuntime load(
    String source, {
    Map<String, String> modules = const {},
  }) => EiraRuntime.load(source, modules: modules);
}