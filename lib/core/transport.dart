import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';

abstract class CoreTransport {
  final String address;
  Completer _completer = Completer();
  final StreamController<Uint8List> _dataController = StreamController<Uint8List>();

  void Function()? onDisconnect;

  CoreTransport(this.address);

  Completer get connectionCompleter => _completer;

  Stream<Uint8List> get dataStream => _dataController.stream;

  Future<void> init();

  void send(String message);

  Future<void> close();
}

class UnixCoreTransport extends CoreTransport {
  ServerSocket? _server;
  Socket? _currentSocket;

  UnixCoreTransport(super.address);

  @override
  Future<void> init() async {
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

  @override
  void send(String message) {
    _currentSocket?.writeln(message);
  }

  @override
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
    final file = File(address);
    await file.safeDelete();
  }
}

class PipeCoreTransport extends CoreTransport {
  NamedPipeServer? _server;

  PipeCoreTransport(super.address);

  @override
  Future<void> init() async {
    _server = await NamedPipeServer.bind(address);
    _server!.onDisconnect = () {
      if (!_completer.isCompleted) _completer.complete();
      _completer = Completer();
      onDisconnect?.call();
    };
    _server!.connected.listen((_) {
      if (_completer.isCompleted) _completer = Completer();
      _completer.complete();
    });
    _server!.dataStream.listen(
      _dataController.add,
      onError: (error) {
        commonPrint.log('Pipe error: $error', logLevel: LogLevel.error);
      },
      cancelOnError: false,
    );
  }

  @override
  void send(String message) {
    _server?.writeln(message);
  }

  @override
  Future<void> close() async {
    await _server?.close();
    _server = null;
    if (!_completer.isCompleted) _completer.complete();
    _completer = Completer();
    await _dataController.close();
  }
}
