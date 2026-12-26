import 'shell_api.dart';
import 'types.dart';

enum LazyCatOsStatusKind {
  booting,
  normal,
  exception,
  upgrading,
  pending,
  unknown;

  static LazyCatOsStatusKind parse(Object? value) {
    if (value == null) {
      return LazyCatOsStatusKind.unknown;
    }
    final normalized = value.toString().trim().toUpperCase().replaceFirst(
      'STATUS_',
      '',
    );
    return switch (normalized) {
      'BOOTING' || '0' => LazyCatOsStatusKind.booting,
      'NORMAL' || '1' => LazyCatOsStatusKind.normal,
      'EXCEPTION' || '2' => LazyCatOsStatusKind.exception,
      'UPGRADING' || '3' => LazyCatOsStatusKind.upgrading,
      'PENDING' || '4' => LazyCatOsStatusKind.pending,
      _ => LazyCatOsStatusKind.unknown,
    };
  }
}

final class LazyCatOsStatus {
  final LazyCatOsStatusKind status;
  final String exceptionReason;

  const LazyCatOsStatus({required this.status, this.exceptionReason = ''});

  factory LazyCatOsStatus.fromJson(Map<String, dynamic> json) {
    final rawReason = json['exceptionReason'] ?? json['exception_reason'];
    return LazyCatOsStatus(
      status: LazyCatOsStatusKind.parse(json['status']),
      exceptionReason: rawReason == null ? '' : rawReason.toString(),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatOsStatus &&
            other.status == status &&
            other.exceptionReason == exceptionReason);
  }

  @override
  int get hashCode => Object.hash(status, exceptionReason);
}

enum LazyCatSystemUpdateState {
  idle,
  downloading,
  paused,
  downloaded,
  installing,
  error,
  unknown;

  static LazyCatSystemUpdateState parse(Object? value) {
    if (value == null) {
      return LazyCatSystemUpdateState.idle;
    }
    final normalized = value.toString().trim().toUpperCase();
    if (normalized.isEmpty) {
      return LazyCatSystemUpdateState.idle;
    }
    return switch (normalized) {
      'IDLE' => LazyCatSystemUpdateState.idle,
      'DOWNLOADING' => LazyCatSystemUpdateState.downloading,
      'PAUSED' => LazyCatSystemUpdateState.paused,
      'DOWNLOADED' => LazyCatSystemUpdateState.downloaded,
      'INSTALLING' => LazyCatSystemUpdateState.installing,
      'ERROR' => LazyCatSystemUpdateState.error,
      _ => LazyCatSystemUpdateState.unknown,
    };
  }
}

final class LazyCatSystemUpdateTask {
  final LazyCatSystemUpdateState state;
  final String targetVersion;
  final String targetBaseosVersion;
  final int completedBytes;
  final int totalBytes;
  final String error;

  const LazyCatSystemUpdateTask({
    required this.state,
    this.targetVersion = '',
    this.targetBaseosVersion = '',
    this.completedBytes = 0,
    this.totalBytes = 0,
    this.error = '',
  });

  factory LazyCatSystemUpdateTask.fromJson(Map<String, dynamic> json) {
    return LazyCatSystemUpdateTask(
      state: LazyCatSystemUpdateState.parse(json['state']),
      targetVersion: _readString(
        json,
        'targetVersion',
        altKey: 'target_version',
      ),
      targetBaseosVersion: _readString(
        json,
        'targetBaseosVersion',
        altKey: 'target_baseos_version',
      ),
      completedBytes: _readInt(
        json,
        'completedBytes',
        altKey: 'completed_bytes',
      ),
      totalBytes: _readInt(json, 'totalBytes', altKey: 'total_bytes'),
      error: _readString(json, 'error'),
    );
  }

  double? get progress {
    if (totalBytes <= 0) {
      return null;
    }
    return (completedBytes / totalBytes).clamp(0.0, 1.0);
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatSystemUpdateTask &&
            other.state == state &&
            other.targetVersion == targetVersion &&
            other.targetBaseosVersion == targetBaseosVersion &&
            other.completedBytes == completedBytes &&
            other.totalBytes == totalBytes &&
            other.error == error);
  }

  @override
  int get hashCode => Object.hash(
    state,
    targetVersion,
    targetBaseosVersion,
    completedBytes,
    totalBytes,
    error,
  );
}

final class LazyCatSystemUpdateInfo {
  final String currentVersion;
  final String currentBaseosVersion;
  final LazyCatSystemUpdateTask? task;

