import 'dart:convert';

import 'package:collection/collection.dart';

import 'shell_api.dart';
import 'tfa.dart';
import 'types.dart';

const _listEquals = ListEquality<Object?>();

final class LazyCatMessage {
  static const noTrustDeviceMessageType = 7;

  final int id;
  final int messageType;
  final String title;
  final String content;
  final String meta;
  final DateTime? createTime;
  final DateTime? readTime;
  final int readTimeRaw;
  final String receiver;
  final String boxId;
  final String boxName;
  final bool isUnread;

  const LazyCatMessage({
    required this.id,
    this.messageType = 0,
    this.title = '',
    this.content = '',
    this.meta = '',
    this.createTime,
    this.readTime,
    this.readTimeRaw = 0,
    this.receiver = '',
    this.boxId = '',
    this.boxName = '',
    this.isUnread = false,
  });

  factory LazyCatMessage.fromJson(
    Map<String, dynamic> json, {
    String boxId = '',
    String boxName = '',
    bool? forceUnread,
  }) {
    final createRaw = _readInt(json, 'createTime', altKey: 'create_time');
    final readRaw = _readInt(json, 'readTime', altKey: 'read_time');
    final rawMeta = json['meta'];
    final metaString = rawMeta is String
        ? rawMeta
        : (rawMeta is Map ? jsonEncode(rawMeta) : '');
    return LazyCatMessage(
      id: _readInt(json, 'id', altKey: 'msgId'),
      messageType: _readInt(json, 'messageType', altKey: 'message_type'),
      title: _readString(json, 'title'),
      content: _readString(json, 'content'),
      meta: metaString,
      createTime: _parseEpochOrIso(
        json['createTime'] ?? json['create_time'],
        createRaw,
      ),
      readTime: readRaw == 0
          ? null
          : _parseEpochOrIso(json['readTime'] ?? json['read_time'], readRaw),
      readTimeRaw: readRaw,
      receiver: _readString(json, 'receiver'),
      boxId: boxId,
      boxName: boxName,
      isUnread: forceUnread == false ? false : readRaw == 0,
    );
  }

  Map<String, dynamic>? get parsedMeta {
    final trimmed = meta.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map) {
        return decoded.cast<String, dynamic>();
      }
    } catch (_) {}
    return null;
  }

  String? get noTrustUid {
    final value = parsedMeta?['uid']?.toString().trim();
    return value == null || value.isEmpty ? null : value;
  }

  String? get noTrustPeerId {
    final map = parsedMeta;
    final value = (map?['peerId'] ?? map?['peer_id'])?.toString().trim();
    return value == null || value.isEmpty ? null : value;
  }

  bool get isNoTrustDeviceRequest {
    if (messageType == noTrustDeviceMessageType) {
      return true;
    }
    return noTrustUid != null && noTrustPeerId != null;
  }

  bool get canApproveNoTrustDevice {
    if (!isNoTrustDeviceRequest || !isUnread) {
      return false;
    }
    final handled = parsedMeta?['handled'];
    return handled != true;
  }

  LazyCatMessage copyWith({
    int? id,
    int? messageType,
    String? title,
    String? content,
    String? meta,
    DateTime? createTime,
    DateTime? readTime,
    int? readTimeRaw,
    String? receiver,
    String? boxId,
    String? boxName,
    bool? isUnread,
  }) {
    return LazyCatMessage(
      id: id ?? this.id,
      messageType: messageType ?? this.messageType,
      title: title ?? this.title,
      content: content ?? this.content,
      meta: meta ?? this.meta,
      createTime: createTime ?? this.createTime,
      readTime: readTime ?? this.readTime,
      readTimeRaw: readTimeRaw ?? this.readTimeRaw,
      receiver: receiver ?? this.receiver,
      boxId: boxId ?? this.boxId,
      boxName: boxName ?? this.boxName,
      isUnread: isUnread ?? this.isUnread,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatMessage &&
            other.id == id &&
            other.messageType == messageType &&
            other.title == title &&
            other.content == content &&
            other.meta == meta &&
            other.createTime == createTime &&
            other.readTime == readTime &&
            other.readTimeRaw == readTimeRaw &&
            other.receiver == receiver &&
            other.boxId == boxId &&
            other.boxName == boxName &&
            other.isUnread == isUnread);
  }

  @override
  int get hashCode => Object.hash(
    id,
    messageType,
    title,
    content,
    meta,
    createTime,
    readTime,
    readTimeRaw,
    receiver,
    boxId,
    boxName,
    isUnread,
  );
}

