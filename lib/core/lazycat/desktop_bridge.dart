import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:path/path.dart' as p;

import 'bridge.dart';
import 'types.dart';

const _maxBridgeLogLines = 300;

typedef LazyCatProcessStarter =
    Future<Process> Function(
      String executable,
      List<String> arguments, {
      String? workingDirectory,
      Map<String, String>? environment,
    });

typedef LazyCatChmodRunner = Future<void> Function(String path);

final class DesktopLazyCatBridge implements LazyCatBridge {
  final String? _explicitSidecarPath;
  final String? Function() _resolveSidecarPath;
  final LazyCatProcessStarter _startProcess;
  final bool Function(String path) _fileExists;
  final LazyCatChmodRunner _chmod0700;
  final Duration _readyTimeout;
  final Duration _commandTimeout;
  final Duration _stopGraceTimeout;
  final Duration _sigtermGraceTimeout;
  final LazyCatLogCallback _log;
  final void Function(String line)? _onBridgeLog;
  final bool _isPosix;

  final _eventsController = StreamController<LazyCatBridgeEvent>.broadcast();
  final _unexpectedExitController = StreamController<int?>.broadcast();
  final _logsController = StreamController<String>.broadcast();
  final _logBuffer = Queue<String>();
  final _pending = <String, Completer<Object?>>{};

  Process? _process;
  String? _activeExecutablePath;
  StreamSubscription<String>? _stdoutSub;
  StreamSubscription<String>? _stderrSub;
  Completer<LazyCatBridgeState>? _readyCompleter;
  Future<void> _stdinQueue = Future<void>.value();
  Future<void>? _stopInFlight;
  int _nextRequestId = 0;
  bool _stopping = false;
  bool _disposed = false;

  DesktopLazyCatBridge({
    String? sidecarPath,
    String? Function()? resolveSidecarPath,
    LazyCatProcessStarter? startProcess,
    bool Function(String path)? fileExists,
    LazyCatChmodRunner? chmod0700,
    Duration readyTimeout = const Duration(seconds: 15),
    Duration commandTimeout = const Duration(seconds: 15),
    Duration stopGraceTimeout = const Duration(seconds: 2),
    Duration sigtermGraceTimeout = const Duration(seconds: 2),
    LazyCatLogCallback? onLog,
    void Function(String line)? onBridgeLog,
    bool? isPosix,
  }) : _explicitSidecarPath = sidecarPath,
       _resolveSidecarPath = resolveSidecarPath ?? resolveLazyCatSidecarPath,
       _startProcess = startProcess ?? _defaultStartProcess,
       _fileExists = fileExists ?? ((String path) => File(path).existsSync()),
       _chmod0700 = chmod0700 ?? _defaultChmod0700,
       _readyTimeout = readyTimeout,
       _commandTimeout = commandTimeout,
       _stopGraceTimeout = stopGraceTimeout,
       _sigtermGraceTimeout = sigtermGraceTimeout,
       _log = onLog ?? _defaultLog,
       _onBridgeLog = onBridgeLog,
       _isPosix = isPosix ?? (Platform.isLinux || Platform.isMacOS);

