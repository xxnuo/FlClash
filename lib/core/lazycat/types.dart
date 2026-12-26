import 'dart:convert';

import 'package:collection/collection.dart';

import 'status.dart';
import 'tfa.dart';

export 'status.dart';
export 'targets.dart';

const List<String> lazyCatBaseDomains = <String>[
  'heiyu.space',
  '*.heiyu.space',
  'd.heiyu.space',
  '*.d.heiyu.space',
];

const _listEquals = ListEquality<Object?>();
const _mapEquals = MapEquality<String, Object?>();

final class LazyCatBridgeException implements Exception {
  final String message;
  final String? code;
  final Object? details;

  const LazyCatBridgeException(this.message, {this.code, this.details});

  @override
  String toString() {
    if (code == null || code!.isEmpty) {
      return 'LazyCatBridgeException: $message';
    }
    return 'LazyCatBridgeException($code): $message';
  }
}

final class LazyCatInboundForwardConfig {
  final bool enabled;
  final String targetHost;
  final List<int> allowedPorts;
  final List<int> excludePorts;

  LazyCatInboundForwardConfig({
    this.enabled = false,
    this.targetHost = '',
    List<int> allowedPorts = const <int>[],
    List<int> excludePorts = const <int>[],
  }) : allowedPorts = List<int>.unmodifiable(allowedPorts),
       excludePorts = List<int>.unmodifiable(excludePorts);

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'enabled': enabled,
      if (targetHost.isNotEmpty) 'targetHost': targetHost,
      if (allowedPorts.isNotEmpty) 'allowedPorts': allowedPorts,
      if (excludePorts.isNotEmpty) 'excludePorts': excludePorts,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatInboundForwardConfig &&
            other.enabled == enabled &&
            other.targetHost == targetHost &&
            _listEquals.equals(other.allowedPorts, allowedPorts) &&
            _listEquals.equals(other.excludePorts, excludePorts));
  }

  @override
  int get hashCode => Object.hash(
    enabled,
    targetHost,
    _listEquals.hash(allowedPorts),
    _listEquals.hash(excludePorts),
  );
}

final class LazyCatModuleConfig {
  final bool? notification;

  const LazyCatModuleConfig({this.notification});

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (notification != null) 'notification': notification,
    };
  }

  LazyCatModuleConfig copyWith({
    bool? notification,
    bool clearNotification = false,
  }) {
    return LazyCatModuleConfig(
      notification: clearNotification
          ? null
          : (notification ?? this.notification),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatModuleConfig && other.notification == notification);
  }

  @override
  int get hashCode => notification.hashCode;
}

final class LazyCatStartConfig {
  final String profile;
  final String appConfigDir;
  final String clientClass;
  final String deviceName;
  final String deviceModel;
  final LazyCatInboundForwardConfig? inboundForward;
  final LazyCatModuleConfig? modules;
  final Map<String, String> extraLogPaths;

  const LazyCatStartConfig({
    required this.appConfigDir,
    this.profile = 'proxy',
    this.clientClass = 'flclash',
    this.deviceName = '',
    this.deviceModel = '',
    this.inboundForward,
    this.modules,
    this.extraLogPaths = const <String, String>{},
  });

  Map<String, dynamic> toJson() {
    final moduleMap = modules?.toJson();
    return <String, dynamic>{
      'profile': profile,
      'appConfigDir': appConfigDir,
      'clientClass': clientClass,
      'deviceName': deviceName,
      'deviceModel': deviceModel,
      if (inboundForward != null) 'inboundForward': inboundForward!.toJson(),
      if (moduleMap != null && moduleMap.isNotEmpty) 'modules': moduleMap,
      if (extraLogPaths.isNotEmpty) 'extraLogPaths': extraLogPaths,
    };
  }

  LazyCatStartConfig copyWith({
    String? profile,
    String? appConfigDir,
    String? clientClass,
    String? deviceName,
    String? deviceModel,
    LazyCatInboundForwardConfig? inboundForward,
    bool clearInboundForward = false,
    LazyCatModuleConfig? modules,
    bool clearModules = false,
    Map<String, String>? extraLogPaths,
  }) {
    return LazyCatStartConfig(
      profile: profile ?? this.profile,
      appConfigDir: appConfigDir ?? this.appConfigDir,
      clientClass: clientClass ?? this.clientClass,
      deviceName: deviceName ?? this.deviceName,
      deviceModel: deviceModel ?? this.deviceModel,
      inboundForward: clearInboundForward
          ? null
          : (inboundForward ?? this.inboundForward),
      modules: clearModules ? null : (modules ?? this.modules),
      extraLogPaths: extraLogPaths ?? this.extraLogPaths,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatStartConfig &&
            other.profile == profile &&
            other.appConfigDir == appConfigDir &&
            other.clientClass == clientClass &&
            other.deviceName == deviceName &&
            other.deviceModel == deviceModel &&
            other.inboundForward == inboundForward &&
            other.modules == modules &&
            _mapEquals.equals(other.extraLogPaths, extraLogPaths));
  }

