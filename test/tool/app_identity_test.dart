import 'dart:io';

import 'package:fl_clash/common/constant.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

String _read(String path) => File(path).readAsStringSync();

YamlMap _yaml(String path) => loadYaml(_read(path)) as YamlMap;

void main() {
  test(
    'the app keeps its brand identity and subscription UA compatibility',
    () {
      expect(appName, 'lfc');
      expect(appDisplayName, 'lfc');
      expect(subscriptionUserAgentName, 'FlClash');
      expect(appApplicationId, 'com.lfc');
      expect(androidApplicationId, 'com.lfc');
      expect(packageName, 'com.follow.clash');
      final installer = _yaml('windows/packaging/exe/make_config.yaml');
      expect(
        installer['display_name'],
        appName,
        reason: 'the installer repoints the autostart Run value by this name',
      );
    },
  );

  test('macOS names and labels the bundle as the package', () {
    expect(
      _read('macos/Runner/Configs/AppInfo.xcconfig'),
      contains('PRODUCT_NAME = $appName\n'),
    );
    expect(
      _read('macos/Runner/Configs/AppInfo.xcconfig'),
      contains('PRODUCT_BUNDLE_IDENTIFIER = $appApplicationId\n'),
    );
    expect(
      'INFOPLIST_KEY_CFBundleDisplayName = $appDisplayName;'
          .allMatches(_read('macos/Runner.xcodeproj/project.pbxproj'))
          .length,
      3,
    );
    expect(
      _yaml('build_config.yaml')['core_bundle_id'],
      '$appApplicationId.core',
    );
    expect(_yaml('build_config.yaml')['product_name'], appName);
    final dmg = _yaml('macos/packaging/dmg/make_config.yaml');
    expect(dmg['title'], appDisplayName);
    expect(
      (dmg['contents'] as YamlList).map((item) => item['path']),
      contains('$appName.app'),
    );
  });

  test('Windows names the installer, folders and data directory', () {
    const binary = appName;
    expect(
      _read('windows/CMakeLists.txt'),
      contains('set(BINARY_NAME "$binary")'),
    );
    final runner = _read('windows/runner/Runner.rc');
    expect(runner, contains('"CompanyName", "$appApplicationId"'));
    expect(runner, contains('"FileDescription", "$appDisplayName"'));
    expect(runner, contains('"ProductName", "$appName"'));
    expect(runner, contains('"OriginalFilename", "$binary.exe"'));
    expect(runner, contains('"InternalName", "$appName"'));
    expect(
      _read('windows/runner/main.cpp'),
      contains('window.Create(L"$appDisplayName"'),
    );

    final installer = _yaml('windows/packaging/exe/make_config.yaml');
    expect(installer['app_name'], appName);
    expect(installer['display_name'], appName);
    expect(installer['executable_name'], '$binary.exe');
    expect(installer['app_id'], 'E7C4B912-3D5A-4F86-9A21-6C8E4B7F1D3A');
    expect(installer['publisher'], 'xxnuo');
    expect(installer['publisher_url'], 'https://github.com/$repository');
    expect(installer['install_dir_name'], isNull);
    expect(
      _read('windows/packaging/exe/inno_setup.iss'),
      contains('{userappdata}\\$appApplicationId\\$appName'),
    );
  });

  test('Linux installs under the app binary and package names', () {
    expect(
      _read('linux/CMakeLists.txt'),
      contains('set(BINARY_NAME "$appName")'),
    );
    expect(
      _read('linux/CMakeLists.txt'),
      contains('set(APPLICATION_ID "$appApplicationId")'),
    );
    expect(
      '"$appDisplayName"'
          .allMatches(_read('linux/runner/my_application.cc'))
          .length,
      2,
    );
    for (final format in ['deb', 'rpm', 'appimage']) {
      final config = _yaml('linux/packaging/$format/make_config.yaml');
      expect(config['display_name'], appDisplayName, reason: format);
      expect(config['generic_name'], appDisplayName, reason: format);
    }
    expect(
      _yaml('linux/packaging/deb/make_config.yaml')['package_name'],
      appName,
    );
    expect(
      _yaml('linux/packaging/rpm/make_config.yaml')['package_name'],
      isNull,
    );
  });

  test('Android installs and labels the launcher as the app', () {
    expect(
      _read('android/common/src/main/res/values/strings.xml'),
      contains('<string name="app_name">$appDisplayName</string>'),
    );
    expect(
      _read('android/app/build.gradle.kts'),
      contains('applicationId = "$androidApplicationId"'),
    );
  });
}
