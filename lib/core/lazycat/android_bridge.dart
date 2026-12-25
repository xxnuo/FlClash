import 'dart:async';
import 'dart:convert';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:flutter/services.dart';

import 'bridge.dart';
import 'types.dart';

final class AndroidLazyCatBridge implements LazyCatBridge {
  static const methodChannelName = 'com.follow.clash/lazycat';
  static const eventChannelName = 'com.follow.clash/lazycat_events';

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;
  final LazyCatLogCallback _log;

  final _eventsController = StreamController<LazyCatBridgeEvent>.broadcast();
  final _unexpectedExitController = StreamController<int?>.broadcast();
  final _logsController = StreamController<String>.broadcast();

  StreamSubscription<dynamic>? _eventSubscription;
  bool _started = false;
  bool _stopping = false;
  bool _disposed = false;

  AndroidLazyCatBridge({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
    LazyCatLogCallback? onLog,
  }) : _methodChannel = methodChannel ?? const MethodChannel(methodChannelName),
       _eventChannel = eventChannel ?? const EventChannel(eventChannelName),
       _log = onLog ?? _defaultLog;

  static void _defaultLog(String message, {LogLevel level = LogLevel.info}) {
    commonPrint.log(message, logLevel: level);
  }

  @override
  Stream<LazyCatBridgeEvent> get events => _eventsController.stream;

  @override
  Stream<int?> get onUnexpectedExit => _unexpectedExitController.stream;

  @override
  Stream<String> get logLines => _logsController.stream;

  void _recordLog(String message, {LogLevel level = LogLevel.info}) {
    _log(message, level: level);
    if (!_logsController.isClosed) {
      _logsController.add(message);
    }
  }

  @override
  String? get executablePath => null;

