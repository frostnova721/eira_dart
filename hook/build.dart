import "dart:convert";
import "dart:io";

import "package:code_assets/code_assets.dart";
import "package:crypto/crypto.dart";
import "package:hooks/hooks.dart";

void main(List<String> args) async {
  await build(args, (inp, out) async {
    if (!inp.config.buildCodeAssets) return;

    final target = inp.config.code;

    final asset = switch ((target.targetOS, target.targetArchitecture)) {
      (OS.windows, Architecture.x64) => (
        folder: 'windows-x64',
        file: 'eira_ffi.dll',
        overrideKey: 'local_dll',
      ),
      (OS.linux, Architecture.x64) => (
        folder: 'linux-x64',
        file: 'libeira_ffi-linux-x86_64.so',
        overrideKey: 'local_linux_x64_so',
      ),
      (OS.linux, Architecture.arm64) => (
        folder: 'linux-arm64',
        file: 'libeira_ffi-linux-aarch64.so',
        overrideKey: 'local_linux_arm64_so',
      ),
      (OS.android, Architecture.arm) => (
        folder: 'android-arm',
        file: 'libeira_ffi-armeabi-v7a.so',
        overrideKey: 'local_android_arm_so',
      ),
      (OS.android, Architecture.x64) => (
        folder: 'android-x64',
        file: 'libeira_ffi-x86_64.so',
        overrideKey: 'local_android_x64_so',
      ),
      (OS.android, Architecture.arm64) => (
        folder: 'android-arm64',
        file: 'libeira_ffi-arm64-v8a.so',
        overrideKey: 'local_android_arm64_so',
      ),
      _ => throw UnsupportedError(
        'No Eira binary for ${target.targetOS}/${target.targetArchitecture}.',
      ),
    };

    final local = inp.userDefines.path(asset.overrideKey);
    final File library;
    if (local != null) {
      library = File.fromUri(local);
      out.dependencies.add(local);
    } else {
      final manifest = inp.packageRoot.resolve('hook/eira_release.json');
      out.dependencies.add(manifest);
      final pin = jsonDecode(await File.fromUri(manifest).readAsString());
      if (pin is! Map<String, dynamic>) {
        throw const FormatException('Invalid Eira release manifest.');
      }

      final releaseTag = pin['releaseTag'];
      if (releaseTag == null) {
        throw StateError(
          'No native release is pinned for this eira_load ABI. '
          'Set ${asset.overrideKey} to a rebuilt Eira library.',
        );
      }
      // The first release shipped only one Android ABI.
      final releaseFile =
          releaseTag == 'native-v0.1.0' && asset.folder == 'android-arm64'
          ? 'libeira_ffi.so'
          : asset.file;
      final hashes = pin['sha256'];
      final digest = hashes is Map<String, dynamic>
          ? hashes[releaseFile]
          : null;
      if (hashes is Map<String, dynamic> && !hashes.containsKey(releaseFile)) {
        throw UnsupportedError(
          '$releaseTag does not include ${asset.folder}. '
          'Use a newer native release or set ${asset.overrideKey}.',
        );
      }
      if (releaseTag is! String ||
          !RegExp(r'^native-v[0-9]+\.[0-9]+\.[0-9]+$').hasMatch(releaseTag) ||
          digest is! String ||
          !RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) {
        throw FormatException('Invalid Eira release pin for $releaseFile.');
      }

      // Release assets share a directory, but each ABI bundles the same SONAME.
      final filename =
          target.targetOS == OS.android || target.targetOS == OS.linux
          ? 'libeira_ffi.so'
          : asset.file;
      library = File.fromUri(
        inp.outputDirectory.resolve(
          '$releaseTag/${asset.folder}/$digest/$filename',
        ),
      );
      await fetchVerified(
        Uri.https(
          'github.com',
          '/frostnova721/eira_dart/releases/download/$releaseTag/$releaseFile',
        ),
        library,
        digest,
      );
    }

    out.assets.code.add(
      CodeAsset(
        package: inp.packageName,
        name: 'src/bindings.dart',
        file: library.uri,
        linkMode: DynamicLoadingBundled(),
      ),
    );
  });
}

Future<void> fetchVerified(Uri url, File file, String expectedSHA256) async {
  Future<String> hash(File file) async =>
      (await sha256.bind(file.openRead()).first).toString();

  if (await file.exists() && await hash(file) == expectedSHA256) {
    return;
  }

  await file.parent.create(recursive: true);

  final client = HttpClient();
  final partial = File("${file.path}.part");

  try {
    final req = await client.getUrl(url);
    final res = await req.close();

    if (res.statusCode != HttpStatus.ok) {
      throw HttpException(
        "Could not download eira libraries. Http request returned status code: ${res.statusCode}",
      );
    }

    await res.pipe(partial.openWrite());
    final actualHash = await hash(partial);

    if (actualHash != expectedSHA256) {
      throw StateError(
        "Eira checksums mismatch. Expected: $expectedSHA256, got $actualHash",
      );
    }

    await partial.rename(file.path);
  } finally {
    client.close(force: true);
    if (await partial.exists()) await partial.delete();
  }
}