  @override
  int get hashCode => Object.hash(
    profile,
    appConfigDir,
    clientClass,
    deviceName,
    deviceModel,
    inboundForward,
    modules,
    _mapEquals.hash(extraLogPaths),
  );

  @override
  String toString() {
    return 'LazyCatStartConfig(profile: $profile, clientClass: $clientClass, '
        'deviceName: $deviceName, deviceModel: $deviceModel, '
        'inboundForward: ${inboundForward?.enabled ?? false})';
  }
}

final class LazyCatBridgeState {
  final String status;
  final int abiVersion;
  final String peerId;
  final String tunIp;
  final String deviceDomain;
  final String proxyAddr;
  final String proxyScheme;
  final String proxyRealm;
  final String proxyUser;
  final String proxyPass;
  final List<String> customCaPems;
  final String lzcAuthToken;
  final String clientClass;
  final String profile;
  final List<String> enabledModules;
  final bool inboundForwardEnabled;
  final String error;

  LazyCatBridgeState({
    this.status = '',
    this.abiVersion = 0,
    this.peerId = '',
    this.tunIp = '',
    this.deviceDomain = '',
    this.proxyAddr = '',
    this.proxyScheme = '',
    this.proxyRealm = '',
    this.proxyUser = '',
    this.proxyPass = '',
    List<String> customCaPems = const <String>[],
    this.lzcAuthToken = '',
    this.clientClass = '',
    this.profile = '',
    List<String> enabledModules = const <String>[],
    this.inboundForwardEnabled = false,
    this.error = '',
  }) : customCaPems = List<String>.unmodifiable(customCaPems),
       enabledModules = List<String>.unmodifiable(enabledModules);

  factory LazyCatBridgeState.fromJson(Map<String, dynamic> json) {
    return LazyCatBridgeState(
      status: _readString(json, 'status'),
      abiVersion: _readInt(json, 'abiVersion', altKey: 'abi_version'),
      peerId: _readString(json, 'peerId', altKey: 'peer_id'),
      tunIp: _readString(json, 'tunIp', altKey: 'tun_ip'),
      deviceDomain: _readString(json, 'deviceDomain', altKey: 'device_domain'),
      proxyAddr: _readString(json, 'proxyAddr', altKey: 'proxy_addr'),
      proxyScheme: _readString(json, 'proxyScheme', altKey: 'proxy_scheme'),
      proxyRealm: _readString(json, 'proxyRealm', altKey: 'proxy_realm'),
      proxyUser: _readString(json, 'proxyUser', altKey: 'proxy_user'),
      proxyPass: _readString(json, 'proxyPass', altKey: 'proxy_pass'),
      customCaPems: _readStringList(
        json,
        'customCaPems',
        altKey: 'custom_ca_pems',
      ),
      lzcAuthToken: _readString(json, 'lzcAuthToken', altKey: 'lzc_auth_token'),
      clientClass: _readString(json, 'clientClass', altKey: 'client_class'),
      profile: _readString(json, 'profile'),
      enabledModules: _readStringList(
        json,
        'enabledModules',
        altKey: 'enabled_modules',
      ),
      inboundForwardEnabled: _readBool(
        json,
        'inboundForwardEnabled',
        altKey: 'inbound_forward_enabled',
      ),
      error: _readString(json, 'error'),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'status': status,
      'abiVersion': abiVersion,
      'peerId': peerId,
      'tunIp': tunIp,
      'deviceDomain': deviceDomain,
      'proxyAddr': proxyAddr,
      'proxyScheme': proxyScheme,
      'proxyRealm': proxyRealm,
      'proxyUser': proxyUser,
      'proxyPass': proxyPass,
      'customCaPems': customCaPems,
      'lzcAuthToken': lzcAuthToken,
      'clientClass': clientClass,
      'profile': profile,
      'enabledModules': enabledModules,
      'inboundForwardEnabled': inboundForwardEnabled,
      'error': error,
    };
  }