  @override
  Future<bool> isAvailable() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>('isAvailable');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (error) {
      _recordLog(
        '[lazycat-android] isAvailable failed: ${error.message}',
        level: LogLevel.warning,
      );
      return false;
    }
  }

  @override
  Future<LazyCatBridgeState> start(LazyCatStartConfig config) async {
    if (_disposed) {
      throw StateError('AndroidLazyCatBridge is disposed');
    }
    _stopping = false;
    _ensureEventSubscription();
    try {
      final raw = await _methodChannel.invokeMethod<String>(
        'start',
        <String, Object?>{'configJson': jsonEncode(config.toJson())},
      );
      _started = true;
      return _decodeState(raw);
    } on PlatformException catch (error) {
      await _cancelEventSubscription();
      throw LazyCatBridgeException(
        error.message ?? 'Android LazyCat start failed',
        code: error.code,
        details: error.details,
      );
    } on MissingPluginException catch (error) {
      await _cancelEventSubscription();
      throw LazyCatBridgeException(
        error.message ?? 'Android LazyCat plugin is unavailable',
        code: 'PLUGIN_UNAVAILABLE',
      );
    }
  }

  @override
  Future<void> stop() async {
    _stopping = true;
    _started = false;
    await _cancelEventSubscription();
    try {
      await _methodChannel.invokeMethod<bool>('stop');
    } on MissingPluginException {
      return;
    } on PlatformException catch (error) {
      _recordLog(
        '[lazycat-android] stop failed: ${error.message}',
        level: LogLevel.warning,
      );
    } finally {
      _stopping = false;
    }
  }

  @override
  Future<LazyCatBridgeState> getState() async {
    final raw = await _invokeString('getState');
    return _decodeState(raw);
  }

  @override
  Future<bool> dispatchNetworkChanged() {
    return _invokeBool('dispatchNetworkChanged');
  }

  @override
  Future<Map<String, dynamic>> callShellApi(
    String method,
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final raw = await _invokeString(
      'callShellApi',
      arguments: <String, Object?>{
        'method': method,
        'reqJson': jsonEncode(payload),
        'timeoutMs': timeout.inMilliseconds,
      },
    );
    return _decodeJsonMap(raw, 'callShellApi');
  }

  @override
  Future<String> subscribeStream(
    String method,
    Map<String, dynamic> payload,
  ) async {
    final streamId = await _invokeString(
      'subscribeStream',
      arguments: <String, Object?>{
        'method': method,
        'reqJson': jsonEncode(payload),
      },
    );
    if (streamId.isEmpty) {
      throw const LazyCatBridgeException(
        'Empty streamId returned from subscribeStream',
        code: 'INVALID_RESPONSE',
      );
    }
    return streamId;
  }

  @override
  Future<bool> cancelStream(String streamId) {
    return _invokeBool(
      'cancelStream',
      arguments: <String, Object?>{'streamId': streamId},
    );
  }

  @override
  Future<bool> resolveEvent(String eventId, Map<String, dynamic> payload) {
    return _invokeBool(
      'resolveEvent',
      arguments: <String, Object?>{
        'eventId': eventId,
        'resultJson': jsonEncode(payload),
      },
    );
  }

  @override
  Future<bool> rejectEvent(
    String eventId, {
    required String code,
    required String message,
    Map<String, dynamic>? details,
  }) {
    final errMap = <String, dynamic>{
      'code': code,
      'message': message,
      ...?details,
    };
    return _invokeBool(
      'rejectEvent',
      arguments: <String, Object?>{
        'eventId': eventId,
        'errJson': jsonEncode(errMap),
      },
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _cancelEventSubscription();
    await _eventsController.close();
    await _unexpectedExitController.close();
    await _logsController.close();
  }

  void _ensureEventSubscription() {
    if (_eventSubscription != null || _disposed) {
      return;
    }
    _eventSubscription = _eventChannel.receiveBroadcastStream().listen(
      _handleRawEvent,
      onError: (Object error) {
        _recordLog(
          '[lazycat-android] event stream error: $error',
          level: LogLevel.warning,
        );
      },
    );
  }

  Future<void> _cancelEventSubscription() async {
    await _eventSubscription?.cancel();
    _eventSubscription = null;
  }

  void _handleRawEvent(dynamic raw) {
    if (_disposed || _eventsController.isClosed) {
      return;
    }
    try {
      final Map<String, dynamic> map;
      if (raw is String) {
        final decoded = jsonDecode(raw);
        if (decoded is! Map) {
          return;
        }
        map = decoded.cast<String, dynamic>();
      } else if (raw is Map) {
        map = raw.cast<String, dynamic>();
      } else {
        return;
      }
      final event = LazyCatBridgeEvent.fromJson(map);
      _eventsController.add(event);
      if (event.kind == 'lifecycle' &&
          event.type == 'bridge.stopped' &&
          _started &&
          !_stopping &&
          !_unexpectedExitController.isClosed) {
        _started = false;
        _unexpectedExitController.add(null);
      }
    } catch (error) {
      _recordLog(
        '[lazycat-android] failed to parse event: $error',
        level: LogLevel.warning,
      );
    }
  }

  Future<String> _invokeString(
    String method, {
    Map<String, Object?>? arguments,
  }) async {
    try {
      final result = await _methodChannel.invokeMethod<String>(
        method,
        arguments,
      );
      if (result == null) {
        throw LazyCatBridgeException(
          'Null response from Android LazyCat $method',
          code: 'INVALID_RESPONSE',
        );
      }
      return result;
    } on PlatformException catch (error) {
      throw LazyCatBridgeException(
        error.message ?? 'Android LazyCat $method failed',
        code: error.code,
        details: error.details,
      );
    } on MissingPluginException catch (error) {
      throw LazyCatBridgeException(
        error.message ?? 'Android LazyCat plugin is unavailable',
        code: 'PLUGIN_UNAVAILABLE',
      );
    }
  }

  Future<bool> _invokeBool(
    String method, {
    Map<String, Object?>? arguments,
  }) async {
    try {
      final result = await _methodChannel.invokeMethod<bool>(method, arguments);
      return result ?? false;
    } on PlatformException catch (error) {
      throw LazyCatBridgeException(
        error.message ?? 'Android LazyCat $method failed',
        code: error.code,
        details: error.details,
      );
    } on MissingPluginException catch (error) {
      throw LazyCatBridgeException(
        error.message ?? 'Android LazyCat plugin is unavailable',
        code: 'PLUGIN_UNAVAILABLE',
      );
    }
  }

  LazyCatBridgeState _decodeState(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      throw const LazyCatBridgeException(
        'Empty state JSON from Android LazyCat',
        code: 'INVALID_RESPONSE',
      );
    }
    return LazyCatBridgeState.fromJson(_decodeJsonMap(raw, 'state'));
  }

  Map<String, dynamic> _decodeJsonMap(String raw, String label) {
    final decoded = jsonDecode(raw);
    if (decoded is Map) {
      return decoded.cast<String, dynamic>();
    }
    throw LazyCatBridgeException(
      'Invalid JSON object for $label',
      code: 'INVALID_RESPONSE',
    );
  }
}
