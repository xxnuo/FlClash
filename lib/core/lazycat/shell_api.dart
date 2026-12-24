import 'bridge.dart';
import 'types.dart';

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
