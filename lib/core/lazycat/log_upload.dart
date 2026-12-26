import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'shell_api.dart';
import 'types.dart';

const _maxRizhiFiles = 2;

final class LazyCatLogUploadResult {
  final String id;
  final String boxId;
  final String appLogPath;
  final String uploadUrl;

  const LazyCatLogUploadResult({
    this.id = '',
    this.boxId = '',
    this.appLogPath = '',
    this.uploadUrl = '',
  });

  factory LazyCatLogUploadResult.fromJson(
    Map<String, dynamic> json, {
    String uploadUrl = '',
  }) {
    return LazyCatLogUploadResult(
      id: _readString(json, 'id'),
      boxId: _readString(json, 'boxId', altKey: 'box_id'),
      appLogPath: _readString(json, 'appLogPath', altKey: 'app_log_path'),
      uploadUrl: uploadUrl,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatLogUploadResult &&
            other.id == id &&
            other.boxId == boxId &&
            other.appLogPath == appLogPath &&
            other.uploadUrl == uploadUrl);
  }

  @override
  int get hashCode => Object.hash(id, boxId, appLogPath, uploadUrl);
}

final class LazyCatLogUploadService {
  static const hlogsServerKey = 'hlogs';
  static const defaultHlogsHost = 'hlogs.lazycat.cloud';

  final LazyCatShellApi _shellApi;

  const LazyCatLogUploadService(this._shellApi);

  Future<String> resolveUploadUrl({
    Duration timeout = const Duration(seconds: 15),
  }) async {
    var server = '';
    try {
      server = (await _shellApi.queryLzcServer(
        hlogsServerKey,
        timeout: timeout,
      )).trim();
    } catch (_) {}
    if (server.isEmpty) {
      server = defaultHlogsHost;
    }
    if (server.startsWith('http://') || server.startsWith('https://')) {
      return server;
    }
    return 'https://$server';
  }

  Future<void> writeDiagnosticLog(String filePath, String content) async {
    final file = File(filePath);
    await file.parent.create(recursive: true);
    await file.writeAsString(content, flush: true);
  }

  Future<LazyCatLogUploadResult> upload({
    required String version,
    String issueContent = '',
    String contact = '',
    String? boxPeerId,
    bool useInstallerUpload = false,
    String? diagnosticLogPath,
    String? diagnosticSummary,
    String? uploadUrlOverride,
    Duration timeout = const Duration(seconds: 120),
  }) async {
    if (diagnosticLogPath != null &&
        diagnosticLogPath.isNotEmpty &&
        diagnosticSummary != null) {
      await writeDiagnosticLog(diagnosticLogPath, diagnosticSummary);
    }
    final url = uploadUrlOverride != null && uploadUrlOverride.trim().isNotEmpty
        ? uploadUrlOverride.trim()
        : await resolveUploadUrl();
    final response = await _shellApi.uploadDebugInfo(
      url: url,
      version: version,
      issueContent: issueContent,
      contact: contact,
      boxPeerId: boxPeerId,
      useInstallerUpload: useInstallerUpload,
      timeout: timeout,
    );
    return LazyCatLogUploadResult.fromJson(response, uploadUrl: url);
  }
}

