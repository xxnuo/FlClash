import 'dart:async';

import 'shell_api.dart';
import 'types.dart';

final class LazyCatTfaEntry {
  final String code;
  final String ip;
  final String ipLocation;
  final DateTime? time;
  final String deviceName;
  final String deviceModel;
  final String deviceOs;
  final String boxId;
  final String boxName;

  const LazyCatTfaEntry({
    this.code = '',
    this.ip = '',
    this.ipLocation = '',
    this.time,
    this.deviceName = '',
    this.deviceModel = '',
    this.deviceOs = '',
    this.boxId = '',
    this.boxName = '',
  });

  factory LazyCatTfaEntry.fromJson(
    Map<String, dynamic> json, {
    String boxId = '',
    String boxName = '',
  }) {
    final rawDevice = json['deviceInfo'] ?? json['device_info'];
    final deviceMap = rawDevice is Map
        ? rawDevice.cast<String, dynamic>()
        : const <String, dynamic>{};
    return LazyCatTfaEntry(
      code: _readString(json, 'code'),
      ip: _readString(json, 'ip'),
      ipLocation: _readString(json, 'ipLocation', altKey: 'ip_location'),
      time: _parseTimestamp(json['time']),
      deviceName: _readString(deviceMap, 'name'),
      deviceModel: _readString(deviceMap, 'model'),
      deviceOs: _readString(deviceMap, 'os'),
      boxId: boxId,
      boxName: boxName,
    );
  }

  bool isActive(DateTime now, {Duration ttl = const Duration(minutes: 5)}) {
    if (code.trim().isEmpty) {
      return false;
    }
    final createdAt = time;
    if (createdAt == null) {
      return true;
    }
    return !now.isAfter(createdAt.add(ttl));
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatTfaEntry &&
            other.code == code &&
            other.ip == ip &&
            other.ipLocation == ipLocation &&
            other.time == time &&
            other.deviceName == deviceName &&
            other.deviceModel == deviceModel &&
            other.deviceOs == deviceOs &&
            other.boxId == boxId &&
            other.boxName == boxName);
  }

  @override
  int get hashCode => Object.hash(
    code,
    ip,
    ipLocation,
    time,
    deviceName,
    deviceModel,
    deviceOs,
    boxId,
    boxName,
  );
}

final class LazyCatIncomingTfaPrompt {
  final int dialogId;
  final String tfaCode;
  final String boxName;
  final DateTime receivedAt;

  const LazyCatIncomingTfaPrompt({
    required this.dialogId,
    required this.tfaCode,
    required this.boxName,
    required this.receivedAt,
  });

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatIncomingTfaPrompt &&
            other.dialogId == dialogId &&
            other.tfaCode == tfaCode &&
            other.boxName == boxName &&
            other.receivedAt == receivedAt);
  }

  @override
  int get hashCode => Object.hash(dialogId, tfaCode, boxName, receivedAt);
}

enum LazyCatTrustDeviceStatus {
  phoneNumberInvalid,
  waitVerifyCode,
  deviceTrusted,
  userInfoInvalid,
  operationFailed,
  unknown;

  static LazyCatTrustDeviceStatus parse(Object? value) {
    if (value == null) {
      return LazyCatTrustDeviceStatus.unknown;
    }
    final normalized = value.toString().trim().toUpperCase();
    return switch (normalized) {
      'PHONENUMBER_INVALID' => LazyCatTrustDeviceStatus.phoneNumberInvalid,
      'WAIT_VERIFYCODE' => LazyCatTrustDeviceStatus.waitVerifyCode,
      'DEVICE_TRUSTED' => LazyCatTrustDeviceStatus.deviceTrusted,
      'USERINFO_INVALID' => LazyCatTrustDeviceStatus.userInfoInvalid,
      'OPERATION_FAILED' => LazyCatTrustDeviceStatus.operationFailed,
      _ => LazyCatTrustDeviceStatus.unknown,
    };
  }
}

final class LazyCatTrustDeviceResult {
  final LazyCatTrustDeviceStatus status;
  final String reason;

  const LazyCatTrustDeviceResult({required this.status, this.reason = ''});

  factory LazyCatTrustDeviceResult.fromJson(Map<String, dynamic> json) {
    return LazyCatTrustDeviceResult(
      status: LazyCatTrustDeviceStatus.parse(json['status']),
      reason: _readString(json, 'reason'),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatTrustDeviceResult &&
            other.status == status &&
            other.reason == reason);
  }