  const LazyCatSystemUpdateInfo({
    this.currentVersion = '',
    this.currentBaseosVersion = '',
    this.task,
  });

  factory LazyCatSystemUpdateInfo.fromJson(Map<String, dynamic> json) {
    final rawTask = json['task'];
    return LazyCatSystemUpdateInfo(
      currentVersion: _readString(
        json,
        'currentVersion',
        altKey: 'current_version',
      ),
      currentBaseosVersion: _readString(
        json,
        'currentBaseosVersion',
        altKey: 'current_baseos_version',
      ),
      task: rawTask is Map
          ? LazyCatSystemUpdateTask.fromJson(rawTask.cast<String, dynamic>())
          : null,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatSystemUpdateInfo &&
            other.currentVersion == currentVersion &&
            other.currentBaseosVersion == currentBaseosVersion &&
            other.task == task);
  }

  @override
  int get hashCode => Object.hash(currentVersion, currentBaseosVersion, task);
}

final class LazyCatAvailableSystemUpdate {
  final String targetVersion;
  final String targetBaseosVersion;
  final bool updateOs;
  final bool updateBaseos;
  final int totalBytes;
  final String changelog;

  const LazyCatAvailableSystemUpdate({
    this.targetVersion = '',
    this.targetBaseosVersion = '',
    this.updateOs = false,
    this.updateBaseos = false,
    this.totalBytes = 0,
    this.changelog = '',
  });

  factory LazyCatAvailableSystemUpdate.fromJson(Map<String, dynamic> json) {
    return LazyCatAvailableSystemUpdate(
      targetVersion: _readString(
        json,
        'targetVersion',
        altKey: 'target_version',
      ),
      targetBaseosVersion: _readString(
        json,
        'targetBaseosVersion',
        altKey: 'target_baseos_version',
      ),
      updateOs: _readBool(json, 'updateOs', altKey: 'update_os'),
      updateBaseos: _readBool(json, 'updateBaseos', altKey: 'update_baseos'),
      totalBytes: _readInt(json, 'totalBytes', altKey: 'total_bytes'),
      changelog: _readString(json, 'changelog'),
    );
  }

  bool get hasUpdate =>
      updateOs ||
      updateBaseos ||
      targetVersion.isNotEmpty ||
      targetBaseosVersion.isNotEmpty;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatAvailableSystemUpdate &&
            other.targetVersion == targetVersion &&
            other.targetBaseosVersion == targetBaseosVersion &&
            other.updateOs == updateOs &&
            other.updateBaseos == updateBaseos &&
            other.totalBytes == totalBytes &&
            other.changelog == changelog);
  }

  @override
  int get hashCode => Object.hash(
    targetVersion,
    targetBaseosVersion,
    updateOs,
    updateBaseos,
    totalBytes,
    changelog,
  );
}

final class LazyCatSystemUpdateCheckResult {
  final LazyCatSystemUpdateInfo info;
  final LazyCatAvailableSystemUpdate? update;
  final DateTime checkedAt;

  LazyCatSystemUpdateCheckResult({
    required this.info,
    this.update,
    DateTime? checkedAt,
  }) : checkedAt = checkedAt ?? DateTime.now().toUtc();

  factory LazyCatSystemUpdateCheckResult.fromJson(
    Map<String, dynamic> json, {
    DateTime? checkedAt,
  }) {
    final rawInfo = json['info'];
    final rawUpdate = json['update'];
    return LazyCatSystemUpdateCheckResult(
      info: rawInfo is Map
          ? LazyCatSystemUpdateInfo.fromJson(rawInfo.cast<String, dynamic>())
          : LazyCatSystemUpdateInfo.fromJson(json),
      update: rawUpdate is Map
          ? LazyCatAvailableSystemUpdate.fromJson(
              rawUpdate.cast<String, dynamic>(),
            )
          : null,
      checkedAt: checkedAt,
    );
  }

  bool get hasUpdate => update != null && update!.hasUpdate;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatSystemUpdateCheckResult &&
            other.info == info &&
            other.update == update &&
            other.checkedAt == checkedAt);
  }

  @override
  int get hashCode => Object.hash(info, update, checkedAt);
}

final class LazyCatSystemUpdateService {
  static const infoPath = '/api/system-update/info';
  static const checkPath = '/api/system-update/check';
  static const downloadPath = '/api/system-update/download';
  static const pausePath = '/api/system-update/pause';
  static const installPath = '/api/system-update/install';
  static const autoDownloadPath = '/api/system-update/auto-download';

