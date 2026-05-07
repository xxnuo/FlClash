import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dart_ipc/dart_ipc.dart' as ipc;
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';

class CoreTransport {
  final String address;
  ServerSocket? _server;
  Socket? _currentSocket;
  Completer _completer = Completer();
  final _dataController = StreamController<Uint8List>();

  void Function()? onDisconnect;

  CoreTransport(this.address);

  Completer get connectionCompleter => _completer;

  Stream<Uint8List> get dataStream => _dataController.stream;

  Future<void> init() async {
    if (system.isWindows) {
      _server = await ipc.bind(address);
    } else {
      await _deleteSocketFile();
      final server = await retry(
        task: () async {
          try {
            final addr = InternetAddress(
              address,
              type: InternetAddressType.unix,
            );
            return await ServerSocket.bind(addr, 0, shared: true);
          } catch (_) {
            return null;
          }
        },
        retryIf: (server) => server == null,
      );
      if (server == null) {
        commonPrint.log(
          'Failed to bind server socket after retries',
          logLevel: LogLevel.error,
        );
        throw StateError(
          'Failed to initialize core service: unable to bind server socket',
        );
      }
      _server = server;
    }
    _server!.listen(_onConnection);
  }

  void _onConnection(Socket socket) {
    _currentSocket?.destroy();
    if (_completer.isCompleted) _completer = Completer();
    _currentSocket = socket;
    _completer.complete();
    socket.listen(
      _dataController.add,
      onDone: () {
        if (!_completer.isCompleted) _completer.complete();
        _completer = Completer();
        onDisconnect?.call();
      },
      onError: (error) {
        commonPrint.log('Socket error: $error', logLevel: LogLevel.error);
      },
      cancelOnError: false,
    );
  }

  void send(String message) {
    _currentSocket?.writeln(message);
  }

  Future<void> close() async {
    _currentSocket?.destroy();
    _currentSocket = null;
    if (!_completer.isCompleted) _completer.complete();
    _completer = Completer();
    await _server?.close();
    _server = null;
    await _deleteSocketFile();
    await _dataController.close();
  }

  Future<void> _deleteSocketFile() async {
    if (!system.isWindows) {
      final file = File(address);
      await file.safeDelete();
    }
  }
}