  @override
  int get hashCode => Object.hash(status, reason);
}

enum LazyCatUserRole {
  user,
  admin,
  unknown;

  static LazyCatUserRole parse(Object? value) {
    if (value == null) {
      return LazyCatUserRole.unknown;
    }
    final normalized = value.toString().trim().toUpperCase().replaceFirst(
      'ROLE_',
      '',
    );
    return switch (normalized) {
      'USER' || '0' => LazyCatUserRole.user,
      'ADMIN' || '1' => LazyCatUserRole.admin,
      _ => LazyCatUserRole.unknown,
    };
  }
}

enum LazyCatNoTrustAdminStatus {
  success,
  pendingButtonClick,
  waitButtonTimeout,
  authFailed,
  operationFailed,
  unknown;

  bool get isTerminal =>
      this == LazyCatNoTrustAdminStatus.success ||
      this == LazyCatNoTrustAdminStatus.waitButtonTimeout ||
      this == LazyCatNoTrustAdminStatus.authFailed ||
      this == LazyCatNoTrustAdminStatus.operationFailed;

  static LazyCatNoTrustAdminStatus parse(Object? value) {
    if (value == null) {
      return LazyCatNoTrustAdminStatus.unknown;
    }
    final normalized = value.toString().trim().toUpperCase();
    return switch (normalized) {
      'SUCCESS' => LazyCatNoTrustAdminStatus.success,
      'PENDING_BUTTON_CLICK' => LazyCatNoTrustAdminStatus.pendingButtonClick,
      'WAIT_BUTTON_TIMEOUT' => LazyCatNoTrustAdminStatus.waitButtonTimeout,
      'AUTH_FAILED' => LazyCatNoTrustAdminStatus.authFailed,
      'OPERATION_FAILED' => LazyCatNoTrustAdminStatus.operationFailed,
      _ => LazyCatNoTrustAdminStatus.unknown,
    };
  }
}

final class LazyCatNoTrustAdminEvent {
  final LazyCatNoTrustAdminStatus status;
  final String reason;

  const LazyCatNoTrustAdminEvent({required this.status, this.reason = ''});

  factory LazyCatNoTrustAdminEvent.fromJson(Map<String, dynamic> json) {
    return LazyCatNoTrustAdminEvent(
      status: LazyCatNoTrustAdminStatus.parse(json['status']),
      reason: _readString(json, 'reason'),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatNoTrustAdminEvent &&
            other.status == status &&
            other.reason == reason);
  }

  @override
  int get hashCode => Object.hash(status, reason);
}

final class LazyCatNoTrustAdminStream {
  final String streamId;
  final Stream<LazyCatNoTrustAdminEvent> events;
  final Future<void> Function() cancel;

  const LazyCatNoTrustAdminStream({
    required this.streamId,
    required this.events,
    required this.cancel,
  });
}

final class LazyCatAuthService {
  static const unsafeBridgeServiceName = 'cloud.lazycat.runtime.bridge.unsafe';
  static const trustDeviceMethod =
      '/cloud.lazycat.bridge.UnsafeBridge/TrustDevice';
  static const queryUserRoleMethod =
      '/cloud.lazycat.bridge.UnsafeBridge/QueryUserRole';
  static const noTrustDeviceAdminMethod =
      '/cloud.lazycat.bridge.UnsafeBridge/NoTrustDeviceAdmin';
  static const noTrustDeviceUserMethod =
      '/cloud.lazycat.bridge.UnsafeBridge/NoTrustDeviceUser';

  final LazyCatShellApi _shellApi;
  final Stream<LazyCatBridgeEvent> _bridgeEvents;

  const LazyCatAuthService(this._shellApi, this._bridgeEvents);

