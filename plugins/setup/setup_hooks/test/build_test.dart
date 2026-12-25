import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:path/path.dart' as p;
import 'package:setup_hooks/src/build.dart';
import 'package:setup_hooks/src/target.dart';
import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('setup_sidecar_');
    root = Directory(root.resolveSymbolicLinksSync());
  });

  tearDown(() => root.deleteSync(recursive: true));

  String createSidecar(String relativeDir, {String name = 'lzc-bridge'}) {
    final file = File(p.join(root.path, relativeDir, name))
      ..createSync(recursive: true)
      ..writeAsStringSync('binary');
    return file.path;
  }

  group('resolveOptionalLazyCatSidecar', () {
    const linuxX64 = Target(OS.linux, Architecture.x64);
    const linuxArm64 = Target(OS.linux, Architecture.arm64);
    const windowsX64 = Target(OS.windows, Architecture.x64);
    const windowsArm64 = Target(OS.windows, Architecture.arm64);
    const macArm64 = Target(OS.macOS, Architecture.arm64);
    const macX64 = Target(OS.macOS, Architecture.x64);

    test('returns null when LZC_BRIDGE_DIST_DIR is unset or blank', () {
      createSidecar('linux-x64');

      expect(resolveOptionalLazyCatSidecar(linuxX64, const {}), isNull);
      expect(
        resolveOptionalLazyCatSidecar(linuxX64, const {
          'LZC_BRIDGE_DIST_DIR': '',
        }),
        isNull,
      );
      expect(
        resolveOptionalLazyCatSidecar(linuxX64, const {
          'LZC_BRIDGE_DIST_DIR': '   ',
        }),
        isNull,
      );
    });

    test('returns null when dist directory has no matching file', () {
      expect(
        resolveOptionalLazyCatSidecar(linuxX64, {
          'LZC_BRIDGE_DIST_DIR': root.path,
        }),
        isNull,
      );
      expect(
        resolveOptionalLazyCatSidecar(linuxX64, {
          'LZC_BRIDGE_DIST_DIR': p.join(root.path, 'missing'),
        }),
        isNull,
      );

      Directory(
        p.join(root.path, 'linux-x64', 'lzc-bridge'),
      ).createSync(recursive: true);
      expect(
        resolveOptionalLazyCatSidecar(linuxX64, {
          'LZC_BRIDGE_DIST_DIR': root.path,
        }),
        isNull,
      );
    });

    test('resolves Linux and Windows sidecars by target key and extension', () {
      final lx64 = createSidecar('linux-x64');
      final larm64 = createSidecar('linux-arm64');
      final wx64 = createSidecar('windows-x64', name: 'lzc-bridge.exe');
      final warm64 = createSidecar('windows-arm64', name: 'lzc-bridge.exe');
      createSidecar('windows-x64', name: 'lzc-bridge');

      final env = {'LZC_BRIDGE_DIST_DIR': root.path};
      expect(resolveOptionalLazyCatSidecar(linuxX64, env), lx64);
      expect(resolveOptionalLazyCatSidecar(linuxArm64, env), larm64);
      expect(resolveOptionalLazyCatSidecar(windowsX64, env), wx64);
      expect(resolveOptionalLazyCatSidecar(windowsArm64, env), warm64);
    });

    test('ignores non-desktop targets', () {
      createSidecar('android-arm64');
      createSidecar('ios-arm64');

      final env = {'LZC_BRIDGE_DIST_DIR': root.path};
      expect(
        resolveOptionalLazyCatSidecar(
          const Target(OS.android, Architecture.arm64),
          env,
        ),
        isNull,
      );
      expect(
        resolveOptionalLazyCatSidecar(
          const Target(OS.iOS, Architecture.arm64),
          env,
        ),
        isNull,
      );
    });

    test('prefers macos/lzc-bridge on macOS across architectures', () {
      final universal = createSidecar('macos');
      createSidecar('macos-arm64');
      createSidecar('macos-x64');

      final env = {
        'LZC_BRIDGE_DIST_DIR': root.path,
        'FLUTTER_XCODE_ARCHS': 'arm64 x86_64',
      };
      expect(resolveOptionalLazyCatSidecar(macArm64, env), universal);
      expect(resolveOptionalLazyCatSidecar(macX64, env), universal);
    });

    test(
      'uses single-slice macOS directory only when slice matches safely',
      () {
        final arm64 = createSidecar('macos-arm64');
        final env = {'LZC_BRIDGE_DIST_DIR': root.path};

        expect(resolveOptionalLazyCatSidecar(macArm64, env), arm64);
        expect(
          resolveOptionalLazyCatSidecar(macArm64, {
            ...env,
            'FLUTTER_XCODE_ARCHS': 'arm64',
          }),
          arm64,
        );
        expect(resolveOptionalLazyCatSidecar(macX64, env), isNull);

        expect(
          resolveOptionalLazyCatSidecar(macArm64, {
            ...env,
            'FLUTTER_XCODE_ARCHS': 'arm64 x86_64',
          }),
          isNull,
        );
        expect(
          resolveOptionalLazyCatSidecar(macArm64, {
            ...env,
            'FLUTTER_XCODE_ARCHS': '',
            'ARCHS': 'arm64 x86_64',
          }),
          isNull,
        );
        expect(
          resolveOptionalLazyCatSidecar(macArm64, {...env, 'ARCHS': 'x86_64'}),
          isNull,
        );

        final x64 = createSidecar('macos-x64');
        expect(resolveOptionalLazyCatSidecar(macX64, env), x64);
        expect(
          resolveOptionalLazyCatSidecar(macX64, {
            ...env,
            'FLUTTER_XCODE_ARCHS': 'x86_64',
          }),
          x64,
        );
        expect(
          resolveOptionalLazyCatSidecar(macX64, {
            ...env,
            'FLUTTER_XCODE_ARCHS': 'arm64 x86_64',
          }),
          isNull,
        );
      },
    );

    test('falls back to .tmp/lzc-bridge/dist under rootDir when env unset', () {
      final lx64 = createSidecar(
        p.join('.tmp', 'lzc-bridge', 'dist', 'linux-x64'),
      );
      final wx64 = createSidecar(
        p.join('.tmp', 'lzc-bridge', 'dist', 'windows-x64'),
        name: 'lzc-bridge.exe',
      );
      final marm64 = createSidecar(
        p.join('.tmp', 'lzc-bridge', 'dist', 'macos-arm64'),
      );

      expect(
        resolveOptionalLazyCatSidecar(linuxX64, const {}, rootDir: root.path),
        lx64,
      );
      expect(
        resolveOptionalLazyCatSidecar(windowsX64, const {
          'LZC_BRIDGE_DIST_DIR': ' ',
        }, rootDir: root.path),
        wx64,
      );
      expect(
        resolveOptionalLazyCatSidecar(macArm64, const {}, rootDir: root.path),
        marm64,
      );

      final override = createSidecar(p.join('override', 'linux-x64'));
      expect(
        resolveOptionalLazyCatSidecar(linuxX64, {
          'LZC_BRIDGE_DIST_DIR': p.join(root.path, 'override'),
        }, rootDir: root.path),
        override,
      );
    });
  });
}
