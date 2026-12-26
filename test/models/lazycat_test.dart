import 'dart:convert';

import 'package:fl_clash/common/recipe.dart';
import 'package:fl_clash/core/api/core_api.dart';
import 'package:fl_clash/core/lazycat/patch.dart';
import 'package:fl_clash/models/models.dart';
import 'package:test/test.dart';

void main() {
  group('LazyCat model', () {
    test('defaults to disabled with empty custom domains and addresses', () {
      expect(defaultLazyCat, const LazyCat());
      expect(defaultLazyCat.enable, isFalse);
      expect(defaultLazyCat.inboundForward, isTrue);
      expect(defaultLazyCat.customDomains, isEmpty);
      expect(defaultLazyCat.customAddresses, isEmpty);
    });

    test('round-trips JSON with custom domains and custom addresses', () {
      const saved = LazyCat(
        enable: true,
        inboundForward: false,
        customDomains: ['corp.internal', '*.box.local'],
        customAddresses: ['10.10.0.0/16', 'fd00::/8'],
      );
      final encoded = jsonDecode(jsonEncode(saved)) as Map<String, Object?>;
      expect(encoded, {
        'enable': true,
        'inboundForward': false,
        'customDomains': ['corp.internal', '*.box.local'],
        'customAddresses': ['10.10.0.0/16', 'fd00::/8'],
      });
      expect(LazyCat.fromJson(encoded), saved);

      final legacy = LazyCat.fromJson({
        'enable': true,
        'customDomains': ['corp.internal'],
      });
      expect(legacy.inboundForward, isTrue);
      expect(legacy.customDomains, ['corp.internal']);
      expect(legacy.customAddresses, isEmpty);
    });

    test('Config defaults lazyCat when omitted and salvages corrupt input', () {
      final omitted = Config.fromJson({'themeProps': {}});
      expect(omitted.lazyCat, defaultLazyCat);

      final salvaged = Config.fromJson({
        'themeProps': {},
        'lazyCat': {'enable': 'not-a-bool'},
        'excludeSSIDs': ['Home'],
      });
      expect(salvaged.lazyCat, defaultLazyCat);
      expect(salvaged.excludeSSIDs, ['Home']);
    });
  });

  group('LazyCatPatchArg and lazycatPatchEntries', () {
    test('serializes only non-null kebab-case keys including cidrs', () {
      const disabled = LazyCatPatchArg(enable: false);
      expect(disabled.toJson(), {'enable': false});
      expect(disabled, const LazyCatPatchArg(enable: false));

      const full = LazyCatPatchArg(
        enable: true,
        proxyAddr: '127.0.0.1:18080',
        username: 'u',
        password: 'p',
        domains: ['heiyu.space', '*.heiyu.space'],
        cidrs: ['fc03:1136:3800::/40', '10.10.0.0/16'],
        bypassExecutable: '/usr/bin/lzc-bridge',
      );
      expect(full.toJson(), {
        'enable': true,
        'proxy-addr': '127.0.0.1:18080',
        'username': 'u',
        'password': 'p',
        'domains': ['heiyu.space', '*.heiyu.space'],
        'cidrs': ['fc03:1136:3800::/40', '10.10.0.0/16'],
        'bypass-executable': '/usr/bin/lzc-bridge',
      });
      expect(
        const ConfigPatch(lazycat: full).toJson()['lazycat'],
        full.toJson(),
      );
    });

    test('lazycatPatchEntries deletes lazycat when null or disabled and '
        'replaces when enabled', () {
      PatchEntry lazycatEntry(LazyCatPatchArg? lazycat) => recipePatchOf(
        PatchInputs(
          patchConfig: const PatchClashConfig(),
          appendSystemDns: false,
          defaultUA: 'FlClash-Test',
          extraEntries: lazycatPatchEntries(lazycat),
        ),
      ).last;

      expect(lazycatEntry(null).toJson(), {'op': 'delete', 'path': '/lazycat'});
      expect(lazycatEntry(const LazyCatPatchArg(enable: false)).toJson(), {
        'op': 'delete',
        'path': '/lazycat',
      });

      const active = LazyCatPatchArg(
        enable: true,
        proxyAddr: '127.0.0.1:18080',
        domains: ['heiyu.space'],
        cidrs: ['fc03:1136:3800::/40'],
      );
      expect(lazycatEntry(active).toJson(), {
        'op': 'replace',
        'path': '/lazycat',
        'value': active.toJson(),
      });
    });
  });
}
