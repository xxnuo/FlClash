import 'dart:convert';

import 'package:collection/collection.dart';

import 'bridge.dart';
import 'types.dart';

const _headersEquals = MapEquality<String, String>();

final class LazyCatBoxHttpResponse {
  final int statusCode;
  final Map<String, String> headers;
  final dynamic body;
  final String? bodyText;

  LazyCatBoxHttpResponse({
    required this.statusCode,
    Map<String, String> headers = const <String, String>{},
    this.body,
    this.bodyText,
  }) : headers = Map<String, String>.unmodifiable(headers);

  factory LazyCatBoxHttpResponse.fromJson(Map<String, dynamic> json) {
    final rawStatus = json['statusCode'] ?? json['status_code'];
    final statusCode = rawStatus is int
        ? rawStatus
        : (rawStatus is num
              ? rawStatus.toInt()
              : int.tryParse(rawStatus?.toString() ?? '') ?? 0);
    final headers = <String, String>{};
    final rawHeaders = json['headers'];
    if (rawHeaders is Map) {
      for (final entry in rawHeaders.entries) {
        final key = entry.key.toString();
        final value = entry.value;
        if (value is List) {
          headers[key] = value.map((e) => e.toString()).join(', ');
        } else if (value != null) {
          headers[key] = value.toString();
        }
      }
    }
    final rawBodyText = json['bodyText'] ?? json['body_text'];
    return LazyCatBoxHttpResponse(
      statusCode: statusCode,
      headers: headers,
      body: json['body'],
      bodyText: rawBodyText?.toString(),
    );
  }

  bool get isSuccess => statusCode >= 200 && statusCode < 300;

  Map<String, dynamic>? get bodyAsMap {
    if (body is Map) {
      return (body as Map).cast<String, dynamic>();
    }
    final text = bodyText?.trim() ?? '';
    if (text.isNotEmpty) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) {
          return decoded.cast<String, dynamic>();
        }
      } catch (_) {}
    }
    return null;
  }

  List<dynamic>? get bodyAsList {
    if (body is List) {
      return body as List<dynamic>;
    }
    final text = bodyText?.trim() ?? '';
    if (text.isNotEmpty) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is List) {
          return decoded;
        }
      } catch (_) {}
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatBoxHttpResponse &&
            other.statusCode == statusCode &&
            _headersEquals.equals(other.headers, headers) &&
            const DeepCollectionEquality().equals(other.body, body) &&
            other.bodyText == bodyText);
  }

  @override
  int get hashCode => Object.hash(
    statusCode,
    _headersEquals.hash(headers),
    const DeepCollectionEquality().hash(body),
    bodyText,
  );
}

final class LazyCatBoxEvent {
  final List<LazyCatBoxInfo>? snapshotBoxes;
  final LazyCatBoxInfo? stateBox;
  final String? removedBoxId;

  LazyCatBoxEvent({
    List<LazyCatBoxInfo>? snapshotBoxes,
    this.stateBox,
    this.removedBoxId,
  }) : snapshotBoxes = snapshotBoxes == null
           ? null
           : List<LazyCatBoxInfo>.unmodifiable(snapshotBoxes);

  factory LazyCatBoxEvent.fromJson(Map<String, dynamic> json) {
    List<LazyCatBoxInfo>? snapshotBoxes;
    final rawSnapshot = json['snapshot'];
    if (rawSnapshot is Map) {
      final boxes = rawSnapshot['boxes'];
      if (boxes is List) {
        snapshotBoxes = boxes
            .whereType<Map>()
            .map(
              (item) => LazyCatBoxInfo.fromJson(item.cast<String, dynamic>()),
            )
            .toList();
      } else {
        snapshotBoxes = const <LazyCatBoxInfo>[];
      }
    }

    LazyCatBoxInfo? stateBox;
    final rawState = json['state'];
    if (rawState is Map) {
      stateBox = LazyCatBoxInfo.fromJson(rawState.cast<String, dynamic>());
    }

    String? removedBoxId;
    final rawRemoved = json['removed'];
    if (rawRemoved is Map) {
      final candidate =
          rawRemoved['id'] ?? rawRemoved['boxId'] ?? rawRemoved['box_id'];
      if (candidate != null && candidate.toString().isNotEmpty) {
        removedBoxId = candidate.toString();
      }
    } else if (rawRemoved is String && rawRemoved.isNotEmpty) {
      removedBoxId = rawRemoved;
    }

    return LazyCatBoxEvent(
      snapshotBoxes: snapshotBoxes,
      stateBox: stateBox,
      removedBoxId: removedBoxId,
    );
  }

