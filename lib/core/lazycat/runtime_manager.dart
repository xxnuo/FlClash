import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:flutter/foundation.dart';

import 'bridge.dart';
import 'shell_api.dart';
import 'types.dart';

typedef LazyCatBackoffCalculator = Duration Function(int attempt);
typedef LazyCatPlatformEventHandler =
    Future<Map<String, dynamic>?> Function(LazyCatBridgeEvent event);

Duration defaultLazyCatReconnectBackoff(int attempt) {
  const delays = <Duration>[
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
    Duration(seconds: 16),
    Duration(seconds: 30),
  ];
  if (attempt <= 0) {
    return delays.first;
  }
  if (attempt >= delays.length) {
    return delays.last;
  }
  return delays[attempt];
}

final class LazyCatRuntimeManager {
  final LazyCatBridge _bridge;
  final LazyCatShellApi _shellApi;
  final LazyCatBackoffCalculator _backoffDelay;
  final List<String> _extraDomains;
  final LazyCatPlatformEventHandler? _onPlatformEvent;
  final LazyCatLogCallback _log;
  final bool _disposeBridge;

  final ValueNotifier<LazyCatRuntimeSnapshot> _snapshotNotifier;
  final _snapshotController =
      StreamController<LazyCatRuntimeSnapshot>.broadcast();

  StreamSubscription<LazyCatBridgeEvent>? _eventsSub;
  StreamSubscription<int?>? _exitSub;
  Timer? _reconnectTimer;
  LazyCatStartConfig? _activeConfig;
  Future<void>? _inFlightStart;
  String? _boxEventsStreamId;
  int _generation = 0;
  int _reconnectAttempt = 0;
  bool _desiredRunning = false;
  bool _disposed = false;

  LazyCatRuntimeManager({
    required LazyCatBridge bridge,
    LazyCatShellApi? shellApi,
    LazyCatBackoffCalculator? backoffDelay,
    List<String> extraDomains = const <String>[],
    LazyCatPlatformEventHandler? onPlatformEvent,
    LazyCatLogCallback? onLog,
    bool disposeBridge = true,
  }) : _bridge = bridge,
       _shellApi = shellApi ?? LazyCatShellApi(bridge),
       _backoffDelay = backoffDelay ?? defaultLazyCatReconnectBackoff,
       _extraDomains = List<String>.unmodifiable(extraDomains),
       _onPlatformEvent = onPlatformEvent,
       _log = onLog ?? _defaultLog,
       _disposeBridge = disposeBridge,
       _snapshotNotifier = ValueNotifier<LazyCatRuntimeSnapshot>(
         LazyCatRuntimeSnapshot(
           domains: collectLazyCatDomains(
             const <LazyCatBoxInfo>[],
             extraDomains: extraDomains,
           ),
           bypassExecutable: bridge.executablePath,
         ),
       ) {
    _eventsSub = _bridge.events.listen(_handleBridgeEvent);
    _exitSub = _bridge.onUnexpectedExit.listen(_handleUnexpectedExit);
  }

  static void _defaultLog(String message, {LogLevel level = LogLevel.info}) {
    commonPrint.log(message, logLevel: level);
  }

  ValueListenable<LazyCatRuntimeSnapshot> get snapshotListenable =>
      _snapshotNotifier;

  LazyCatRuntimeSnapshot get snapshot => _snapshotNotifier.value;

  Stream<LazyCatRuntimeSnapshot> get snapshots => _snapshotController.stream;

  Future<bool> checkAvailability() async {
    final available = await _bridge.isAvailable();
    if (!_disposed) {
      _publish(
        snapshot.copyWith(
          available: available,
          bypassExecutable: _bridge.executablePath,
          clearBypassExecutable: _bridge.executablePath == null,
        ),
      );
    }
    return available;
  }

  Future<void> start(LazyCatStartConfig config) async {
    if (_disposed) {
      throw StateError('LazyCatRuntimeManager is disposed');
    }
    if (_desiredRunning && _activeConfig == config) {
      if (snapshot.phase == LazyCatRuntimePhase.running) {
        return;
      }
      final inFlight = _inFlightStart;
      if (inFlight != null) {
        return inFlight;
      }
    }

    _desiredRunning = true;
    _activeConfig = config;
    _cancelReconnectTimer();
    _reconnectAttempt = 0;
    final generation = ++_generation;

    final operation = _startInternal(config, generation, isReconnect: false);
    _inFlightStart = operation;
    try {
      await operation;
    } finally {
      if (identical(_inFlightStart, operation)) {
        _inFlightStart = null;
      }
    }
  }