  ({String host, int port})? get parsedProxyAddress {
    final trimmed = proxyAddr.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    if (trimmed.startsWith('[')) {
      final closeIdx = trimmed.indexOf(']:');
      if (closeIdx <= 1) {
        return null;
      }
      final host = trimmed.substring(1, closeIdx);
      final port = int.tryParse(trimmed.substring(closeIdx + 2));
      if (host.isEmpty || port == null || port <= 0 || port > 65535) {
        return null;
      }
      return (host: host, port: port);
    }
    final colonIdx = trimmed.lastIndexOf(':');
    if (colonIdx <= 0) {
      return null;
    }
    final host = trimmed.substring(0, colonIdx);
    final port = int.tryParse(trimmed.substring(colonIdx + 1));
    if (host.isEmpty || port == null || port <= 0 || port > 65535) {
      return null;
    }
    return (host: host, port: port);
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatBridgeState &&
            other.status == status &&
            other.abiVersion == abiVersion &&
            other.peerId == peerId &&
            other.tunIp == tunIp &&
            other.deviceDomain == deviceDomain &&
            other.proxyAddr == proxyAddr &&
            other.proxyScheme == proxyScheme &&
            other.proxyRealm == proxyRealm &&
            other.proxyUser == proxyUser &&
            other.proxyPass == proxyPass &&
            _listEquals.equals(other.customCaPems, customCaPems) &&
            other.lzcAuthToken == lzcAuthToken &&
            other.clientClass == clientClass &&
            other.profile == profile &&
            _listEquals.equals(other.enabledModules, enabledModules) &&
            other.inboundForwardEnabled == inboundForwardEnabled &&
            other.error == error);
  }

  @override
  int get hashCode => Object.hash(
    status,
    abiVersion,
    peerId,
    tunIp,
    deviceDomain,
    proxyAddr,
    proxyScheme,
    proxyRealm,
    proxyUser,
    proxyPass,
    _listEquals.hash(customCaPems),
    lzcAuthToken,
    clientClass,
    profile,
    _listEquals.hash(enabledModules),
    inboundForwardEnabled,
    error,
  );
}

final class LazyCatBridgeEvent {
  final String id;
  final String kind;
  final String type;
  final String? streamId;
  final bool requiresReply;
  final Map<String, dynamic>? payload;

  LazyCatBridgeEvent({
    required this.id,
    required this.kind,
    required this.type,
    this.streamId,
    this.requiresReply = false,
    Map<String, dynamic>? payload,
  }) : payload = payload == null
           ? null
           : Map<String, dynamic>.unmodifiable(payload);

  factory LazyCatBridgeEvent.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final rawStreamId = json.containsKey('streamId')
        ? json['streamId']
        : json['stream_id'];
    final rawPayload = json['payload'];
    Map<String, dynamic>? payloadMap;
    if (rawPayload is Map) {
      payloadMap = rawPayload.cast<String, dynamic>();
    } else if (rawPayload is String && rawPayload.trim().isNotEmpty) {
      final decoded = jsonDecode(rawPayload);
      if (decoded is Map) {
        payloadMap = decoded.cast<String, dynamic>();
      }
    }
    return LazyCatBridgeEvent(
      id: rawId == null ? '' : rawId.toString(),
      kind: _readString(json, 'kind'),
      type: _readString(json, 'type'),
      streamId: rawStreamId?.toString(),
      requiresReply: _readBool(json, 'requiresReply', altKey: 'requires_reply'),
      payload: payloadMap,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatBridgeEvent &&
            other.id == id &&
            other.kind == kind &&
            other.type == type &&
            other.streamId == streamId &&
            other.requiresReply == requiresReply &&
            _mapEquals.equals(other.payload, payload));
  }

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    type,
    streamId,
    requiresReply,
    payload == null ? null : _mapEquals.hash(payload!),
  );
}

final class LazyCatBoxInfo {
  final String boxId;
  final String boxName;
  final String boxHomeUrl;
  final String boxDomain;
  final String boxVirtualIp;
  final LazyCatBoxStatus status;
  final String statusReason;
  final String failedStatus;
  final String loginUser;
  final bool isAdminLogin;
  final bool isDefaultBox;
  final String connType;
  final bool boxOnline;

  const LazyCatBoxInfo({
    this.boxId = '',
    this.boxName = '',
    this.boxHomeUrl = '',
    this.boxDomain = '',
    this.boxVirtualIp = '',
    this.status = LazyCatBoxStatus.unknown,
    this.statusReason = '',
    this.failedStatus = '',
    this.loginUser = '',
    this.isAdminLogin = false,
    this.isDefaultBox = false,
    this.connType = '',
    this.boxOnline = false,
  });