Future<String> readLazyCatRizhiTail(
  String configDir, {
  required int maxLines,
}) async {
  if (configDir.isEmpty || maxLines <= 0) {
    return '';
  }
  final rizhiDir = Directory(p.join(configDir, 'rizhi'));
  try {
    if (!await rizhiDir.exists()) {
      return '';
    }
    final files = <(File file, DateTime modified)>[];
    await for (final entity in rizhiDir.list(followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      try {
        final stat = await entity.stat();
        files.add((entity, stat.modified));
      } catch (_) {}
    }
    if (files.isEmpty) {
      return '';
    }
    files.sort((a, b) => b.$2.compareTo(a.$2));
    final chunks = <String>[];
    var remaining = maxLines;
    for (final (file, _) in files.take(_maxRizhiFiles)) {
      if (remaining <= 0) {
        break;
      }
      try {
        final bytes = await file.readAsBytes();
        final text = utf8.decode(bytes, allowMalformed: true);
        final lines = const LineSplitter()
            .convert(text)
            .where((line) => line.trim().isNotEmpty)
            .toList();
        if (lines.isEmpty) {
          continue;
        }
        final tail = lines.length > remaining
            ? lines.sublist(lines.length - remaining)
            : lines;
        remaining -= tail.length;
        chunks.add('--- ${p.basename(file.path)} ---\n${tail.join('\n')}');
      } catch (_) {}
    }
    return chunks.join('\n\n');
  } catch (_) {
    return '';
  }
}

String buildLazyCatDiagnosticSummary(
  LazyCatRuntimeSnapshot current,
  Iterable<String> recentLogs, {
  String? appVersion,
  DateTime? now,
}) {
  final ts = now ?? DateTime.now();
  final stamp =
      '${ts.year.toString().padLeft(4, '0')}-'
      '${ts.month.toString().padLeft(2, '0')}-'
      '${ts.day.toString().padLeft(2, '0')} '
      '${ts.hour.toString().padLeft(2, '0')}:'
      '${ts.minute.toString().padLeft(2, '0')}:'
      '${ts.second.toString().padLeft(2, '0')}';
  final bridgeState = current.state;
  final lines = <String>[
    '=== LFC Runtime Summary ===',
    'Timestamp: $stamp',
    if (appVersion != null && appVersion.isNotEmpty) 'Version: $appVersion',
    'Phase: ${current.phase.name}',
    'Available: ${current.available}',
    if (bridgeState != null) ...<String>[
      'Status: ${bridgeState.status}',
      if (bridgeState.peerId.isNotEmpty) 'Peer ID: ${bridgeState.peerId}',
      if (bridgeState.deviceDomain.isNotEmpty)
        'Device Domain: ${bridgeState.deviceDomain}',
      if (bridgeState.proxyAddr.isNotEmpty)
        'Proxy Addr: ${bridgeState.proxyAddr}',
      if (bridgeState.clientClass.isNotEmpty)
        'Client Class: ${bridgeState.clientClass}',
      if (bridgeState.enabledModules.isNotEmpty)
        'Modules: ${bridgeState.enabledModules.join(', ')}',
      'Inbound Forward: ${bridgeState.inboundForwardEnabled}',
    ],
    if (current.lastError != null && current.lastError!.isNotEmpty)
      'Last Error: ${current.lastError}',
  ];
  final sections = <String>[lines.join('\n')];
  if (current.boxes.isNotEmpty) {
    final boxLines = <String>[
      '=== Boxes (${current.boxes.length}) ===',
      for (final box in current.boxes) _formatBoxDiagnosticLine(box),
    ];
    sections.add(boxLines.join('\n'));
  }
  final logs = recentLogs.toList();
  if (logs.isNotEmpty) {
    sections.add('=== Bridge Logs ===\n${logs.join('\n')}');
  }
  return sections.join('\n\n');
}

String _formatBoxDiagnosticLine(LazyCatBoxInfo box) {
  final label = box.boxName.isNotEmpty ? box.boxName : box.identityKey;
  final parts = <String>[
    '$label (${box.boxId})',
    'status=${box.status.name}',
    'online=${box.boxOnline}',
    'conn=${box.connType}',
    if (box.failedStatus.isNotEmpty) 'failed=${box.failedStatus}',
    if (box.statusReason.isNotEmpty) 'reason=${box.statusReason}',
  ];
  return parts.join(' | ');
}

String _readString(Map<String, dynamic> json, String key, {String? altKey}) {
  final value = json.containsKey(key)
      ? json[key]
      : (altKey != null ? json[altKey] : null);
  return value == null ? '' : value.toString();
}
