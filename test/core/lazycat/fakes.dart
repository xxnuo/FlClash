import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/core/lazycat/lazycat.dart';

class FakeIOSink implements IOSink {
  final _buffer = StringBuffer();
  final _done = Completer<void>();
  final void Function(String line)? onLine;
  bool closed = false;

  FakeIOSink({this.onLine});

  @override
  Encoding encoding = utf8;

  @override
  void add(List<int> data) => write(encoding.decode(data));

  @override
  void write(Object? object) {
    _buffer.write(object);
    final content = _buffer.toString();
    if (!content.contains('\n')) return;
    final parts = content.split('\n');
    _buffer
      ..clear()
      ..write(parts.last);
    for (var i = 0; i < parts.length - 1; i++) {
      onLine?.call(parts[i].replaceAll('\r', ''));
    }
  }

  @override
  void writeln([Object? object = '']) => write('$object\n');

  @override
  void writeAll(Iterable<dynamic> objects, [String separator = '']) =>
      write(objects.join(separator));

  @override
  void writeCharCode(int charCode) => write(String.fromCharCode(charCode));

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      add(chunk);
    }
  }

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async {
    closed = true;
    if (!_done.isCompleted) _done.complete();
  }

  @override
  Future<void> get done => _done.future;
}

class FakeProcess implements Process {
  final stdoutCtrl = StreamController<List<int>>();
  final stderrCtrl = StreamController<List<int>>();
  final exitCompleter = Completer<int>();
  final signals = <ProcessSignal>[];
  late final FakeIOSink fakeStdin;
  final bool exitOnSigterm;

  FakeProcess({
    void Function(String line)? onStdin,
    this.exitOnSigterm = true,
  }) {
    fakeStdin = FakeIOSink(onLine: onStdin);
  }

  void emitOut(Object jsonObj) =>
      stdoutCtrl.add(utf8.encode('${jsonEncode(jsonObj)}\n'));

  void emitErr(String line) => stderrCtrl.add(utf8.encode('$line\n'));

  void finish(int code) {
    if (!exitCompleter.isCompleted) exitCompleter.complete(code);
  }

  Future<void> closeStreams() async {
    await fakeStdin.close();
    await stdoutCtrl.close();
    await stderrCtrl.close();
  }

  @override
  Future<int> get exitCode => exitCompleter.future;

  @override
  int get pid => 4242;

  @override
  IOSink get stdin => fakeStdin;

  @override
  Stream<List<int>> get stdout => stdoutCtrl.stream;

  @override
  Stream<List<int>> get stderr => stderrCtrl.stream;

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    signals.add(signal);
    if (signal == ProcessSignal.sigterm && exitOnSigterm) finish(0);
    if (signal == ProcessSignal.sigkill) finish(-9);
    return true;
  }
}

class FakeLazyCatBridge implements LazyCatBridge {
  final eventsCtrl = StreamController<LazyCatBridgeEvent>.broadcast();
  final exitCtrl = StreamController<int?>.broadcast();
  final logsCtrl = StreamController<String>.broadcast();
  final rejected = <Map<String, Object?>>[];
  final resolved = <Map<String, Object?>>[];
  final shellCalls = <({String method, Map<String, dynamic> payload})>[];
  final cancelledStreams = <String>[];

  bool available = true;
  int startCount = 0;
  int stopCount = 0;
  int failStartsRemaining = 0;
  LazyCatStartConfig? lastStartConfig;
  List<LazyCatBoxInfo> boxes = const [];
  Future<Map<String, dynamic>> Function(String, Map<String, dynamic>)?
  onShellApi;
  Future<String> Function(String, Map<String, dynamic>)? onSubscribeStream;

  @override
  String? get executablePath => '/opt/flclash/lzc-bridge';

  @override
  Stream<LazyCatBridgeEvent> get events => eventsCtrl.stream;

  @override
  Stream<int?> get onUnexpectedExit => exitCtrl.stream;

  @override
  Stream<String> get logLines => logsCtrl.stream;

  void emitLog(String line) {
    if (!logsCtrl.isClosed) {
      logsCtrl.add(line);
    }
  }

  void emitStreamData(
    String streamId,
    Map<String, dynamic> data, {
    String id = 'stream-data',
  }) {
    if (!eventsCtrl.isClosed) {
      eventsCtrl.add(
        LazyCatBridgeEvent(
          id: id,
          kind: 'stream',
          type: 'stream.data',
          streamId: streamId,
          payload: <String, dynamic>{'data': data},
        ),
      );
    }
  }

  void emitStreamEnd(String streamId, {String id = 'stream-end'}) {
    if (!eventsCtrl.isClosed) {
      eventsCtrl.add(
        LazyCatBridgeEvent(
          id: id,
          kind: 'stream',
          type: 'stream.end',
          streamId: streamId,
        ),
      );
    }
  }

  void emitStreamError(
    String streamId,
    String error, {
    String id = 'stream-error',
  }) {
    if (!eventsCtrl.isClosed) {
      eventsCtrl.add(
        LazyCatBridgeEvent(
          id: id,
          kind: 'stream',
          type: 'stream.error',
          streamId: streamId,
          payload: <String, dynamic>{'error': error},
        ),
      );
    }
  }

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<LazyCatBridgeState> start(LazyCatStartConfig config) async {
    startCount++;
    lastStartConfig = config;
    if (failStartsRemaining > 0) {
      failStartsRemaining--;
      throw const LazyCatBridgeException('start failed', code: 'START_ERR');
    }
    return LazyCatBridgeState(
      status: 'running',
      abiVersion: 1,
      proxyAddr: '127.0.0.1:18080',
      proxyScheme: 'socks5',
      profile: config.profile,
      clientClass: config.clientClass,
    );
  }