final class LazyCatMessagesSnapshot {
  final List<LazyCatMessage> messages;
  final List<LazyCatTfaEntry> activeTfaCodes;
  final int unreadCount;
  final bool supportsDelete;
  final bool supportsMarkRead;
  final bool fallbackLegacy;

  LazyCatMessagesSnapshot({
    List<LazyCatMessage> messages = const <LazyCatMessage>[],
    List<LazyCatTfaEntry> activeTfaCodes = const <LazyCatTfaEntry>[],
    int? unreadCount,
    this.supportsDelete = true,
    this.supportsMarkRead = true,
    this.fallbackLegacy = false,
  }) : messages = List<LazyCatMessage>.unmodifiable(messages),
       activeTfaCodes = List<LazyCatTfaEntry>.unmodifiable(activeTfaCodes),
       unreadCount =
           unreadCount ?? messages.where((item) => item.isUnread).length;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatMessagesSnapshot &&
            _listEquals.equals(other.messages, messages) &&
            _listEquals.equals(other.activeTfaCodes, activeTfaCodes) &&
            other.unreadCount == unreadCount &&
            other.supportsDelete == supportsDelete &&
            other.supportsMarkRead == supportsMarkRead &&
            other.fallbackLegacy == fallbackLegacy);
  }

  @override
  int get hashCode => Object.hash(
    _listEquals.hash(messages),
    _listEquals.hash(activeTfaCodes),
    unreadCount,
    supportsDelete,
    supportsMarkRead,
    fallbackLegacy,
  );
}

final class LazyCatNotificationEvent {
  final String boxId;
  final String appId;
  final String title;
  final String body;
  final String deeplinkUrl;
  final String reqUtf8;

  const LazyCatNotificationEvent({
    this.boxId = '',
    this.appId = '',
    this.title = '',
    this.body = '',
    this.deeplinkUrl = '',
    this.reqUtf8 = '',
  });

  factory LazyCatNotificationEvent.fromPayload(Map<String, dynamic> payload) {
    var title = _readString(payload, 'title');
    var body = _readString(payload, 'body');
    final reqUtf8 = _readString(payload, 'reqUtf8', altKey: 'req_utf8');
    if ((title.isEmpty || body.isEmpty) && reqUtf8.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(reqUtf8);
        if (decoded is Map) {
          final map = decoded.cast<String, dynamic>();
          if (title.isEmpty) {
            title = _readString(map, 'title');
          }
          if (body.isEmpty) {
            body = _readString(map, 'body', altKey: 'content');
          }
        }
      } catch (_) {}
    }
    return LazyCatNotificationEvent(
      boxId: _readString(payload, 'boxId', altKey: 'box_id'),
      appId: _readString(payload, 'appId', altKey: 'app_id'),
      title: title,
      body: body,
      deeplinkUrl: _readString(payload, 'deeplinkUrl', altKey: 'deeplink_url'),
      reqUtf8: reqUtf8,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LazyCatNotificationEvent &&
            other.boxId == boxId &&
            other.appId == appId &&
            other.title == title &&
            other.body == body &&
            other.deeplinkUrl == deeplinkUrl &&
            other.reqUtf8 == reqUtf8);
  }

  @override
  int get hashCode =>
      Object.hash(boxId, appId, title, body, deeplinkUrl, reqUtf8);
}

final class LazyCatMessageService {
  static const settingsBridgeServiceName =
      'cloud.lazycat.shell.settings.bridge';
  static const unreadMessagesPath = '/message/unread-messages';
  static const readMessagesPath = '/message/read-messages';
  static const legacyMessagesPath = '/message/messages';
  static const markAsReadPath = '/message/mark-as-read';
  static const deleteMessagePath = '/message/delete-message';
  static const noTrustDevicePath = '/message/no-trust-device';

  final LazyCatShellApi _shellApi;

  const LazyCatMessageService(this._shellApi);

