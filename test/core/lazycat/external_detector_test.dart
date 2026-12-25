import 'dart:io';

import 'package:fl_clash/core/lazycat/external_detector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('isLazyCatVirtualIpv6 matches only fc03:1136:3800::/40', () {
    expect(
      LazyCatExternalDetector.isLazyCatVirtualIpv6(
        InternetAddress('fc03:1136:3800::1'),
      ),
      isTrue,
    );
    expect(
      LazyCatExternalDetector.isLazyCatVirtualIpv6(
        InternetAddress('fc03:1136:38ca:62f9:5b27:512c:9963:0'),
      ),
      isTrue,
    );
    expect(
      LazyCatExternalDetector.isLazyCatVirtualIpv6(
        InternetAddress('fc03:1136:3900::1'),
      ),
      isFalse,
    );
    expect(
      LazyCatExternalDetector.isLazyCatVirtualIpv6(
        InternetAddress('192.168.1.1'),
      ),
      isFalse,
    );
  });

  test(
    'detect returns androidVpn when external Android VPN is active',
    () async {
      var tcpProbed = false;
      final detector = LazyCatExternalDetector(
        probeAndroidVpn: () async => true,
        probeTcp: (_, _) async {
          tcpProbed = true;
          return false;
        },
        listInterfaces: () async => const [],
      );

      final result = await detector.detect(isAndroid: true);
      expect(result, LazyCatExternalClientSource.androidVpn);
      expect(tcpProbed, isFalse);
    },
  );

  test('detect returns localProxyPort when port 31085 responds', () async {
    final detector = LazyCatExternalDetector(
      probeAndroidVpn: () async => false,
      probeTcp: (host, port) async => host == '127.0.0.1' && port == 31085,
      listInterfaces: () async => const [],
    );

    expect(
      await detector.detect(isAndroid: false),
      LazyCatExternalClientSource.localProxyPort,
    );
    expect(
      await detector.detect(isAndroid: true),
      LazyCatExternalClientSource.localProxyPort,
    );
  });

  test(
    'detect skips local proxy probe when ownProxyAddr matches 31085',
    () async {
      var tcpProbed = false;
      final detector = LazyCatExternalDetector(
        probeAndroidVpn: () async => false,
        probeTcp: (_, _) async {
          tcpProbed = true;
          return true;
        },
        listInterfaces: () async => const [],
      );

      final result = await detector.detect(
        isAndroid: false,
        ownProxyAddr: '127.0.0.1:31085',
      );
      expect(result, LazyCatExternalClientSource.none);
      expect(tcpProbed, isFalse);
    },
  );

  test('detect returns none when no probe matches or probes throw', () async {
    final detector = LazyCatExternalDetector(
      probeAndroidVpn: () async => throw StateError('unavailable'),
      probeTcp: (_, _) async => throw const SocketException('refused'),
      listInterfaces: () async => throw const SocketException('denied'),
    );

    expect(
      await detector.detect(isAndroid: false),
      LazyCatExternalClientSource.none,
    );
    expect(
      await detector.detect(isAndroid: true),
      LazyCatExternalClientSource.none,
    );
  });
}
