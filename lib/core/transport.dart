import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:rust_api/rust_api.dart';

// ── Binary frame types (mirrors Rust ipc.rs) ────────────────────────────────

const _typeReady = 0x00;
const _typeConnected = 0x01;
const _typeDisconnected = 0x02;
const _typeData = 0x03;
const _typeError = 0x04;

abstract class CoreTransport {
  final String address;
  final StreamController<Uint8List> _dataController =
      StreamController<Uint8List>();

  void Function()? onDisconnect;

  CoreTransport(this.address);

  Completer<void> get connectionCompleter;

  Stream<Uint8List> get dataStream => _dataController.stream;

  Future<void> init();

  void send(String message);

  Future<void> close();
}

class IPCCoreTransport extends CoreTransport {
  StreamSubscription<Uint8List>? _subscription;
  Completer<void> _completer = Completer<void>();
  Completer<void> _readyCompleter = Completer<void>();

  IPCCoreTransport(super.address);

  @override
  Completer<void> get connectionCompleter => _completer;

  bool get isConnected => _completer.isCompleted;

  @override
  Future<void> init() async {
    await _deleteSocketFile();
    final stream = startIpcServer(name: address);
    _subscription = stream.listen(
      (data) {
        if (data.isEmpty) return;
        final type = data[0];
        final payload = data.length > 1 ? data.sublist(1) : Uint8List(0);
        switch (type) {
          case _typeReady:
            if (!_readyCompleter.isCompleted) _readyCompleter.complete();
            break;
          case _typeConnected:
            if (_completer.isCompleted) _completer = Completer<void>();
            _completer.complete();
            break;
          case _typeDisconnected:
            if (!_completer.isCompleted) _completer.complete();
            _completer = Completer<void>();
            onDisconnect?.call();
            break;
          case _typeData:
            _dataController.add(payload);
            break;
          case _typeError:
            final msg = utf8.decode(payload);
            commonPrint.log('IPC error: $msg', logLevel: LogLevel.error);
            break;
          default:
            commonPrint.log(
              'IPC unknown frame type: $type',
              logLevel: LogLevel.warning,
            );
        }
      },
      onError: (error) {
        commonPrint.log('IPC error: $error', logLevel: LogLevel.error);
      },
      cancelOnError: false,
    );
    await _readyCompleter.future;
  }

  @override
  void send(String message) {
    sendIpcMessage(data: utf8.encode(message)).catchError((e) {
      commonPrint.log('IPC send error: $e', logLevel: LogLevel.error);
    });
  }

  Future<void> _deleteSocketFile() async {
    if (system.isWindows) {
      return;
    }
    final file = File(address);
    await file.safeDelete();
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    _subscription = null;
    await stopIpcServer();
    if (!_completer.isCompleted) _completer.complete();
    _completer = Completer<void>();
    if (!_readyCompleter.isCompleted) _readyCompleter.complete();
    _readyCompleter = Completer<void>();
    await _deleteSocketFile();
    await _dataController.close();
  }
}