  static Future<Process> _defaultStartProcess(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
  }) {
    return Process.start(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      environment: environment,
    );
  }

  static Future<void> _defaultChmod0700(String path) async {
    await Process.run('chmod', <String>['700', path]);
  }

  static void _defaultLog(String message, {LogLevel level = LogLevel.info}) {
    commonPrint.log(message, logLevel: level);
  }

  @override
  Stream<LazyCatBridgeEvent> get events => _eventsController.stream;

  @override
  Stream<int?> get onUnexpectedExit => _unexpectedExitController.stream;

  @override
  Stream<String> get logLines => _logsController.stream;

  List<String> get recentLogs => List<String>.unmodifiable(_logBuffer);

  void _recordLog(String message, {LogLevel level = LogLevel.info}) {
    _log(message, level: level);
    final now = DateTime.now();
    final timestamp =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}:'
        '${now.second.toString().padLeft(2, '0')}';
    final entry = '[$timestamp] $message';
    _logBuffer.addLast(entry);
    while (_logBuffer.length > _maxBridgeLogLines) {
      _logBuffer.removeFirst();
    }
    _onBridgeLog?.call(entry);
    if (!_logsController.isClosed) {
      _logsController.add(entry);
    }
  }

  @override
  String? get executablePath =>
      _activeExecutablePath ?? _explicitSidecarPath ?? _resolveSidecarPath();

  @override
  Future<bool> isAvailable() async {
    final path = executablePath;
    if (path == null || path.isEmpty) {
      return false;
    }
    return _fileExists(path);
  }

  @override
  Future<LazyCatBridgeState> start(LazyCatStartConfig config) async {
    if (_disposed) {
      throw StateError('DesktopLazyCatBridge is disposed');
    }
    if (_process != null || _stopInFlight != null) {
      await stop();
    }

    final binaryPath = _explicitSidecarPath ?? _resolveSidecarPath();
    if (binaryPath == null || binaryPath.isEmpty || !_fileExists(binaryPath)) {
      throw const LazyCatBridgeException(
        'LazyCat sidecar executable not found',
        code: 'SIDECAR_NOT_FOUND',
      );
    }

    await _prepareAppConfigDir(config.appConfigDir);

    final process = await _startProcess(binaryPath, const <String>[
      '-config-stdin',
    ]);
    _process = process;
    _activeExecutablePath = binaryPath;
    _stopping = false;
    _stdinQueue = Future<void>.value();
    final readyCompleter = Completer<LazyCatBridgeState>();
    _readyCompleter = readyCompleter;

    unawaited(process.stdin.done.catchError((Object _) {}));

    _stdoutSub = utf8.decoder
        .bind(process.stdout)
        .transform(const LineSplitter())
        .listen(
          _handleStdoutLine,
          onError: (Object error) {
            _recordLog(
              '[lazycat-sidecar] stdout error: $error',
              level: LogLevel.warning,
            );
          },
        );
    _stderrSub = utf8.decoder
        .bind(process.stderr)
        .transform(const LineSplitter())
        .listen(
          (String line) {
            if (line.isNotEmpty) {
              _recordLog('[lazycat-sidecar] $line', level: LogLevel.warning);
            }
          },
          onError: (Object error) {
            _recordLog(
              '[lazycat-sidecar] stderr error: $error',
              level: LogLevel.warning,
            );
          },
        );

    unawaited(
      process.exitCode.then((int exitCode) {
        _handleProcessExit(process, exitCode);
      }),
    );

    try {
      await _writeLine(process, jsonEncode(config.toJson()));
      final state = await readyCompleter.future.timeout(_readyTimeout);
      return state;
    } catch (error) {
      await stop();
      if (error is LazyCatBridgeException) {
        rethrow;
      }
      throw LazyCatBridgeException(
        'LazyCat sidecar failed to become ready: $error',
        code: 'START_FAILED',
      );
    }
  }

  @override
  Future<void> stop() {
    final inFlight = _stopInFlight;
    if (inFlight != null) {
      return inFlight;
    }
    final operation = _stopInternal();
    _stopInFlight = operation;
    return operation.whenComplete(() {
      if (identical(_stopInFlight, operation)) {
        _stopInFlight = null;
      }
    });
  }

  Future<void> _stopInternal() async {
    final process = _process;
    if (process == null) {
      _failPending('LazyCat sidecar stopped');
      return;
    }
    _stopping = true;

    try {
      await _sendCommand(
        'stop',
        timeout: _stopGraceTimeout,
        allowDuringStop: true,
      );
    } catch (_) {}

    try {
      await _stdinQueue.catchError((Object _) {});
      await process.stdin.close();
    } catch (_) {}

    var exited = await _waitForExit(process, const Duration(milliseconds: 100));
    if (!exited) {
      process.kill(ProcessSignal.sigterm);
      exited = await _waitForExit(process, _sigtermGraceTimeout);
    }
    if (!exited) {
      process.kill(ProcessSignal.sigkill);
      await _waitForExit(process, const Duration(seconds: 1));
    }

    await _cleanupProcess(process);
    _stopping = false;
  }

  Future<bool> _waitForExit(Process process, Duration timeout) async {
    try {
      await process.exitCode.timeout(timeout);
      return true;
    } on TimeoutException {
      return false;
    }
  }

  Future<void> _cleanupProcess(Process process) async {
    if (identical(_process, process)) {
      _process = null;
    }
    await _stdoutSub?.cancel();
    await _stderrSub?.cancel();
    _stdoutSub = null;
    _stderrSub = null;
    final ready = _readyCompleter;
    _readyCompleter = null;
    if (ready != null && !ready.isCompleted) {
      ready.completeError(
        const LazyCatBridgeException(
          'LazyCat sidecar stopped before ready',
          code: 'STOPPED',
        ),
      );
    }
    _failPending('LazyCat sidecar stopped');
  }

  void _handleProcessExit(Process process, int exitCode) {
    if (!identical(_process, process)) {
      return;
    }
    final unexpected = !_stopping && !_disposed;
    _process = null;
    if (_stdoutSub != null) {
      unawaited(_stdoutSub!.cancel());
      _stdoutSub = null;
    }
    if (_stderrSub != null) {
      unawaited(_stderrSub!.cancel());
      _stderrSub = null;
    }
    final ready = _readyCompleter;
    _readyCompleter = null;
    if (ready != null && !ready.isCompleted) {
      ready.completeError(
        LazyCatBridgeException(
          'LazyCat sidecar exited before ready (code: $exitCode)',
          code: 'PROCESS_EXITED',
        ),
      );
    }
    _failPending('LazyCat sidecar exited (code: $exitCode)');
    _recordLog(
      '[lazycat-sidecar] process exited (code: $exitCode)',
      level: unexpected ? LogLevel.warning : LogLevel.info,
    );
    if (unexpected && !_unexpectedExitController.isClosed) {
      _unexpectedExitController.add(exitCode);
    }
  }

  @override
  Future<LazyCatBridgeState> getState() async {
    final data = await _sendCommand('get_state');
    if (data is Map) {
      return LazyCatBridgeState.fromJson(data.cast<String, dynamic>());
    }
    throw const LazyCatBridgeException(
      'Invalid get_state response payload',
      code: 'INVALID_RESPONSE',
    );
  }

  @override
  Future<bool> dispatchNetworkChanged() async {
    await _sendCommand('network_changed');
    return true;
  }

  @override
  Future<Map<String, dynamic>> callShellApi(
    String method,
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final data = await _sendCommand(
      'call_shellapi',
      fields: <String, dynamic>{
        'method': method,
        'payload': payload,
        'timeoutMs': timeout.inMilliseconds,
      },
      timeout: timeout + const Duration(seconds: 5),
    );
    if (data is Map) {
      return data.cast<String, dynamic>();
    }
    throw const LazyCatBridgeException(
      'Invalid call_shellapi response payload',
      code: 'INVALID_RESPONSE',
    );
  }

  @override
  Future<String> subscribeStream(
    String method,
    Map<String, dynamic> payload,
  ) async {
    final data = await _sendCommand(
      'subscribe_stream',
      fields: <String, dynamic>{'method': method, 'payload': payload},
    );
    if (data is Map && data['streamId'] != null) {
      return data['streamId'].toString();
    }
    throw const LazyCatBridgeException(
      'Invalid subscribe_stream response payload',
      code: 'INVALID_RESPONSE',
    );
  }

  @override
  Future<bool> cancelStream(String streamId) async {
    await _sendCommand(
      'cancel_stream',
      fields: <String, dynamic>{'streamId': _encodeNumericOrString(streamId)},
    );
    return true;
  }

  @override
  Future<bool> resolveEvent(
    String eventId,
    Map<String, dynamic> payload,
  ) async {
    await _sendCommand(
      'resolve_event',
      fields: <String, dynamic>{
        'eventId': _encodeNumericOrString(eventId),
        'payload': payload,
      },
    );
    return true;
  }

  @override
  Future<bool> rejectEvent(
    String eventId, {
    required String code,
    required String message,
    Map<String, dynamic>? details,
  }) async {
    await _sendCommand(
      'reject_event',
      fields: <String, dynamic>{
        'eventId': _encodeNumericOrString(eventId),
        'payload': <String, dynamic>{
          'code': code,
          'message': message,
          ...?details,
        },
      },
    );
    return true;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await stop();
    await _eventsController.close();
    await _unexpectedExitController.close();
    await _logsController.close();
  }

  Future<void> _prepareAppConfigDir(String appConfigDir) async {
    final dir = Directory(appConfigDir);
    await dir.create(recursive: true);
    await Directory(p.join(appConfigDir, 'rizhi')).create(recursive: true);
    if (_isPosix) {
      try {
        await _chmod0700(appConfigDir);
      } catch (error) {
        _recordLog(
          '[lazycat-sidecar] chmod 0700 failed for $appConfigDir: $error',
          level: LogLevel.warning,
        );
      }
    }
  }

  Future<Object?> _sendCommand(
    String op, {
    Map<String, dynamic>? fields,
    Duration? timeout,
    bool allowDuringStop = false,
  }) async {
    final process = _process;
    if (process == null || _disposed || (_stopping && !allowDuringStop)) {
      throw const LazyCatBridgeException(
        'LazyCat sidecar is not running',
        code: 'NOT_RUNNING',
      );
    }

    final id = (++_nextRequestId).toString();
    final completer = Completer<Object?>();
    _pending[id] = completer;

    final request = <String, dynamic>{'id': id, 'op': op, ...?fields};
    try {
      await _writeLine(process, jsonEncode(request));
      return await completer.future.timeout(timeout ?? _commandTimeout);
    } on TimeoutException {
      _pending.remove(id);
      throw LazyCatBridgeException(
        'LazyCat sidecar command timed out: $op',
        code: 'TIMEOUT',
      );
    } catch (_) {
      _pending.remove(id);
      rethrow;
    }
  }

  Future<void> _writeLine(Process process, String line) {
    // Serialize IOSink writes so concurrent commands never overlap flush().
    final next = _stdinQueue.catchError((Object _) {}).then((_) async {
      process.stdin.writeln(line);
      await process.stdin.flush();
    });
    _stdinQueue = next;
    return next;
  }

  void _handleStdoutLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException catch (error) {
      _recordLog(
        '[lazycat-sidecar] malformed stdout line: $error',
        level: LogLevel.warning,
      );
      return;
    }
    if (decoded is! Map) {
      return;
    }
    final msg = decoded.cast<String, dynamic>();
    final type = msg['type']?.toString();
    switch (type) {
      case 'ready':
        final rawState = msg['state'];
        final stateMap = rawState is Map
            ? rawState.cast<String, dynamic>()
            : const <String, dynamic>{};
        final state = LazyCatBridgeState.fromJson(stateMap);
        final ready = _readyCompleter;
        if (ready != null && !ready.isCompleted) {
          ready.complete(state);
        }
      case 'event':
        final rawEvent = msg['event'];
        if (rawEvent is Map && !_eventsController.isClosed) {
          _eventsController.add(
            LazyCatBridgeEvent.fromJson(rawEvent.cast<String, dynamic>()),
          );
        }
      case 'response':
        final id = msg['id']?.toString();
        if (id == null) {
          return;
        }
        final completer = _pending.remove(id);
        if (completer == null || completer.isCompleted) {
          return;
        }
        if (msg['ok'] == true) {
          completer.complete(msg['data']);
        } else {
          completer.completeError(
            LazyCatBridgeException(
              msg['error']?.toString() ?? 'LazyCat sidecar command failed',
              code: 'RPC_ERROR',
              details: msg['data'],
            ),
          );
        }
      default:
        break;
    }
  }

  void _failPending(String message) {
    if (_pending.isEmpty) {
      return;
    }
    final entries = _pending.values.toList();
    _pending.clear();
    for (final completer in entries) {
      if (!completer.isCompleted) {
        completer.completeError(
          LazyCatBridgeException(message, code: 'PROCESS_EXITED'),
        );
      }
    }
  }

  Object _encodeNumericOrString(String raw) {
    final parsed = int.tryParse(raw);
    return parsed ?? raw;
  }
}
