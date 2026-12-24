import 'dart:convert';

import 'package:fl_clash/common/recipe.dart';
import 'package:fl_clash/core/api/core_api.dart';
import 'package:fl_clash/models/models.dart';
import 'package:test/test.dart';

void main() {
  group('LazyCat model', () {
    test('defaults to disabled with empty custom domains', () {
      expect(defaultLazyCat, const LazyCat());
      expect(defaultLazyCat.enable, isFalse);
      expect(defaultLazyCat.customDomains, isEmpty);
    });

    test('round-trips JSON with custom domains', () {
      const saved = LazyCat(
        enable: true,
        customDomains: ['corp.internal', '*.box.local'],
      );
      final encoded = jsonDecode(jsonEncode(saved)) as Map<String, Object?>;
      expect(encoded, {
        'enable': true,
        'customDomains': ['corp.internal', '*.box.local'],
      });
      expect(LazyCat.fromJson(encoded), saved);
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

  group('LazyCatPatchArg and recipePatchOf', () {
    test('serializes only non-null kebab-case keys and compares by value', () {
      const disabled = LazyCatPatchArg(enable: false);
      expect(disabled.toJson(), {'enable': false});
      expect(disabled, const LazyCatPatchArg(enable: false));

      const full = LazyCatPatchArg(
        enable: true,
        proxyAddr: '127.0.0.1:18080',
        username: 'u',
        password: 'p',
        domains: ['heiyu.space', '*.heiyu.space'],
        bypassExecutable: '/usr/bin/lzc-sidecar',
      );
      expect(full.toJson(), {
        'enable': true,
        'proxy-addr': '127.0.0.1:18080',
        'username': 'u',
        'password': 'p',
        'domains': ['heiyu.space', '*.heiyu.space'],
        'bypass-executable': '/usr/bin/lzc-sidecar',
      });
      expect(
        const ConfigPatch(lazycat: full).toJson()['lazycat'],
        full.toJson(),
      );
    });

    test('recipePatchOf deletes lazycat when null or disabled and replaces '
        'when enabled', () {
      PatchEntry lazycatEntry(LazyCatPatchArg? lazycat) => recipePatchOf(
        PatchInputs(
          patchConfig: const PatchClashConfig(),
          appendSystemDns: false,
          defaultUA: 'FlClash-Test',
          lazycat: lazycat,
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
      );
      expect(lazycatEntry(active).toJson(), {
        'op': 'replace',
        'path': '/lazycat',
        'value': active.toJson(),
      });
    });
  });
}
