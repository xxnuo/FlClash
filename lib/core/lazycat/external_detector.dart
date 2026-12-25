import 'dart:io';

import 'package:flutter/services.dart';

import 'android_bridge.dart';

enum LazyCatExternalClientSource {
  none,
  virtualInterface,
  localProxyPort,
  androidVpn,
}

typedef LazyCatTcpProbe = Future<bool> Function(String host, int port);
typedef LazyCatInterfaceLister = Future<List<NetworkInterface>> Function();
typedef LazyCatAndroidVpnProbe = Future<bool> Function();

final class LazyCatExternalDetector {
  static const defaultProxyHost = '127.0.0.1';
  static const defaultProxyPort = 31085;
  static const _probeTimeout = Duration(milliseconds: 250);

  final LazyCatTcpProbe _probeTcp;
  final LazyCatInterfaceLister _listInterfaces;
  final LazyCatAndroidVpnProbe _probeAndroidVpn;

  const LazyCatExternalDetector({
    LazyCatTcpProbe probeTcp = _defaultProbeTcp,
    LazyCatInterfaceLister listInterfaces = _defaultListInterfaces,
    LazyCatAndroidVpnProbe probeAndroidVpn = _defaultProbeAndroidVpn,
  }) : _probeTcp = probeTcp,
       _listInterfaces = listInterfaces,
       _probeAndroidVpn = probeAndroidVpn;

  static bool isLazyCatVirtualIpv6(InternetAddress address) {
    if (address.type != InternetAddressType.IPv6) {
      return false;
    }
    final raw = address.rawAddress;
    return raw.length == 16 &&
        raw[0] == 0xfc &&
        raw[1] == 0x03 &&
        raw[2] == 0x11 &&
        raw[3] == 0x36 &&
        raw[4] == 0x38;
  }

  Future<LazyCatExternalClientSource> detect({
    required bool isAndroid,
    String? ownProxyAddr,
  }) async {
    if (isAndroid) {
      if (await _safeRun(_probeAndroidVpn)) {
        return LazyCatExternalClientSource.androidVpn;
      }
    } else if (await _hasVirtualInterface()) {
      return LazyCatExternalClientSource.virtualInterface;
    }
    if (!_isOwnProxyPort(ownProxyAddr) &&
        await _safeRun(() => _probeTcp(defaultProxyHost, defaultProxyPort))) {
      return LazyCatExternalClientSource.localProxyPort;
    }
    return LazyCatExternalClientSource.none;
  }

  Future<bool> _hasVirtualInterface() async {
    try {
      final interfaces = await _listInterfaces();
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (isLazyCatVirtualIpv6(addr)) {
            return true;
          }
        }
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  static bool _isOwnProxyPort(String? ownProxyAddr) {
    final normalized = ownProxyAddr?.trim().toLowerCase() ?? '';
    return normalized == '$defaultProxyHost:$defaultProxyPort' ||
        normalized == 'localhost:$defaultProxyPort';
  }

  static Future<bool> _safeRun(Future<bool> Function() fn) async {
    try {
      return await fn();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _defaultProbeTcp(String host, int port) async {
    Socket? socket;
    try {
      socket = await Socket.connect(host, port, timeout: _probeTimeout);
      return true;
    } catch (_) {
      return false;
    } finally {
      socket?.destroy();
    }
  }

  static Future<List<NetworkInterface>> _defaultListInterfaces() {
    return NetworkInterface.list(
      includeLoopback: false,
      type: InternetAddressType.IPv6,
    );
  }

  static Future<bool> _defaultProbeAndroidVpn() async {
    const channel = MethodChannel(AndroidLazyCatBridge.methodChannelName);
    try {
      return await channel.invokeMethod<bool>('isExternalVpnActive') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
