import 'dart:io';

import 'package:fl_clash/enum/enum.dart';
import 'package:path/path.dart' as p;

import 'types.dart';

typedef LazyCatLogCallback = void Function(String message, {LogLevel level});

abstract interface class LazyCatBridge {
  Future<bool> isAvailable();

  Future<LazyCatBridgeState> start(LazyCatStartConfig config);

  Future<void> stop();

  Future<LazyCatBridgeState> getState();

  Future<bool> dispatchNetworkChanged();

  Future<Map<String, dynamic>> callShellApi(
    String method,
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 30),
  });

  Future<String> subscribeStream(String method, Map<String, dynamic> payload);

  Future<bool> cancelStream(String streamId);

  Future<bool> resolveEvent(String eventId, Map<String, dynamic> payload);

  Future<bool> rejectEvent(
    String eventId, {
    required String code,
    required String message,
    Map<String, dynamic>? details,
  });

  Stream<LazyCatBridgeEvent> get events;

  Stream<int?> get onUnexpectedExit;

  Stream<String> get logLines;

  String? get executablePath;

  Future<void> dispose();
}

String? resolveLazyCatSidecarPath({
  Map<String, String>? environment,
  String? resolvedExecutable,
  String? operatingSystem,
  bool Function(String path)? fileExists,
}) {
  final env = environment ?? Platform.environment;
  final os = operatingSystem ?? Platform.operatingSystem;
  final isWindows = os == 'windows';
  final pathContext = p.Context(
    style: isWindows ? p.Style.windows : p.Style.posix,
  );
  final exists = fileExists ?? (String path) => File(path).existsSync();
  final binaryName = isWindows ? 'lzc-bridge.exe' : 'lzc-bridge';

  final explicitPath = env['FLCLASH_LZC_BRIDGE']?.trim() ?? '';
  if (explicitPath.isNotEmpty && exists(explicitPath)) {
    return explicitPath;
  }

  final executable = resolvedExecutable ?? Platform.resolvedExecutable;
  if (executable.isNotEmpty) {
    final sibling = pathContext.join(
      pathContext.dirname(executable),
      binaryName,
    );
    if (exists(sibling)) {
      return sibling;
    }
  }

  final distDir = env['LZC_BRIDGE_DIST_DIR']?.trim() ?? '';
  if (distDir.isNotEmpty) {
    final platformDirs = <String>[os, if (os == 'macos') 'darwin'];
    for (final dir in platformDirs) {
      final candidate = pathContext.join(distDir, dir, binaryName);
      if (exists(candidate)) {
        return candidate;
      }
    }
  }

  return null;
}