  factory LazyCatBoxInfo.fromJson(Map<String, dynamic> json) {
    final id = _readString(json, 'boxId', altKey: 'box_id');
    return LazyCatBoxInfo(
      boxId: id.isNotEmpty ? id : _readString(json, 'id'),
      boxName: _readString(json, 'boxName', altKey: 'box_name'),
      boxHomeUrl: _readString(json, 'boxHomeUrl', altKey: 'box_home_url'),
      boxDomain: _readString(json, 'boxDomain', altKey: 'box_domain'),
      boxVirtualIp: _readString(json, 'boxVirtualIp', altKey: 'box_virtual_ip'),
      status: LazyCatBoxStatus.parse(json['status']),
      statusReason: _readString(json, 'statusReason', altKey: 'status_reason'),
      failedStatus: _readString(json, 'failedStatus', altKey: 'failed_status'),
      loginUser: _readString(json, 'loginUser', altKey: 'login_user'),
      isAdminLogin: _readBool(json, 'isAdminLogin', altKey: 'is_admin_login'),
      isDefaultBox: _readBool(json, 'isDefaultBox', altKey: 'is_default_box'),
      connType: _readString(json, 'connType', altKey: 'conn_type'),
      boxOnline: _readBool(json, 'boxOnline', altKey: 'box_online'),
    );
  }

  LazyCatFailedStatus get parsedFailedStatus =>
      LazyCatFailedStatus.parse(failedStatus);

  bool get requiresTfa => parsedFailedStatus.requiresTfa;

  bool get needsTfaFlow => parsedFailedStatus.needsTfaFlow;

  bool get isNoTrustedDeviceOnline =>
      parsedFailedStatus.isNoTrustedDeviceOnline;

  bool get isTfaCodeInvalid => parsedFailedStatus.isTfaCodeInvalid;

  bool get isTfaTimeout => parsedFailedStatus.isTfaTimeout;

  String get identityKey {
    if (boxId.isNotEmpty) {
      return boxId;
    }
    if (boxName.isNotEmpty) {
      return boxName;
    }
    return boxDomain;
  }

  LazyCatBoxInfo copyWith({
    String? boxId,
    String? boxName,
    String? boxHomeUrl,
    String? boxDomain,
    String? boxVirtualIp,
    LazyCatBoxStatus? status,
    String? statusReason,
    String? failedStatus,
    String? loginUser,
    bool? isAdminLogin,
    bool? isDefaultBox,
    String? connType,
    bool? boxOnline,
  }) {
    return LazyCatBoxInfo(
      boxId: boxId ?? this.boxId,
      boxName: boxName ?? this.boxName,
      boxHomeUrl: boxHomeUrl ?? this.boxHomeUrl,
      boxDomain: boxDomain ?? this.boxDomain,
      boxVirtualIp: boxVirtualIp ?? this.boxVirtualIp,
      status: status ?? this.status,
      statusReason: statusReason ?? this.statusReason,
      failedStatus: failedStatus ?? this.failedStatus,
      loginUser: loginUser ?? this.loginUser,
      isAdminLogin: isAdminLogin ?? this.isAdminLogin,
      isDefaultBox: isDefaultBox ?? this.isDefaultBox,
      connType: connType ?? this.connType,
      boxOnline: boxOnline ?? this.boxOnline,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatBoxInfo &&
            other.boxId == boxId &&
            other.boxName == boxName &&
            other.boxHomeUrl == boxHomeUrl &&
            other.boxDomain == boxDomain &&
            other.boxVirtualIp == boxVirtualIp &&
            other.status == status &&
            other.statusReason == statusReason &&
            other.failedStatus == failedStatus &&
            other.loginUser == loginUser &&
            other.isAdminLogin == isAdminLogin &&
            other.isDefaultBox == isDefaultBox &&
            other.connType == connType &&
            other.boxOnline == boxOnline);
  }

  @override
  int get hashCode => Object.hash(
    boxId,
    boxName,
    boxHomeUrl,
    boxDomain,
    boxVirtualIp,
    status,
    statusReason,
    failedStatus,
    loginUser,
    isAdminLogin,
    isDefaultBox,
    connType,
    boxOnline,
  );
}

enum LazyCatRuntimePhase { stopped, starting, running, reconnecting, error }

final class LazyCatRuntimeSnapshot {
  final LazyCatRuntimePhase phase;
  final LazyCatBridgeState? state;
  final List<LazyCatBoxInfo> boxes;
  final List<String> domains;
  final String? bypassExecutable;
  final String? lastError;
  final bool available;
  final List<LazyCatIncomingTfaPrompt> activeTfaPrompts;