  Future<LazyCatMessagesSnapshot> listBoxMessages(
    LazyCatBoxInfo box, {
    String? acceptLanguage,
    DateTime? now,
    bool includeTfa = true,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final headers = <String, String>{
      if (acceptLanguage != null && acceptLanguage.trim().isNotEmpty)
        'Accept-Language': acceptLanguage.trim(),
    };
    final unreadResp = await _postSettings(
      boxId: box.boxId,
      path: unreadMessagesPath,
      headers: headers.isEmpty ? null : headers,
      body: const <String, dynamic>{},
      timeout: timeout,
    );

    final List<LazyCatMessage> messages;
    var supportsDelete = true;
    var supportsMarkRead = true;
    var fallbackLegacy = false;

    if (unreadResp.statusCode == 404) {
      final legacyResp = await _postSettings(
        boxId: box.boxId,
        path: legacyMessagesPath,
        headers: headers.isEmpty ? null : headers,
        body: const <String, dynamic>{},
        timeout: timeout,
      );
      _ensureSuccess(legacyResp, legacyMessagesPath);
      messages = _parseMessageList(
        legacyResp.bodyAsList,
        boxId: box.boxId,
        boxName: box.boxName,
      );
      supportsDelete = false;
      supportsMarkRead = false;
      fallbackLegacy = true;
    } else {
      _ensureSuccess(unreadResp, unreadMessagesPath);
      final readResp = await _postSettings(
        boxId: box.boxId,
        path: readMessagesPath,
        headers: headers.isEmpty ? null : headers,
        body: const <String, dynamic>{},
        timeout: timeout,
      );
      _ensureSuccess(readResp, readMessagesPath);
      final unread = _parseMessageList(
        unreadResp.bodyAsList,
        boxId: box.boxId,
        boxName: box.boxName,
        forceUnread: true,
      );
      final read = _parseMessageList(
        readResp.bodyAsList,
        boxId: box.boxId,
        boxName: box.boxName,
        forceUnread: false,
      );
      messages = _mergeMessages(unread, read);
    }

    final activeTfa = includeTfa
        ? await _loadActiveTfa(
            box,
            now: now ?? DateTime.now().toUtc(),
            timeout: timeout,
          )
        : const <LazyCatTfaEntry>[];

    return LazyCatMessagesSnapshot(
      messages: messages,
      activeTfaCodes: activeTfa,
      supportsDelete: supportsDelete,
      supportsMarkRead: supportsMarkRead,
      fallbackLegacy: fallbackLegacy,
    );
  }

  Future<LazyCatMessagesSnapshot> listAllMessages(
    List<LazyCatBoxInfo> boxes, {
    String? acceptLanguage,
    DateTime? now,
    bool includeTfa = true,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final targetBoxes = boxes
        .where(
          (box) => box.boxId.isNotEmpty && box.status == LazyCatBoxStatus.ready,
        )
        .toList();
    if (targetBoxes.isEmpty) {
      return LazyCatMessagesSnapshot();
    }
    final effectiveNow = now ?? DateTime.now().toUtc();
    final snapshots = await Future.wait(
      targetBoxes.map((box) async {
        try {
          return await listBoxMessages(
            box,
            acceptLanguage: acceptLanguage,
            now: effectiveNow,
            includeTfa: includeTfa,
            timeout: timeout,
          );
        } catch (_) {
          return null;
        }
      }),
    );

    final allMessages = <LazyCatMessage>[];
    final allTfa = <LazyCatTfaEntry>[];
    var supportsDelete = false;
    var supportsMarkRead = false;
    var fallbackLegacy = false;

    for (final snapshot in snapshots) {
      if (snapshot == null) {
        continue;
      }
      allMessages.addAll(snapshot.messages);
      allTfa.addAll(snapshot.activeTfaCodes);
      if (snapshot.supportsDelete) {
        supportsDelete = true;
      }
      if (snapshot.supportsMarkRead) {
        supportsMarkRead = true;
      }
      if (snapshot.fallbackLegacy) {
        fallbackLegacy = true;
      }
    }

    allMessages.sort(_compareMessagesDesc);
    return LazyCatMessagesSnapshot(
      messages: allMessages,
      activeTfaCodes: allTfa,
      supportsDelete: supportsDelete,
      supportsMarkRead: supportsMarkRead,
      fallbackLegacy: fallbackLegacy,
    );
  }

  Future<bool> markAsRead(
    String boxId,
    int msgId, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final resp = await _postSettings(
      boxId: boxId,
      path: markAsReadPath,
      body: <String, dynamic>{'msgId': msgId},
      timeout: timeout,
    );
    _ensureSuccess(resp, markAsReadPath);
    return _readSuccessFlag(resp);
  }

  Future<int> markAllAsRead(
    String boxId,
    List<int> unreadIds, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    var count = 0;
    for (final id in unreadIds.toSet()) {
      if (await markAsRead(boxId, id, timeout: timeout)) {
        count++;
      }
    }
    return count;
  }

  Future<bool> deleteMessage(
    String boxId,
    int msgId, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final resp = await _postSettings(
      boxId: boxId,
      path: deleteMessagePath,
      body: <String, dynamic>{'msgId': msgId},
      timeout: timeout,
    );
    _ensureSuccess(resp, deleteMessagePath);
    return _readSuccessFlag(resp);
  }

  Future<bool> handleNoTrustDevice(
    String boxId,
    int msgId, {
    required bool accept,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final resp = await _postSettings(
      boxId: boxId,
      path: noTrustDevicePath,
      body: <String, dynamic>{'msgId': msgId, 'answer': accept ? 0 : 1},
      timeout: timeout,
    );
    _ensureSuccess(resp, noTrustDevicePath);
    return _readSuccessFlag(resp);
  }

  Future<LazyCatBoxHttpResponse> _postSettings({
    required String boxId,
    required String path,
    Map<String, String>? headers,
    Object? body,
    required Duration timeout,
  }) {
    return _shellApi.requestBoxHttp(
      boxId: boxId,
      target: 'box_service',
      serviceName: settingsBridgeServiceName,
      method: 'POST',
      path: path,
      headers: headers,
      body: body,
      timeout: timeout,
    );
  }

  Future<List<LazyCatTfaEntry>> _loadActiveTfa(
    LazyCatBoxInfo box, {
    required DateTime now,
    required Duration timeout,
  }) async {
    try {
      final response = await _shellApi.queryTfaList(
        box.boxId,
        timeout: timeout,
      );
      final raw = response['data'];
      if (raw is! List) {
        return const <LazyCatTfaEntry>[];
      }
      return raw
          .whereType<Map>()
          .map(
            (item) => LazyCatTfaEntry.fromJson(
              item.cast<String, dynamic>(),
              boxId: box.boxId,
              boxName: box.boxName,
            ),
          )
          .where((entry) => entry.isActive(now))
          .toList();
    } catch (_) {
      return const <LazyCatTfaEntry>[];
    }
  }

  List<LazyCatMessage> _parseMessageList(
    List<dynamic>? raw, {
    required String boxId,
    required String boxName,
    bool? forceUnread,
  }) {
    if (raw == null) {
      return const <LazyCatMessage>[];
    }
    final items = raw
        .whereType<Map>()
        .map(
          (item) => LazyCatMessage.fromJson(
            item.cast<String, dynamic>(),
            boxId: boxId,
            boxName: boxName,
            forceUnread: forceUnread,
          ),
        )
        .toList();
    items.sort(_compareMessagesDesc);
    return items;
  }

  List<LazyCatMessage> _mergeMessages(
    List<LazyCatMessage> unread,
    List<LazyCatMessage> read,
  ) {
    final byId = <int, LazyCatMessage>{};
    for (final item in read) {
      byId[item.id] = item;
    }
    for (final item in unread) {
      byId[item.id] = item;
    }
    final merged = byId.values.toList()..sort(_compareMessagesDesc);
    return merged;
  }

  void _ensureSuccess(LazyCatBoxHttpResponse resp, String path) {
    if (!resp.isSuccess) {
      throw LazyCatBridgeException(
        'Message request $path failed with HTTP ${resp.statusCode}',
        code: 'HTTP_${resp.statusCode}',
        details: resp.body ?? resp.bodyText,
      );
    }
  }

  bool _readSuccessFlag(LazyCatBoxHttpResponse resp) {
    final map = resp.bodyAsMap;
    if (map == null || !map.containsKey('success')) {
      return true;
    }
    final value = map['success'];
    if (value is bool) {
      return value;
    }
    return value.toString().toLowerCase() == 'true';
  }

  static int _compareMessagesDesc(LazyCatMessage a, LazyCatMessage b) {
    final timeA = a.createTime;
    final timeB = b.createTime;
    if (timeA != null && timeB != null) {
      final cmp = timeB.compareTo(timeA);
      if (cmp != 0) {
        return cmp;
      }
    } else if (timeA != null) {
      return -1;
    } else if (timeB != null) {
      return 1;
    }
    return b.id.compareTo(a.id);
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

DateTime? _parseEpochOrIso(Object? raw, int numericFallback) {
  if (raw is String) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final parsed = int.tryParse(trimmed);
    if (parsed != null) {
      return _fromEpoch(parsed);
    }
    return DateTime.tryParse(trimmed)?.toUtc();
  }
  return _fromEpoch(numericFallback);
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