  bool get isEmpty =>
      snapshotBoxes == null && stateBox == null && removedBoxId == null;

  static List<LazyCatBoxInfo> applyToBoxes(
    List<LazyCatBoxInfo> current,
    LazyCatBoxEvent event,
  ) {
    if (event.snapshotBoxes != null) {
      return List<LazyCatBoxInfo>.unmodifiable(event.snapshotBoxes!);
    }
    final next = List<LazyCatBoxInfo>.of(current);
    final updated = event.stateBox;
    if (updated != null) {
      final index = next.indexWhere((box) => _matchesBox(box, updated));
      if (index >= 0) {
        next[index] = updated;
      } else {
        next.add(updated);
      }
    }
    final removedId = event.removedBoxId;
    if (removedId != null && removedId.isNotEmpty) {
      next.removeWhere(
        (box) => box.boxId == removedId || box.boxName == removedId,
      );
    }
    return List<LazyCatBoxInfo>.unmodifiable(next);
  }

  static bool _matchesBox(LazyCatBoxInfo existing, LazyCatBoxInfo incoming) {
    if (existing.boxId.isNotEmpty && incoming.boxId.isNotEmpty) {
      return existing.boxId == incoming.boxId;
    }
    if (existing.boxName.isNotEmpty && incoming.boxName.isNotEmpty) {
      return existing.boxName == incoming.boxName;
    }
    return existing.boxDomain.isNotEmpty &&
        existing.boxDomain == incoming.boxDomain;
  }
}

final class LazyCatShellApi {
  static const queryBoxListMethod =
      '/space.heiyu.hportal.shell.ShellCore/QueryBoxList';
  static const subscribeBoxEventsMethod =
      '/space.heiyu.hportal.shell.ShellCore/SubscribeBoxEvents';
  static const firstLoginMethod =
      '/space.heiyu.hportal.shell.ShellCore/FirstLogin';
  static const modifyBoxConfigMethod =
      '/space.heiyu.hportal.shell.ShellCore/ModifyBoxConfig';
  static const logoutBoxMethod =
      '/space.heiyu.hportal.shell.ShellCore/LogoutBox';
  static const delBoxConfigMethod =
      '/space.heiyu.hportal.shell.ShellCore/DelBoxConfig';
  static const queryTfaListMethod =
      '/space.heiyu.hportal.shell.ShellCore/QueryTFAList';
  static const queryOsStatusMethod =
      '/space.heiyu.hportal.shell.ShellCore/QueryOsStatus';
  static const uploadDebugInfoMethod =
      '/space.heiyu.hportal.shell.ShellCore/UploadDebugInfo';
  static const queryLzcServerMethod =
      '/space.heiyu.hportal.shell.UtilService/QueryLzcServer';
  static const boxServiceCallMethod = '/lzc.bridge.v1.BoxService/Call';
  static const boxServiceSubscribeMethod =
      '/lzc.bridge.v1.BoxService/Subscribe';
  static const boxHttpRequestMethod = '/lzc.bridge.v1.BoxHTTP/Request';

  final LazyCatBridge _bridge;

  const LazyCatShellApi(this._bridge);

  static bool isTfaRequired(LazyCatBoxInfo box) => box.requiresTfa;

