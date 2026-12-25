import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:path/path.dart' as p;

import 'target.dart';

const lazyCatSidecarName = 'lzc-bridge';
const lazyCatBridgeDistDirEnv = 'LZC_BRIDGE_DIST_DIR';

String defaultLazyCatSidecarDir(String rootDir) =>
    p.join(rootDir, '.tmp', 'lzc-bridge', 'dist');

String? resolveOptionalLazyCatSidecar(
  Target target,
  Map<String, String> environment, {
  String? rootDir,
}) {
  final configured = environment[lazyCatBridgeDistDirEnv]?.trim() ?? '';
  final distDir = configured.isNotEmpty
      ? configured
      : (rootDir == null ? '' : defaultLazyCatSidecarDir(rootDir));
  if (distDir.isEmpty) return null;

  final binaryName = '$lazyCatSidecarName${target.executableExtension}';
  final candidateDirs = switch ((target.os, target.architecture)) {
    (OS.linux || OS.windows, Architecture.x64 || Architecture.arm64) => [
      target.key,
    ],
    (OS.macOS, Architecture.arm64 || Architecture.x64) => [
      target.key,
      if (_allowsSingleSliceMacosSidecar(target.architecture, environment))
        '${target.os.name}-${target.architecture.name}',
    ],
    _ => const <String>[],
  };

  for (final dir in candidateDirs) {
    final candidate = p.join(distDir, dir, binaryName);
    if (File(candidate).existsSync()) {
      return candidate;
    }
  }
  return null;
}

bool _allowsSingleSliceMacosSidecar(
  Architecture architecture,
  Map<String, String> environment,
) {
  final flutterArchs = environment['FLUTTER_XCODE_ARCHS']?.trim() ?? '';
  final xcodeArchs = environment['ARCHS']?.trim() ?? '';
  final rawArchs = flutterArchs.isNotEmpty ? flutterArchs : xcodeArchs;
  if (rawArchs.isEmpty) return true;
  final slices = rawArchs.split(RegExp(r'\s+'));
  final expected = architecture == Architecture.arm64 ? 'arm64' : 'x86_64';
  return slices.length == 1 && slices.single == expected;
}