  LazyCatRuntimeSnapshot({
    this.phase = LazyCatRuntimePhase.stopped,
    this.state,
    List<LazyCatBoxInfo> boxes = const <LazyCatBoxInfo>[],
    List<String> domains = const <String>[],
    this.bypassExecutable,
    this.lastError,
    this.available = false,
    List<LazyCatIncomingTfaPrompt> activeTfaPrompts =
        const <LazyCatIncomingTfaPrompt>[],
  }) : boxes = List<LazyCatBoxInfo>.unmodifiable(boxes),
       domains = List<String>.unmodifiable(domains),
       activeTfaPrompts = List<LazyCatIncomingTfaPrompt>.unmodifiable(
         activeTfaPrompts,
       );

  LazyCatRuntimeSnapshot copyWith({
    LazyCatRuntimePhase? phase,
    LazyCatBridgeState? state,
    bool clearState = false,
    List<LazyCatBoxInfo>? boxes,
    List<String>? domains,
    String? bypassExecutable,
    bool clearBypassExecutable = false,
    String? lastError,
    bool clearLastError = false,
    bool? available,
    List<LazyCatIncomingTfaPrompt>? activeTfaPrompts,
  }) {
    return LazyCatRuntimeSnapshot(
      phase: phase ?? this.phase,
      state: clearState ? null : (state ?? this.state),
      boxes: boxes ?? this.boxes,
      domains: domains ?? this.domains,
      bypassExecutable: clearBypassExecutable
          ? null
          : (bypassExecutable ?? this.bypassExecutable),
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      available: available ?? this.available,
      activeTfaPrompts: activeTfaPrompts ?? this.activeTfaPrompts,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatRuntimeSnapshot &&
            other.phase == phase &&
            other.state == state &&
            _listEquals.equals(other.boxes, boxes) &&
            _listEquals.equals(other.domains, domains) &&
            other.bypassExecutable == bypassExecutable &&
            other.lastError == lastError &&
            other.available == available &&
            _listEquals.equals(other.activeTfaPrompts, activeTfaPrompts));
  }

  @override
  int get hashCode => Object.hash(
    phase,
    state,
    _listEquals.hash(boxes),
    _listEquals.hash(domains),
    bypassExecutable,
    lastError,
    available,
    _listEquals.hash(activeTfaPrompts),
  );
}

List<String> collectLazyCatDomains(
  List<LazyCatBoxInfo> boxes, {
  List<String> extraDomains = const <String>[],
}) {
  final domains = <String>{...lazyCatBaseDomains};
  for (final box in boxes) {
    final normalized = _normalizeBaseDomain(box.boxDomain);
    if (normalized.isEmpty) {
      continue;
    }
    domains.add(normalized);
    domains.add('*.$normalized');
  }
  for (final raw in extraDomains) {
    final normalized = _normalizeDomainEntry(raw);
    if (normalized.isNotEmpty) {
      domains.add(normalized);
    }
  }
  final sorted = domains.toList()..sort();
  return List<String>.unmodifiable(sorted);
}

String _normalizeBaseDomain(String raw) {
  var value = raw.trim().toLowerCase();
  while (value.startsWith('*.')) {
    value = value.substring(2);
  }
  value = _trimDots(value);
  return value;
}

String _normalizeDomainEntry(String raw) {
  final trimmed = raw.trim().toLowerCase();
  if (trimmed.isEmpty) {
    return '';
  }
  if (trimmed.startsWith('*.')) {
    final base = _normalizeBaseDomain(trimmed.substring(2));
    return base.isEmpty ? '' : '*.$base';
  }
  return _trimDots(trimmed);
}

String _trimDots(String value) {
  var start = 0;
  var end = value.length;
  while (start < end && value.codeUnitAt(start) == 0x2E) {
    start++;
  }
  while (end > start && value.codeUnitAt(end - 1) == 0x2E) {
    end--;
  }
  return value.substring(start, end);
}

String _readString(Map<String, dynamic> json, String key, {String? altKey}) {
  final value = json.containsKey(key)
      ? json[key]
      : (altKey != null ? json[altKey] : null);
  if (value == null) {
    return '';
  }
  return value.toString();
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

List<String> _readStringList(
  Map<String, dynamic> json,
  String key, {
  String? altKey,
}) {
  final value = json.containsKey(key)
      ? json[key]
      : (altKey != null ? json[altKey] : null);
  if (value is! List) {
    return const <String>[];
  }
  return value
      .where((item) => item != null)
      .map((item) => item.toString())
      .toList();
}