  Future<void> stop() async {
    _desiredRunning = false;
    _cancelReconnectTimer();
    _reconnectAttempt = 0;
    _generation++;
    _boxEventsStreamId = null;

    try {
      await _bridge.stop();
    } catch (error) {
      _log('[lazycat] stop error: $error', level: LogLevel.warning);
    }

    if (!_disposed) {
      _publish(
        snapshot.copyWith(
          phase: LazyCatRuntimePhase.stopped,
          clearState: true,
          boxes: const <LazyCatBoxInfo>[],
          domains: collectLazyCatDomains(
            const <LazyCatBoxInfo>[],
            extraDomains: _extraDomains,
          ),
          clearLastError: true,
        ),
      );
    }
  }

  Future<bool> dispatchNetworkChanged() async {
    if (_disposed || snapshot.phase != LazyCatRuntimePhase.running) {
      return false;
    }
    return _bridge.dispatchNetworkChanged();
  }

  Future<List<LazyCatBoxInfo>> refreshBoxes() async {
    final boxes = await _shellApi.queryBoxList();
    if (!_disposed && _desiredRunning) {
      _publish(
        snapshot.copyWith(
          boxes: boxes,
          domains: collectLazyCatDomains(boxes, extraDomains: _extraDomains),
        ),
      );
    }
    return boxes;
  }

  Future<LazyCatBoxInfo> login({
    required String boxNameOrId,
    required String userName,
    required String userPasswd,
    bool asDefaultBox = true,
    int maxWaitSeconds = 60,
    String? tfaCode,
  }) async {
    final result = await _shellApi.firstLogin(
      boxNameOrId: boxNameOrId,
      userName: userName,
      userPasswd: userPasswd,
      asDefaultBox: asDefaultBox,
      maxWaitSeconds: maxWaitSeconds,
      tfaCode: tfaCode,
    );
    if (!result.requiresTfa && !_disposed && _desiredRunning) {
      final updatedBoxes = LazyCatBoxEvent.applyToBoxes(
        snapshot.boxes,
        LazyCatBoxEvent(stateBox: result),
      );
      _publish(
        snapshot.copyWith(
          boxes: updatedBoxes,
          domains: collectLazyCatDomains(
            updatedBoxes,
            extraDomains: _extraDomains,
          ),
        ),
      );
    }
    return result;
  }

  Future<void> setDefaultBox(String id) async {
    await _shellApi.setDefaultBox(id);
    await _refreshBoxesQuietly();
  }

  Future<void> setBoxEnabled(String id, bool enabled) async {
    await _shellApi.setBoxEnabled(id, enabled);
    await _refreshBoxesQuietly();
  }

  Future<void> logoutBox(
    String boxNameOrId, {
    bool keepUid = false,
    bool keepPassword = false,
  }) async {
    await _shellApi.logoutBox(
      boxNameOrId,
      keepUid: keepUid,
      keepPassword: keepPassword,
    );
    await _refreshBoxesQuietly();
  }

  Future<void> deleteBox(String id) async {
    await _shellApi.deleteBox(id);
    await _refreshBoxesQuietly();
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _desiredRunning = false;
    _cancelReconnectTimer();
    _generation++;
    await _eventsSub?.cancel();
    await _exitSub?.cancel();
    _eventsSub = null;
    _exitSub = null;
    try {
      await _bridge.stop();
    } catch (_) {}
    if (_disposeBridge) {
      await _bridge.dispose();
    }
    _snapshotNotifier.dispose();
    await _snapshotController.close();
  }

  Future<void> _startInternal(
    LazyCatStartConfig config,
    int generation, {
    required bool isReconnect,
  }) async {
    if (_isStale(generation)) {
      return;
    }
    _publish(
      snapshot.copyWith(
        phase: isReconnect
            ? LazyCatRuntimePhase.reconnecting
            : LazyCatRuntimePhase.starting,
        clearLastError: !isReconnect,
      ),
    );

    final available = await _bridge.isAvailable();
    if (_isStale(generation)) {
      return;
    }
    if (!available) {
      const error = LazyCatBridgeException(
        'LazyCat bridge is unavailable',
        code: 'UNAVAILABLE',
      );
      _publish(
        snapshot.copyWith(
          phase: LazyCatRuntimePhase.error,
          available: false,
          clearState: true,
          lastError: error.message,
        ),
      );
      if (!isReconnect) {
        throw error;
      }
      return;
    }

    final LazyCatBridgeState state;
    try {
      state = await _bridge.start(config);
    } catch (error) {
      if (_isStale(generation)) {
        return;
      }
      _publish(
        snapshot.copyWith(
          phase: isReconnect
              ? LazyCatRuntimePhase.reconnecting
              : LazyCatRuntimePhase.error,
          available: true,
          clearState: true,
          lastError: error.toString(),
        ),
      );
      rethrow;
    }

    if (_isStale(generation)) {
      try {
        await _bridge.stop();
      } catch (_) {}
      return;
    }

    _reconnectAttempt = 0;
    _publish(
      snapshot.copyWith(
        phase: LazyCatRuntimePhase.running,
        state: state,
        available: true,
        bypassExecutable: _bridge.executablePath,
        clearBypassExecutable: _bridge.executablePath == null,
        clearLastError: true,
      ),
    );

    await _syncBoxesAndSubscribe(generation);
  }