  final LazyCatShellApi _shellApi;

  const LazyCatSystemUpdateService(this._shellApi);

  Future<LazyCatSystemUpdateInfo> getInfo(
    String boxId, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final resp = await _request(
      boxId: boxId,
      method: 'GET',
      path: infoPath,
      timeout: timeout,
    );
    return LazyCatSystemUpdateInfo.fromJson(
      resp.bodyAsMap ?? const <String, dynamic>{},
    );
  }

  Future<LazyCatSystemUpdateCheckResult> checkUpdate(
    String boxId, {
    DateTime? now,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final resp = await _request(
      boxId: boxId,
      method: 'POST',
      path: checkPath,
      body: const <String, dynamic>{},
      timeout: timeout,
    );
    return LazyCatSystemUpdateCheckResult.fromJson(
      resp.bodyAsMap ?? const <String, dynamic>{},
      checkedAt: now ?? DateTime.now().toUtc(),
    );
  }

  Future<LazyCatSystemUpdateInfo> startDownload(
    String boxId, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final resp = await _request(
      boxId: boxId,
      method: 'POST',
      path: downloadPath,
      body: const <String, dynamic>{},
      timeout: timeout,
    );
    return LazyCatSystemUpdateInfo.fromJson(
      resp.bodyAsMap ?? const <String, dynamic>{},
    );
  }

  Future<LazyCatSystemUpdateInfo> pauseDownload(
    String boxId, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final resp = await _request(
      boxId: boxId,
      method: 'POST',
      path: pausePath,
      body: const <String, dynamic>{},
      timeout: timeout,
    );
    return LazyCatSystemUpdateInfo.fromJson(
      resp.bodyAsMap ?? const <String, dynamic>{},
    );
  }

  Future<LazyCatSystemUpdateInfo?> installUpdate(
    String boxId, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final resp = await _request(
      boxId: boxId,
      method: 'POST',
      path: installPath,
      body: const <String, dynamic>{},
      timeout: timeout,
    );
    final map = resp.bodyAsMap;
    if (map == null || map.isEmpty) {
      return null;
    }
    return LazyCatSystemUpdateInfo.fromJson(map);
  }

  Future<bool> getAutoDownload(
    String boxId, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final resp = await _request(
      boxId: boxId,
      method: 'GET',
      path: autoDownloadPath,
      timeout: timeout,
    );
    return _readBool(resp.bodyAsMap ?? const <String, dynamic>{}, 'enabled');
  }

  Future<bool> setAutoDownload(
    String boxId,
    bool enabled, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final resp = await _request(
      boxId: boxId,
      method: 'PUT',
      path: autoDownloadPath,
      body: <String, dynamic>{'enabled': enabled},
      timeout: timeout,
    );
    final map = resp.bodyAsMap;
    if (map == null || !map.containsKey('enabled')) {
      return enabled;
    }
    return _readBool(map, 'enabled');
  }

  Future<LazyCatOsStatus> queryOsStatus(
    String boxId, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final response = await _shellApi.queryOsStatus(boxId, timeout: timeout);
    return LazyCatOsStatus.fromJson(response);
  }

  Future<LazyCatBoxHttpResponse> _request({
    required String boxId,
    required String method,
    required String path,
    Object? body,
    required Duration timeout,
  }) async {
    final resp = await _shellApi.requestBoxHttp(
      boxId: boxId,
      target: 'box_domain',
      method: method,
      path: path,
      body: body,
      timeout: timeout,
    );
    if (!resp.isSuccess) {
      throw LazyCatBridgeException(
        'System update request $method $path failed with HTTP ${resp.statusCode}',
        code: 'HTTP_${resp.statusCode}',
        details: resp.body ?? resp.bodyText,
      );
    }
    return resp;
  }
}

String _readString(Map<String, dynamic> json, String key, {String? altKey}) {
  final value = json.containsKey(key)
      ? json[key]
      : (altKey != null ? json[altKey] : null);
  return value == null ? '' : value.toString();
}

int _readInt(Map<String, dynamic> json, String key, {String? altKey}) {
  final value = json.containsKey(key)
      ? json[key]
      : (altKey != null ? json[altKey] : null);
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value) ?? 0;
  }
  return 0;
}

bool _readBool(Map<String, dynamic> json, String key, {String? altKey}) {
  final value = json.containsKey(key)
      ? json[key]
      : (altKey != null ? json[altKey] : null);
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    final lower = value.trim().toLowerCase();
    return lower == 'true' || lower == '1';
  }
  return false;
}