  @override
  Future<void> stop() async => stopCount++;

  @override
  Future<LazyCatBridgeState> getState() async =>
      LazyCatBridgeState(status: 'running', proxyAddr: '127.0.0.1:18080');

  @override
  Future<bool> dispatchNetworkChanged() async => true;

  @override
  Future<Map<String, dynamic>> callShellApi(
    String method,
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    shellCalls.add((method: method, payload: payload));
    if (onShellApi != null) return onShellApi!(method, payload);
    if (method == LazyCatShellApi.queryBoxListMethod) {
      return {
        'ok': true,
        'response': {
          'boxes': boxes
              .map(
                (b) => {
                  'boxId': b.boxId,
                  'boxName': b.boxName,
                  'boxDomain': b.boxDomain,
                  'boxVirtualIp': b.boxVirtualIp,
                  'loginUser': b.loginUser,
                  'status': b.status.name.toUpperCase(),
                  'statusReason': b.statusReason,
                  'failedStatus': b.failedStatus,
                  'connType': b.connType,
                  'isDefaultBox': b.isDefaultBox,
                  'boxOnline': b.boxOnline,
                },
              )
              .toList(),
        },
      };
    }
    return const {'ok': true, 'response': <String, dynamic>{}};
  }

  @override
  Future<String> subscribeStream(
    String method,
    Map<String, dynamic> payload,
  ) async {
    shellCalls.add((method: method, payload: payload));
    if (onSubscribeStream != null) {
      return onSubscribeStream!(method, payload);
    }
    return '77';
  }

  @override
  Future<bool> cancelStream(String streamId) async {
    cancelledStreams.add(streamId);
    return true;
  }

  @override
  Future<bool> resolveEvent(String id, Map<String, dynamic> payload) async {
    resolved.add({'eventId': id, 'payload': payload});
    return true;
  }

  @override
  Future<bool> rejectEvent(
    String id, {
    required String code,
    required String message,
    Map<String, dynamic>? details,
  }) async {
    rejected.add({'eventId': id, 'code': code, 'message': message});
    return true;
  }

  @override
  Future<void> dispose() async {
    await eventsCtrl.close();
    await exitCtrl.close();
    await logsCtrl.close();
  }
}

void installLazyCatServiceMocks(
  FakeLazyCatBridge bridge, {
  void Function()? onSystemUpdateCheck,
}) {
  bridge.onShellApi = (method, payload) async {
    if (method == LazyCatShellApi.queryBoxListMethod) {
      return {
        'ok': true,
        'response': {
          'boxes': [
            {'boxId': 'b1', 'boxName': 'home', 'status': 2},
          ],
        },
      };
    }
    if (method == LazyCatShellApi.queryLzcServerMethod) {
      return const {
        'ok': true,
        'response': {'server': 'hlogs.test'},
      };
    }
    if (method == LazyCatShellApi.uploadDebugInfoMethod) {
      return const {
        'ok': true,
        'response': {'id': 'u-9', 'boxId': 'b1'},
      };
    }
    if (method == LazyCatShellApi.queryOsStatusMethod) {
      return const {
        'ok': true,
        'response': {'status': 'Normal'},
      };
    }
    if (method == LazyCatShellApi.boxServiceCallMethod) {
      return switch (payload['method']) {
        LazyCatAuthService.trustDeviceMethod => const {
          'ok': true,
          'response': {'status': 'DEVICE_TRUSTED'},
        },
        LazyCatAuthService.queryUserRoleMethod => const {
          'ok': true,
          'response': {'role': 'USER'},
        },
        _ => const {'ok': true, 'response': <String, dynamic>{}},
      };
    }
    if (method == LazyCatShellApi.boxHttpRequestMethod) {
      final path = payload['path'];
      if (path == LazyCatMessageService.unreadMessagesPath) {
        return const {
          'ok': true,
          'response': {
            'statusCode': 200,
            'body': [
              {'id': 5, 'messageType': 7, 'title': 'Trust?', 'readTime': 0},
            ],
          },
        };
      }
      if (path == LazyCatMessageService.readMessagesPath) {
        return const {
          'ok': true,
          'response': {'statusCode': 200, 'body': <Object>[]},
        };
      }
      if (path == LazyCatSystemUpdateService.checkPath) {
        onSystemUpdateCheck?.call();
        return const {
          'ok': true,
          'response': {
            'statusCode': 200,
            'body': {
              'info': {'currentVersion': '1.0'},
              'update': {'targetVersion': '1.1', 'updateOs': true},
            },
          },
        };
      }
      if (path == LazyCatSystemUpdateService.installPath) {
        return const {
          'ok': true,
          'response': {'statusCode': 202},
        };
      }
      return const {
        'ok': true,
        'response': {
          'statusCode': 200,
          'body': {'success': true, 'enabled': true, 'currentVersion': '1.0'},
        },
      };
    }
    return const {'ok': true, 'response': <String, dynamic>{}};
  };
}