  Future<void> _syncBoxesAndSubscribe(int generation) async {
    try {
      final boxes = await _shellApi.queryBoxList();
      if (_isStale(generation)) {
        return;
      }
      _publish(
        snapshot.copyWith(
          boxes: boxes,
          domains: collectLazyCatDomains(boxes, extraDomains: _extraDomains),
        ),
      );
    } catch (error) {
      _log(
        '[lazycat] initial queryBoxList failed: $error',
        level: LogLevel.warning,
      );
    }

    if (_isStale(generation)) {
      return;
    }

    try {
      final streamId = await _shellApi.subscribeAllBoxEvents();
      if (_isStale(generation)) {
        try {
          await _bridge.cancelStream(streamId);
        } catch (_) {}
        return;
      }
      _boxEventsStreamId = streamId;
    } catch (error) {
      _log(
        '[lazycat] subscribeAllBoxEvents failed: $error',
        level: LogLevel.warning,
      );
    }
  }

  Future<void> _refreshBoxesQuietly() async {
    if (_disposed || !_desiredRunning) {
      return;
    }
    try {
      await refreshBoxes();
    } catch (error) {
      _log('[lazycat] refreshBoxes failed: $error', level: LogLevel.warning);
    }
  }

  void _handleBridgeEvent(LazyCatBridgeEvent event) {
    if (_disposed) {
      return;
    }
    if (event.kind == 'stream' &&
        event.streamId != null &&
        event.streamId == _boxEventsStreamId) {
      if (event.type == 'stream.data') {
        final boxEvent = _shellApi.parseBoxEvent(event);
        if (boxEvent != null) {
          final nextBoxes = LazyCatBoxEvent.applyToBoxes(
            snapshot.boxes,
            boxEvent,
          );
          _publish(
            snapshot.copyWith(
              boxes: nextBoxes,
              domains: collectLazyCatDomains(
                nextBoxes,
                extraDomains: _extraDomains,
              ),
            ),
          );
        }
      } else if (event.type == 'stream.end' || event.type == 'stream.error') {
        _boxEventsStreamId = null;
      }
    }

    if (event.requiresReply) {
      unawaited(_handleReplyRequiredEvent(event));
    }
  }

  Future<void> _handleReplyRequiredEvent(LazyCatBridgeEvent event) async {
    try {
      final handler = _onPlatformEvent;
      if (handler != null) {
        final reply = await handler(event);
        if (reply != null) {
          await _bridge.resolveEvent(event.id, reply);
          return;
        }
      }
      // Reject promptly so hportal does not stall for its 30s reply timeout.
      await _bridge.rejectEvent(
        event.id,
        code: 'UNSUPPORTED',
        message: 'unsupported',
      );
    } catch (error) {
      _log(
        '[lazycat] failed to reply to event ${event.id}: $error',
        level: LogLevel.warning,
      );
    }
  }

  void _handleUnexpectedExit(int? exitCode) {
    if (_disposed || !_desiredRunning) {
      return;
    }
    _boxEventsStreamId = null;
    final detail = exitCode == null
        ? 'LazyCat bridge exited unexpectedly'
        : 'LazyCat bridge exited unexpectedly (code: $exitCode)';
    _publish(
      snapshot.copyWith(
        phase: LazyCatRuntimePhase.reconnecting,
        clearState: true,
        lastError: detail,
      ),
    );
    _scheduleReconnect(_generation);
  }

  void _scheduleReconnect(int generation) {
    if (_isStale(generation)) {
      return;
    }
    _cancelReconnectTimer();
    final delay = _backoffDelay(_reconnectAttempt);
    _reconnectAttempt++;
    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      unawaited(_attemptReconnect(generation));
    });
  }

  Future<void> _attemptReconnect(int generation) async {
    if (_isStale(generation)) {
      return;
    }
    final config = _activeConfig;
    if (config == null) {
      return;
    }
    try {
      await _startInternal(config, generation, isReconnect: true);
    } catch (error) {
      if (_isStale(generation)) {
        return;
      }
      _log(
        '[lazycat] reconnect attempt failed: $error',
        level: LogLevel.warning,
      );
      _scheduleReconnect(generation);
    }
  }

  void _cancelReconnectTimer() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  bool _isStale(int generation) {
    return _disposed || !_desiredRunning || generation != _generation;
  }

  void _publish(LazyCatRuntimeSnapshot next) {
    if (_disposed || _snapshotNotifier.value == next) {
      return;
    }
    _snapshotNotifier.value = next;
    if (!_snapshotController.isClosed) {
      _snapshotController.add(next);
    }
  }
}
