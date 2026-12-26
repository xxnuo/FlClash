import 'dart:async';
import 'dart:collection';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:flutter/foundation.dart';

import 'bridge.dart';
import 'log_upload.dart';
import 'messages.dart';
import 'shell_api.dart';
import 'tfa.dart';
import 'types.dart';

const _maxRuntimeLogLines = 300;
const _maxBoxLogLines = 200;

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
  final _tfaPromptController =
      StreamController<LazyCatIncomingTfaPrompt>.broadcast();
  final _closedDialogController = StreamController<int>.broadcast();
  final _notificationController =
      StreamController<LazyCatNotificationEvent>.broadcast();
  final _runtimeLogs = Queue<String>();
  final _boxLogs = <String, Queue<String>>{};

  StreamSubscription<LazyCatBridgeEvent>? _eventsSub;
  StreamSubscription<int?>? _exitSub;
  StreamSubscription<String>? _logsSub;
  Timer? _reconnectTimer;
  LazyCatStartConfig? _activeConfig;
  Future<void>? _inFlightStart;
  String? _boxEventsStreamId;
  int _generation = 0;
  int _reconnectAttempt = 0;
  int _nextDialogId = 1;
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
    _logsSub = _bridge.logLines.listen(_appendBridgeLog);
  }

  static void _defaultLog(String message, {LogLevel level = LogLevel.info}) {
    commonPrint.log(message, logLevel: level);
  }

  LazyCatBridge get bridge => _bridge;

  LazyCatShellApi get shellApi => _shellApi;

  String? get activeConfigDir => _activeConfig?.appConfigDir;

  Stream<LazyCatIncomingTfaPrompt> get tfaPrompts =>
      _tfaPromptController.stream;

  Stream<int> get closedDialogs => _closedDialogController.stream;

  Stream<LazyCatNotificationEvent> get notifications =>
      _notificationController.stream;

  Stream<LazyCatBridgeEvent> get bridgeEvents => _bridge.events;

  List<String> get recentLogs => List<String>.unmodifiable(_runtimeLogs);

  void dismissTfaPrompt(int dialogId) {
    if (_disposed) {
      return;
    }
    final remaining = snapshot.activeTfaPrompts
        .where((prompt) => prompt.dialogId != dialogId)
        .toList();
    if (remaining.length == snapshot.activeTfaPrompts.length) {
      return;
    }
    _publish(snapshot.copyWith(activeTfaPrompts: remaining));
  }

  String buildDiagnosticSummary({String? appVersion}) {
    return buildLazyCatDiagnosticSummary(
      snapshot,
      _runtimeLogs,
      appVersion: appVersion,
    );
  }

  Future<String> readBoxDiagnosticLogs(
    LazyCatBoxInfo box, {
    int maxRizhiLines = 120,
  }) async {
    final sections = <String>[];
    final boxLabel = box.boxName.isNotEmpty ? box.boxName : box.identityKey;
    final idSuffix = box.boxId.isNotEmpty ? ' (${box.boxId})' : '';
    final metadata = <String>[
      'Box: $boxLabel$idSuffix',
      if (box.boxDomain.isNotEmpty) 'Domain: ${box.boxDomain}',
      'Status: ${box.status.name}',
      'Online: ${box.boxOnline}',
      if (box.connType.isNotEmpty) 'Connection: ${box.connType}',
      if (box.boxVirtualIp.isNotEmpty) 'Virtual IP: ${box.boxVirtualIp}',
      if (box.loginUser.isNotEmpty) 'User: ${box.loginUser}',
      if (box.isDefaultBox) 'Default: true',
      if (box.failedStatus.isNotEmpty) 'Failed Status: ${box.failedStatus}',
      if (box.statusReason.isNotEmpty) 'Status Reason: ${box.statusReason}',
    ];
    sections.add('=== Box Summary ===\n${metadata.join('\n')}');

    final boxHistory = _boxLogs[box.identityKey];
    if (boxHistory != null && boxHistory.isNotEmpty) {
      sections.add('=== Box Events ===\n${boxHistory.join('\n')}');
    }

    if (_runtimeLogs.isNotEmpty) {
      sections.add('=== Bridge Logs ===\n${_runtimeLogs.join('\n')}');
    }

    final rizhiTail = await readLazyCatRizhiTail(
      _activeConfig?.appConfigDir ?? '',
      maxLines: maxRizhiLines,
    );
    if (rizhiTail.isNotEmpty) {
      sections.add('=== Sidecar File Logs ===\n$rizhiTail');
    }

    return sections.join('\n\n');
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
      _recordRuntimeLog(
        '[lazycat] stop error: $error',
        level: LogLevel.warning,
      );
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
          activeTfaPrompts: const <LazyCatIncomingTfaPrompt>[],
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
      _recordBoxUpdates(snapshot.boxes, boxes);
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
      _recordBoxUpdates(snapshot.boxes, updatedBoxes);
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
    await _logsSub?.cancel();
    _eventsSub = null;
    _exitSub = null;
    _logsSub = null;
    try {
      await _bridge.stop();
    } catch (_) {}
    if (_disposeBridge) {
      await _bridge.dispose();
    }
    _snapshotNotifier.dispose();
    await _snapshotController.close();
    await _tfaPromptController.close();
    await _closedDialogController.close();
    await _notificationController.close();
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
      _recordBoxUpdates(snapshot.boxes, boxes);
      _publish(
        snapshot.copyWith(
          boxes: boxes,
          domains: collectLazyCatDomains(boxes, extraDomains: _extraDomains),
        ),
      );
    } catch (error) {
      _recordRuntimeLog(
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
      _recordRuntimeLog(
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
      _recordRuntimeLog(
        '[lazycat] refreshBoxes failed: $error',
        level: LogLevel.warning,
      );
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
          _recordBoxUpdates(snapshot.boxes, nextBoxes);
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
    } else {
      _handleBuiltInPlatformEvent(event);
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
      final builtInReply = _handleBuiltInPlatformEvent(event);
      if (builtInReply != null) {
        await _bridge.resolveEvent(event.id, builtInReply);
        return;
      }
      // Reject promptly so hportal does not stall for its 30s reply timeout.
      await _bridge.rejectEvent(
        event.id,
        code: 'UNSUPPORTED',
        message: 'unsupported',
      );
    } catch (error) {
      _recordRuntimeLog(
        '[lazycat] failed to reply to event ${event.id}: $error',
        level: LogLevel.warning,
      );
    }
  }

  Map<String, dynamic>? _handleBuiltInPlatformEvent(LazyCatBridgeEvent event) {
    final payload = event.payload ?? const <String, dynamic>{};
    switch (event.type) {
      case 'ui.showTFA':
        final dialogId = _nextDialogId++;
        final tfaCode =
            (payload['tfaCode'] ?? payload['tfa_code'] ?? payload['code'] ?? '')
                .toString();
        final boxName = (payload['boxName'] ?? payload['box_name'] ?? '')
            .toString();
        final prompt = LazyCatIncomingTfaPrompt(
          dialogId: dialogId,
          tfaCode: tfaCode,
          boxName: boxName,
          receivedAt: DateTime.now().toUtc(),
        );
        _publish(
          snapshot.copyWith(
            activeTfaPrompts: <LazyCatIncomingTfaPrompt>[
              ...snapshot.activeTfaPrompts,
              prompt,
            ],
          ),
        );
        if (!_tfaPromptController.isClosed) {
          _tfaPromptController.add(prompt);
        }
        return <String, dynamic>{'dialogId': dialogId};
      case 'ui.closeDialog':
        final rawId = payload['dialogId'] ?? payload['dialog_id'];
        final dialogId = rawId is int
            ? rawId
            : (rawId is num
                  ? rawId.toInt()
                  : int.tryParse(rawId?.toString() ?? ''));
        if (dialogId != null) {
          dismissTfaPrompt(dialogId);
          if (!_closedDialogController.isClosed) {
            _closedDialogController.add(dialogId);
          }
        }
        return const <String, dynamic>{};
      case 'notification.notify':
        final notification = LazyCatNotificationEvent.fromPayload(payload);
        if (!_notificationController.isClosed) {
          _notificationController.add(notification);
        }
        return const <String, dynamic>{};
      default:
        return null;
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
    _recordRuntimeLog('[lazycat] $detail', level: LogLevel.warning);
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
      _recordRuntimeLog(
        '[lazycat] reconnect attempt failed: $error',
        level: LogLevel.warning,
      );
      _scheduleReconnect(generation);
    }
  }

  void _appendBridgeLog(String line) {
    if (_disposed || line.trim().isEmpty) {
      return;
    }
    _runtimeLogs.addLast(line);
    while (_runtimeLogs.length > _maxRuntimeLogLines) {
      _runtimeLogs.removeFirst();
    }
  }

  void _recordRuntimeLog(String message, {LogLevel level = LogLevel.info}) {
    _log(message, level: level);
    _appendBridgeLog('[${_formatTimestamp(DateTime.now())}] $message');
  }

  void _recordBoxUpdates(
    List<LazyCatBoxInfo> previous,
    List<LazyCatBoxInfo> next,
  ) {
    final prevByKey = <String, LazyCatBoxInfo>{
      for (final box in previous)
        if (box.identityKey.isNotEmpty) box.identityKey: box,
    };
    final now = _formatTimestamp(DateTime.now());
    for (final box in next) {
      final key = box.identityKey;
      if (key.isEmpty) {
        continue;
      }
      final prev = prevByKey[key];
      final changed =
          prev == null ||
          prev.status != box.status ||
          prev.statusReason != box.statusReason ||
          prev.failedStatus != box.failedStatus ||
          prev.boxOnline != box.boxOnline ||
          prev.connType != box.connType ||
          prev.boxVirtualIp != box.boxVirtualIp;
      if (!changed) {
        continue;
      }
      final parts = <String>[
        'status=${box.status.name}',
        'online=${box.boxOnline}',
        if (box.connType.isNotEmpty) 'conn=${box.connType}',
        if (box.boxVirtualIp.isNotEmpty) 'vip=${box.boxVirtualIp}',
        if (box.failedStatus.isNotEmpty) 'failed=${box.failedStatus}',
        if (box.statusReason.isNotEmpty) 'reason=${box.statusReason}',
      ];
      final queue = _boxLogs.putIfAbsent(key, Queue<String>.new);
      queue.addLast('[$now] ${parts.join(' | ')}');
      while (queue.length > _maxBoxLogLines) {
        queue.removeFirst();
      }
    }
  }

  static String _formatTimestamp(DateTime time) {
    return '${time.year.toString().padLeft(4, '0')}-'
        '${time.month.toString().padLeft(2, '0')}-'
        '${time.day.toString().padLeft(2, '0')} '
        '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}:'
        '${time.second.toString().padLeft(2, '0')}';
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
