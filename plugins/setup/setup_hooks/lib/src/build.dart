import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

import 'artifact_set.dart';
import 'build_cache.dart';
import 'dist.dart';
import 'fingerprint.dart';
import 'options.dart';
import 'rust_builder.dart';
import 'target.dart';

final _log = Logger('setup_hooks');

const lazyCatSidecarName = 'lzc-bridge';
const lazyCatBridgeDistDirEnv = 'LZC_BRIDGE_DIST_DIR';

String? resolveOptionalLazyCatSidecar(
  Target target,
  Map<String, String> environment, {
  String? rootDir,
}) {
  final configured = environment[lazyCatBridgeDistDirEnv]?.trim() ?? '';
  final distDir = configured.isNotEmpty
      ? configured
      : (rootDir == null ? '' : p.join(rootDir, '.tmp', 'lzc-bridge', 'dist'));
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

class BuildRequest {
  const BuildRequest({
    required this.rootDir,
    required this.target,
    this.harnessDir,
  });

  final String rootDir;
  final Target target;

  final String? harnessDir;
}

class BuildReport {
  const BuildReport({
    required this.inputs,
    required this.inputDirectories,
    required this.outputDirectory,
    required this.current,
  });

  final List<String> inputs;

  /// Directories whose listing the build read, so a file added there reruns
  /// the hook.
  final List<String> inputDirectories;

  /// The published set; a directory dependency hashes child names, so a
  /// member removed from it reruns the hook.
  final String outputDirectory;

  /// The pointer installers read to choose the set.
  final String current;
}

Future<BuildReport> buildPlatform(BuildRequest request) async {
  final stopwatch = Stopwatch()..start();
  final target = request.target;
  final rootDir = request.rootDir;
  final config = BuildConfig.load(rootDir: rootDir);
  final cache = BuildCache(rootDir: rootDir);
  final harnessInputs = switch (request.harnessDir) {
    null => const <String>[],
    final dir => collectPackageInputs(dir),
  };

  return cache.locked(target.key, () async {
    final dist = await runDist(
      rootDir: rootDir,
      config: config,
      target: target,
    );
    final configFile = p.join(rootDir, 'build_config.yaml');
    final inputs = {
      ...dist.manifest.files,
      ...harnessInputs,
      if (File(configFile).existsSync()) configFile,
    };
    final ext = target.executableExtension;
    final files = {
      '$coreName$ext': dist.core,
      dist.manifest.library: dist.library,
    };
    final sidecarPath = resolveOptionalLazyCatSidecar(
      target,
      Platform.environment,
      rootDir: rootDir,
    );
    if (sidecarPath != null) {
      files['$lazyCatSidecarName$ext'] = sidecarPath;
      inputs.add(sidecarPath);
    }

    final defaultSidecarDir = p.join(rootDir, '.tmp', 'lzc-bridge', 'dist');
    final inputDirectories = {
      ...dist.manifest.directories,
      if (Directory(defaultSidecarDir).existsSync()) defaultSidecarDir,
    };

    final coreSha256 = target.hasHelper ? dist.manifest.core.sha256 : null;
    if (coreSha256 != null) {
      final helper = await RustBuilder(
        rootDir: rootDir,
        config: config,
        cache: cache,
        harnessInputs: harnessInputs,
      ).build(target, coreSha256, dist.manifest.library);
      files['$helperName$ext'] = helper.path;
      inputs.addAll(helper.inputs);
    }

    final set = await publishSet(
      p.join(rootDir, artifactsDir, target.key),
      files,
      coreSha256: coreSha256,
    );
    _log.info('Done in ${stopwatch.elapsed}: $set');
    return BuildReport(
      inputs: inputs.toList()..sort(),
      inputDirectories: inputDirectories.toList()..sort(),
      outputDirectory: set,
      current: p.join(p.dirname(set), currentName),
    );
  });
}