  Future<LazyCatTrustDeviceResult> trustDevice({
    required String boxId,
    required String user,
    required String password,
    required String phoneNumber,
    String? verificationCode,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final response = await _shellApi.callBoxService(
      boxId: boxId,
      serviceName: unsafeBridgeServiceName,
      method: trustDeviceMethod,
      request: <String, dynamic>{
        'user': user,
        'password': password,
        'phoneNumber': phoneNumber,
        if (verificationCode != null && verificationCode.isNotEmpty)
          'verificationCode': verificationCode,
      },
      timeout: timeout,
    );
    return LazyCatTrustDeviceResult.fromJson(response);
  }

  Future<LazyCatUserRole> queryUserRole({
    required String boxId,
    required String uid,
    required String password,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final response = await _shellApi.callBoxService(
      boxId: boxId,
      serviceName: unsafeBridgeServiceName,
      method: queryUserRoleMethod,
      request: <String, dynamic>{'uid': uid, 'passwd': password},
      timeout: timeout,
    );
    return LazyCatUserRole.parse(response['role']);
  }

  Future<LazyCatNoTrustAdminStream> startNoTrustDeviceAdmin({
    required String boxId,
    required String uid,
    required String password,
  }) async {
    final streamId = await _shellApi.subscribeBoxService(
      boxId: boxId,
      serviceName: unsafeBridgeServiceName,
      method: noTrustDeviceAdminMethod,
      request: <String, dynamic>{'uid': uid, 'passwd': password},
    );

    final controller = StreamController<LazyCatNoTrustAdminEvent>.broadcast();
    StreamSubscription<LazyCatBridgeEvent>? sub;
    var finished = false;

    Future<void> closeAll({required bool cancelRemote}) async {
      if (finished) {
        return;
      }
      finished = true;
      await sub?.cancel();
      sub = null;
      if (cancelRemote) {
        try {
          await _shellApi.cancelStream(streamId);
        } catch (_) {}
      }
      if (!controller.isClosed) {
        await controller.close();
      }
    }

    sub = _bridgeEvents.listen((LazyCatBridgeEvent event) {
      if (event.kind != 'stream' || event.streamId != streamId) {
        return;
      }
      if (event.type == 'stream.data') {
        final data = LazyCatShellApi.extractStreamData(
          event,
          streamId: streamId,
        );
        if (data != null && !controller.isClosed) {
          controller.add(LazyCatNoTrustAdminEvent.fromJson(data));
        }
        return;
      }
      if (event.type == 'stream.error') {
        if (!controller.isClosed) {
          controller.add(
            LazyCatNoTrustAdminEvent(
              status: LazyCatNoTrustAdminStatus.operationFailed,
              reason: LazyCatShellApi.extractStreamError(event) ?? '',
            ),
          );
        }
        unawaited(closeAll(cancelRemote: false));
        return;
      }
      if (event.type == 'stream.end') {
        unawaited(closeAll(cancelRemote: false));
      }
    });

    return LazyCatNoTrustAdminStream(
      streamId: streamId,
      events: controller.stream,
      cancel: () => closeAll(cancelRemote: true),
    );
  }

  Future<void> requestNoTrustDeviceUser({
    required String boxId,
    required String uid,
    required String password,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    await _shellApi.callBoxService(
      boxId: boxId,
      serviceName: unsafeBridgeServiceName,
      method: noTrustDeviceUserMethod,
      request: <String, dynamic>{'uid': uid, 'passwd': password},
      timeout: timeout,
    );
  }

  Future<List<LazyCatTfaEntry>> queryTfaList(
    String boxId, {
    String boxName = '',
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final response = await _shellApi.queryTfaList(boxId, timeout: timeout);
    final raw = response['data'];
    if (raw is! List) {
      return const <LazyCatTfaEntry>[];
    }
    return List<LazyCatTfaEntry>.unmodifiable(
      raw.whereType<Map>().map(
        (item) => LazyCatTfaEntry.fromJson(
          item.cast<String, dynamic>(),
          boxId: boxId,
          boxName: boxName,
        ),
      ),
    );
  }
}

String _readString(Map<String, dynamic> json, String key, {String? altKey}) {
  final value = json.containsKey(key)
      ? json[key]
      : (altKey != null ? json[altKey] : null);
  return value == null ? '' : value.toString();
}

DateTime? _parseTimestamp(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is num) {
    return _fromEpoch(value.toInt());
  }
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final parsedInt = int.tryParse(trimmed);
    if (parsedInt != null) {
      return _fromEpoch(parsedInt);
    }
    return DateTime.tryParse(trimmed)?.toUtc();
  }
  if (value is Map) {
    final seconds = value['seconds'];
    if (seconds is num) {
      final nanos = value['nanos'] is num ? (value['nanos'] as num).toInt() : 0;
      return DateTime.fromMicrosecondsSinceEpoch(
        seconds.toInt() * 1000000 + nanos ~/ 1000,
        isUtc: true,
      );
    }
  }
  return null;
}

DateTime? _fromEpoch(int raw) {
  if (raw <= 0) {
    return null;
  }
  if (raw > 100000000000) {
    return DateTime.fromMillisecondsSinceEpoch(raw, isUtc: true);
  }
  return DateTime.fromMillisecondsSinceEpoch(raw * 1000, isUtc: true);
}
