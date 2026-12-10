import "dart:io";

import "package:code_assets/code_assets.dart";
import "package:crypto/crypto.dart";
import "package:hooks/hooks.dart";

const releaseTag = "v0.1.0";
const windowsX64SHA = "5c9422873123bfaaa7a056a3c0ea55ac244f7f3f8f5394ab77cd7711878a8cc2";
const androidArm64SHA = '5727239a2f72d6eafede5a87e804ba16d91c2c9338689f8e7b6a7e9487c5fef3';

void main(List<String> args) async {
  await build(args, (inp, out) async {
    if (!inp.config.buildCodeAssets) return;

    final target = inp.config.code;

    final asset = switch ((target.targetOS, target.targetArchitecture)) {
      (OS.windows, Architecture.x64) => (
        folder: 'windows-x64',
        file: 'eira_ffi.dll',
        sha: windowsX64SHA,
        overrideKey: 'local_dll',
      ),
      (OS.android, Architecture.arm64) => (
        folder: 'android-arm64',
        file: 'libeira_ffi.so',
        sha: androidArm64SHA,
        overrideKey: 'local_android_arm64_so',
      ),
      _ => throw UnsupportedError('No Eira binary for ${target.targetOS}/${target.targetArchitecture}.'),
    };

    final local = inp.userDefines.path(asset.overrideKey);
    final library = File.fromUri(
      local ?? inp.outputDirectory.resolve('$releaseTag/${asset.folder}/${asset.sha}/${asset.file}'),
    );

    if (local != null) {
      out.dependencies.add(local);
    } else {
      await fetchVerified(
        Uri.https('github.com', '/frostnova721/eira-lang/releases/download/$releaseTag/${asset.file}'),
        library,
        asset.sha,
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
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(expectedSHA256)) {
    throw StateError('Set the SHA-256 for $releaseTag before building.');
  }

  Future<String> hash(File file) async => (await sha256.bind(file.openRead()).first).toString();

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
      throw HttpException("Could not download eira libraries. Http request returned status code: ${res.statusCode}");
    }

    await res.pipe(partial.openWrite());
    final actualHash = await hash(partial);

    if (actualHash != expectedSHA256) {
      throw StateError("Eira checksums mismatch. Expected: $expectedSHA256, got $actualHash");
    }

    await partial.rename(file.path);
  } finally {
    client.close(force: true);
    if (await partial.exists()) await partial.delete();
  }
}