  Future<List<LazyCatBoxInfo>> queryBoxList({
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final envelope = await _bridge.callShellApi(
      queryBoxListMethod,
      const <String, dynamic>{},
      timeout: timeout,
    );
    final response = _unwrapResponse(envelope);
    final rawBoxes = response['boxes'];
    if (rawBoxes is! List) {
      return const <LazyCatBoxInfo>[];
    }
    return List<LazyCatBoxInfo>.unmodifiable(
      rawBoxes.whereType<Map>().map(
        (item) => LazyCatBoxInfo.fromJson(item.cast<String, dynamic>()),
      ),
    );
  }

  Future<String> subscribeAllBoxEvents() {
    return _bridge.subscribeStream(
      subscribeBoxEventsMethod,
      const <String, dynamic>{'allBoxes': true},
    );
  }

  Future<LazyCatBoxInfo> firstLogin({
    required String boxNameOrId,
    required String userName,
    required String userPasswd,
    bool asDefaultBox = true,
    int maxWaitSeconds = 60,
    String? tfaCode,
    Duration? timeout,
  }) async {
    final payload = <String, dynamic>{
      'boxNameOrId': boxNameOrId,
      'userName': userName,
      'userPasswd': userPasswd,
      'asDefaultBox': asDefaultBox,
      'maxWaitSeconds': maxWaitSeconds,
      if (tfaCode != null && tfaCode.isNotEmpty) 'tfaCode': tfaCode,
    };
    final effectiveTimeout = timeout ?? Duration(seconds: maxWaitSeconds + 10);
    final envelope = await _bridge.callShellApi(
      firstLoginMethod,
      payload,
      timeout: effectiveTimeout,
    );
    final response = _unwrapResponse(envelope);
    final boxMap = _extractBoxMap(response);
    return LazyCatBoxInfo.fromJson(boxMap);
  }

  Future<void> setDefaultBox(
    String id, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final envelope = await _bridge.callShellApi(
      modifyBoxConfigMethod,
      <String, dynamic>{'id': id, 'setAsDefaultBox': true},
      timeout: timeout,
    );
    _unwrapResponse(envelope);
  }

  Future<void> setBoxEnabled(
    String id,
    bool enabled, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final envelope = await _bridge.callShellApi(
      modifyBoxConfigMethod,
      <String, dynamic>{'id': id, 'enabled': enabled},
      timeout: timeout,
    );
    _unwrapResponse(envelope);
  }

  Future<void> logoutBox(
    String boxNameOrId, {
    bool keepUid = false,
    bool keepPassword = false,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final envelope = await _bridge.callShellApi(
      logoutBoxMethod,
      <String, dynamic>{
        'boxNameOrId': boxNameOrId,
        'keepUid': keepUid,
        'keepPassword': keepPassword,
      },
      timeout: timeout,
    );
    _unwrapResponse(envelope);
  }

  Future<void> deleteBox(
    String id, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final envelope = await _bridge.callShellApi(
      delBoxConfigMethod,
      <String, dynamic>{'id': id},
      timeout: timeout,
    );
    _unwrapResponse(envelope);
  }

  Future<Map<String, dynamic>> callBoxService({
    required String boxId,
    required String serviceName,
    required String method,
    Map<String, dynamic> request = const <String, dynamic>{},
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final envelope = await _bridge
        .callShellApi(boxServiceCallMethod, <String, dynamic>{
          'boxId': boxId,
          'serviceName': serviceName,
          'method': method,
          'request': request,
        }, timeout: timeout);
    final response = _unwrapResponse(envelope);
    if (response.length == 1 && response['response'] is Map) {
      return (response['response'] as Map).cast<String, dynamic>();
    }
    return response;
  }

  Future<String> subscribeBoxService({
    required String boxId,
    required String serviceName,
    required String method,
    Map<String, dynamic> request = const <String, dynamic>{},
  }) {
    return _bridge.subscribeStream(boxServiceSubscribeMethod, <String, dynamic>{
      'boxId': boxId,
      'serviceName': serviceName,
      'method': method,
      'request': request,
    });
  }

  Future<bool> cancelStream(String streamId) {
    return _bridge.cancelStream(streamId);
  }

  Future<LazyCatBoxHttpResponse> requestBoxHttp({
    required String boxId,
    required String target,
    String? serviceName,
    required String method,
    required String path,
    Map<String, String>? headers,
    Object? body,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final payload = <String, dynamic>{
      'boxId': boxId,
      'target': target,
      if (serviceName != null && serviceName.isNotEmpty)
        'serviceName': serviceName,
      'method': method,
      'path': path,
      if (headers != null && headers.isNotEmpty) 'headers': headers,
      'body': ?body,
    };
    final envelope = await _bridge.callShellApi(
      boxHttpRequestMethod,
      payload,
      timeout: timeout,
    );
    final response = _unwrapResponse(envelope);
    return LazyCatBoxHttpResponse.fromJson(response);
  }

  Future<Map<String, dynamic>> queryTfaList(
    String boxId, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final envelope = await _bridge.callShellApi(
      queryTfaListMethod,
      <String, dynamic>{'id': boxId},
      timeout: timeout,
    );
    return _unwrapResponse(envelope);
  }

  Future<Map<String, dynamic>> queryOsStatus(
    String boxId, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final envelope = await _bridge.callShellApi(
      queryOsStatusMethod,
      <String, dynamic>{'id': boxId},
      timeout: timeout,
    );
    return _unwrapResponse(envelope);
  }

  Future<String> queryLzcServer(
    String key, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final envelope = await _bridge.callShellApi(
      queryLzcServerMethod,
      <String, dynamic>{'key': key},
      timeout: timeout,
    );
    final response = _unwrapResponse(envelope);
    for (final field in const <String>[
      'server',
      'addr',
      'domain',
      'url',
      'value',
    ]) {
      final candidate = response[field]?.toString().trim() ?? '';
      if (candidate.isNotEmpty) {
        return candidate;
      }
    }
    return '';
  }

  Future<Map<String, dynamic>> uploadDebugInfo({
    required String url,
    required String version,
    required String issueContent,
    required String contact,
    String? boxPeerId,
    bool useInstallerUpload = false,
    Duration timeout = const Duration(seconds: 120),
  }) async {
    final payload = <String, dynamic>{
      'url': url,
      'version': version,
      'issueContent': issueContent,
      'contact': contact,
      if (boxPeerId != null && boxPeerId.isNotEmpty) 'boxPeerId': boxPeerId,
      if (useInstallerUpload) 'useInstallerUpload': true,
    };
    final envelope = await _bridge.callShellApi(
      uploadDebugInfoMethod,
      payload,
      timeout: timeout,
    );
    return _unwrapResponse(envelope);
  }

  static Map<String, dynamic>? extractStreamData(
    LazyCatBridgeEvent event, {
    String? streamId,
  }) {
    if (event.kind != 'stream' || event.type != 'stream.data') {
      return null;
    }
    if (streamId != null && event.streamId != streamId) {
      return null;
    }
    final payload = event.payload;
    if (payload == null) {
      return null;
    }
    final nested = payload['data'] ?? payload['message'] ?? payload['response'];
    if (nested is Map) {
      return nested.cast<String, dynamic>();
    }
    if (nested is String && nested.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(nested);
        if (decoded is Map) {
          return decoded.cast<String, dynamic>();
        }
      } catch (_) {}
    }
    return payload;
  }

  static bool isStreamTerminal(LazyCatBridgeEvent event, {String? streamId}) {
    if (event.kind != 'stream') {
      return false;
    }
    if (streamId != null && event.streamId != streamId) {
      return false;
    }
    return event.type == 'stream.end' || event.type == 'stream.error';
  }

  static String? extractStreamError(LazyCatBridgeEvent event) {
    if (event.kind != 'stream' || event.type != 'stream.error') {
      return null;
    }
    final payload = event.payload;
    if (payload == null) {
      return null;
    }
    final raw = payload['error'] ?? payload['message'] ?? payload['reason'];
    if (raw is Map) {
      return (raw['message'] ?? raw['error'] ?? raw.toString()).toString();
    }
    return raw?.toString();
  }

  LazyCatBoxEvent? parseBoxEvent(LazyCatBridgeEvent event) {
    if (event.kind != 'stream' || event.type != 'stream.data') {
      return null;
    }
    final payload = event.payload;
    if (payload == null) {
      return null;
    }
    final candidate = _extractBoxEventMap(payload);
    final parsed = LazyCatBoxEvent.fromJson(candidate);
    return parsed.isEmpty ? null : parsed;
  }

  Map<String, dynamic> _unwrapResponse(Map<String, dynamic> envelope) {
    if (envelope['ok'] == false) {
      final rawError = envelope['error'];
      if (rawError is Map) {
        final message =
            rawError['message']?.toString() ??
            rawError['error']?.toString() ??
            'ShellApi request failed';
        final code = rawError['code']?.toString();
        throw LazyCatBridgeException(message, code: code, details: rawError);
      }
      throw LazyCatBridgeException(
        rawError?.toString() ?? 'ShellApi request failed',
        code: 'SHELL_API_ERROR',
      );
    }
    final response = envelope['response'];
    if (response is Map) {
      return response.cast<String, dynamic>();
    }
    final responses = envelope['responses'];
    if (responses is List && responses.isNotEmpty && responses.first is Map) {
      return (responses.first as Map).cast<String, dynamic>();
    }
    return envelope;
  }

  Map<String, dynamic> _extractBoxMap(Map<String, dynamic> response) {
    final nested =
        response['box'] ?? response['boxInfo'] ?? response['box_info'];
    if (nested is Map) {
      return nested.cast<String, dynamic>();
    }
    return response;
  }

  Map<String, dynamic> _extractBoxEventMap(Map<String, dynamic> payload) {
    if (payload.containsKey('snapshot') ||
        payload.containsKey('state') ||
        payload.containsKey('removed')) {
      return payload;
    }
    final nested = payload['data'] ?? payload['message'] ?? payload['response'];
    if (nested is Map) {
      return nested.cast<String, dynamic>();
    }
    return payload;
  }
}
