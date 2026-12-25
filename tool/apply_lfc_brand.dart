import 'dart:io';

class _BrandRule {
  const _BrandRule(
    this.path, {
    required this.apply,
    this.required = const [],
    this.forbidden = const [],
  });

  final String path;
  final String Function(String content) apply;
  final List<String> required;
  final List<String> forbidden;
}

String _replaceAll(String content, List<(Pattern, String)> replacements) {
  var result = content;
  for (final (from, to) in replacements) {
    result = result.replaceAll(from, to);
  }
  return result;
}

String _ensureLineAfter(String content, String anchor, String line) {
  if (content.contains(line)) return content;
  return content.replaceFirst(anchor, '$anchor\n$line');
}

final _rules = <_BrandRule>[
  _BrandRule(
    'pubspec.yaml',
    apply: (c) => c,
    required: const ['name: fl_clash'],
  ),
  _BrandRule(
    'lib/common/constant.dart',
    apply: (c) {
      var out = _replaceAll(c, [
        (RegExp(r"const appName = '[^']+';"), "const appName = 'lfc';"),
        (
          RegExp(r"const appDisplayName = '[^']+';"),
          "const appDisplayName = 'lfc';",
        ),
        (
          RegExp(r"const androidApplicationId = '[^']+';"),
          "const androidApplicationId = 'com.lfc';",
        ),
        (
          RegExp(r"const appHelperService = '[^']+';"),
          "const appHelperService = 'LfcHelperService';",
        ),
        (
          "final windowsPipeName = '\\\\\\\\.\\\\pipe\\\\FlClashCore_\${_randomId()}';",
          "final windowsPipeName = '\\\\\\\\.\\\\pipe\\\\LfcCore_\${_randomId()}';",
        ),
        (
          RegExp(r"const helperSocketPath = '[^']+';"),
          "const helperSocketPath = '/run/lfc/helper.sock';",
        ),
        (
          RegExp(r"const helperUnitName = '[^']+';"),
          "const helperUnitName = 'lfc-helper.service';",
        ),
        (
          RegExp(r"const linuxUrlHandlerDesktopId = '[^']+';"),
          "const linuxUrlHandlerDesktopId = 'lfc-url-handler.desktop';",
        ),
      ]);
      out = _ensureLineAfter(
        out,
        "const appDisplayName = 'lfc';",
        "const subscriptionUserAgentName = 'FlClash';",
      );
      out = _ensureLineAfter(
        out,
        "const subscriptionUserAgentName = 'FlClash';",
        "const appApplicationId = 'com.lfc';",
      );
      return out;
    },
    required: const [
      "const appName = 'lfc';",
      "const appDisplayName = 'lfc';",
      "const subscriptionUserAgentName = 'FlClash';",
      "const appApplicationId = 'com.lfc';",
      "const androidApplicationId = 'com.lfc';",
      "const appHelperService = 'LfcHelperService';",
      "const packageName = 'com.follow.clash';",
      r"final windowsPipeName = '\\\\.\\pipe\\LfcCore_${_randomId()}';",
      "const helperSocketPath = '/run/lfc/helper.sock';",
      "const helperUnitName = 'lfc-helper.service';",
      "const linuxUrlHandlerDesktopId = 'lfc-url-handler.desktop';",
      "const repository = 'xxnuo/FlClash';",
    ],
  ),
  _BrandRule(
    'lib/common/package.dart',
    apply: (c) => _replaceAll(c, [
      (
        r"'${constant.appName}/v$version'",
        r"'${constant.subscriptionUserAgentName}/v$version'",
      ),
    ]),
    required: const [r"'${constant.subscriptionUserAgentName}/v$version'"],
  ),
  _BrandRule(
    'lib/common/release_asset.dart',
    apply: (c) => _replaceAll(c, [
      (
        RegExp(r"const releaseFilePrefix = '[^']+';"),
        "const releaseFilePrefix = 'lfc';",
      ),
      (
        RegExp(r"const coreFileName = '[^']+';"),
        "const coreFileName = 'LfcCore';",
      ),
    ]),
    required: const [
      "const releaseFilePrefix = 'lfc';",
      "const coreFileName = 'LfcCore';",
    ],
  ),
  _BrandRule(
    'lib/common/protocol.dart',
    apply: (c) => _replaceAll(c, [
      (
        "const protocolSchemes = ['clash', 'clashmeta', 'flclash'];",
        "const protocolSchemes = ['clash', 'clashmeta', 'flclash', 'lfc'];",
      ),
    ]),
    required: const [
      "const protocolSchemes = ['clash', 'clashmeta', 'flclash', 'lfc'];",
    ],
  ),
  _BrandRule(
    'lib/views/config/on_demand.dart',
    apply: (c) => _replaceAll(c, [
      (
        'locationPermissionGuide(appName)',
        'locationPermissionGuide(appDisplayName)',
      ),
    ]),
    required: const ['locationPermissionGuide(appDisplayName)'],
  ),
  _BrandRule(
    'lib/pages/error.dart',
    apply: (c) =>
        _replaceAll(c, [('title: appName,', 'title: appDisplayName,')]),
    required: const ['title: appDisplayName,'],
  ),
  _BrandRule(
    'build_config.yaml',
    apply: (c) => _replaceAll(c, [
      (
        RegExp(r'^core_bundle_id: .*$', multiLine: true),
        'core_bundle_id: com.lfc.core',
      ),
      (RegExp(r'^product_name: .*$', multiLine: true), 'product_name: lfc'),
    ]),
    required: const ['core_bundle_id: com.lfc.core', 'product_name: lfc'],
  ),
  _BrandRule(
    'plugins/setup/setup_hooks/lib/src/artifact_set.dart',
    apply: (c) => _replaceAll(c, [
      (RegExp(r"const coreName = '[^']+';"), "const coreName = 'LfcCore';"),
      (
        RegExp(r"const helperName = '[^']+';"),
        "const helperName = 'LfcHelperService';",
      ),
    ]),
    required: const [
      "const coreName = 'LfcCore';",
      "const helperName = 'LfcHelperService';",
    ],
  ),
  _BrandRule(
    'plugins/setup/setup_hooks/lib/src/options.dart',
    apply: (c) => _replaceAll(c, [
      (RegExp(r"coreBundleId: '[^']+',"), "coreBundleId: 'com.lfc.core',"),
      (RegExp(r"productName: '[^']+',"), "productName: 'lfc',"),
    ]),
    required: const ["coreBundleId: 'com.lfc.core',", "productName: 'lfc',"],
  ),
  _BrandRule(
    'services/helper/names.txt',
    apply: (_) =>
        '${['HELPER_SERVICE_NAME=LfcHelperService', r'HELPER_PORT_KEY=SYSTEM\CurrentControlSet\Services\LfcHelperService\Runtime', 'HELPER_PORT_VALUE=Port', 'HELPER_UNIT_PATH=/etc/systemd/system/lfc-helper.service', 'HELPER_SOCKET_PATH=/run/lfc/helper.sock'].join('\n')}\n',
    required: const [
      'HELPER_SERVICE_NAME=LfcHelperService',
      r'HELPER_PORT_KEY=SYSTEM\CurrentControlSet\Services\LfcHelperService\Runtime',
      'HELPER_UNIT_PATH=/etc/systemd/system/lfc-helper.service',
      'HELPER_SOCKET_PATH=/run/lfc/helper.sock',
    ],
  ),
  _BrandRule(
    'services/helper/build.rs',
    apply: (c) => _replaceAll(c, [('"FlClashCore.exe"', '"LfcCore.exe"')]),
    required: const ['"LfcCore.exe"'],
  ),
  _BrandRule(
    'services/helper/src/service/protocol.rs',
    apply: (c) => _replaceAll(c, [
      (r'\\.\pipe\FlClashCore_', r'\\.\pipe\LfcCore_'),
      (r'\\.\pipe\FlClashCore"', r'\\.\pipe\LfcCore"'),
      ('/tmp/FlClash', '/tmp/lfc'),
      ('/FlClash"', '/lfc"'),
      ('/FlClash/', '/lfc/'),
      ('/tmp/FlClashSocket_4821.sock', '/tmp/LfcSocket_4821.sock'),
    ]),
    required: const [
      r'const CORE_PIPE_PREFIX: &str = r"\\.\pipe\LfcCore_";',
      'if directory == "/tmp/lfc"',
      '.and_then(|rest| rest.strip_suffix("/lfc"))',
    ],
    forbidden: const ['FlClashCore', '/tmp/FlClash', '/FlClash'],
  ),
  _BrandRule(
    'services/helper/src/service/firewall.rs',
    apply: (c) => _replaceAll(c, [
      ('FlClashHelperService', 'LfcHelperService'),
      ('FlClashCore.exe', 'LfcCore.exe'),
    ]),
    required: const ['name=LfcHelperService', 'LfcCore.exe'],
    forbidden: const ['FlClashHelperService', 'FlClashCore'],
  ),
  _BrandRule(
    'services/helper/src/service/hub.rs',
    apply: (c) => _replaceAll(c, [
      (r'\\.\pipe\FlClashCore_', r'\\.\pipe\LfcCore_'),
      ('/run/user/1000/FlClash/', '/run/user/1000/lfc/'),
      ('FlClashHelperService.exe', 'LfcHelperService.exe'),
      ('run_dir.join("FlClash")', 'run_dir.join("lfc")'),
      ('PathBuf::from("/tmp/FlClash")', 'PathBuf::from("/tmp/lfc")'),
    ]),
    required: const [
      r'\\.\pipe\LfcCore_',
      '/run/user/1000/lfc/',
      'LfcHelperService.exe',
      'run_dir.join("lfc")',
      'PathBuf::from("/tmp/lfc")',
    ],
    forbidden: const ['FlClashCore', 'FlClashHelperService', '/FlClash'],
  ),
  _BrandRule(
    'services/helper/src/service/linux.rs',
    apply: (c) => _replaceAll(c, [
      (
        'Description=FlClash Helper starts the FlClash Core',
        'Description=lfc Helper starts the lfc Core',
      ),
      ('/opt/FlClash/FlClashHelperService', '/opt/lfc/LfcHelperService'),
    ]),
    required: const [
      'Description=lfc Helper starts the lfc Core',
      '/opt/lfc/LfcHelperService',
    ],
  ),
  _BrandRule(
    'tool/src/package/release_contract.dart',
    apply: (c) => _replaceAll(c, [
      (
        r"const naming = r'`FlClash-${release.version}-${id}`';",
        r"const naming = r'`lfc-${release.version}-${id}`';",
      ),
      (r"'FlClash-$version-$expanded'", r"'lfc-$version-$expanded'"),
    ]),
    required: const [
      r"const naming = r'`lfc-${release.version}-${id}`';",
      r"'lfc-$version-$expanded'",
    ],
  ),
  _BrandRule(
    '.github/release_template.md',
    apply: (c) => _replaceAll(c, [
      (
        '/releases/download/TAG/FlClash-VERSION-',
        '/releases/download/TAG/lfc-VERSION-',
      ),
    ]),
    required: const ['/releases/download/TAG/lfc-VERSION-android-arm64.apk'],
    forbidden: const ['FlClash-VERSION-'],
  ),
  _BrandRule(
    '.github/homebrew_cask_template.rb',
    apply: (c) => _replaceAll(c, [
      ('cask "flclash" do', 'cask "lfc" do'),
      (
        '/FlClash-#{version}-macos-#{arch}.dmg',
        '/lfc-#{version}-macos-#{arch}.dmg',
      ),
      ('name "FlClash"', 'name "lfc"'),
      ('FlClash.app', 'lfc.app'),
      ('com.follow.clash', 'com.lfc'),
    ]),
    required: const [
      'cask "lfc" do',
      'lfc-#{version}-macos-#{arch}.dmg',
      'app "lfc.app"',
      'uninstall quit: "com.lfc"',
    ],
    forbidden: const ['FlClash.app', 'FlClash-#{version}', 'com.follow.clash'],
  ),
  _BrandRule(
    '.github/workflows/build.yaml',
    apply: (c) => _replaceAll(c, [
      ('echo "## FCL \$TAG"', 'echo "## lfc \$TAG"'),
      ('Custom FCL build', 'Custom lfc build'),
    ]),
    required: const ['echo "## lfc \$TAG"', 'Custom lfc build'],
    forbidden: const ['## FCL ', 'Custom FCL build'],
  ),
  _BrandRule(
    'site/assets/app.js',
    apply: (c) => _replaceAll(c, [
      (
        r'return `FlClash-${release.version}-${id}`;',
        r'return `lfc-${release.version}-${id}`;',
      ),
    ]),
    required: const [r'return `lfc-${release.version}-${id}`;'],
  ),
  _BrandRule(
    'linux/CMakeLists.txt',
    apply: (c) => _replaceAll(c, [
      (RegExp(r'set\(BINARY_NAME "[^"]+"\)'), 'set(BINARY_NAME "lfc")'),
      (
        RegExp(r'set\(APPLICATION_ID "[^"]+"\)'),
        'set(APPLICATION_ID "com.lfc")',
      ),
    ]),
    required: const ['set(BINARY_NAME "lfc")', 'set(APPLICATION_ID "com.lfc")'],
  ),
  _BrandRule(
    'linux/runner/my_application.cc',
    apply: (c) => _replaceAll(c, [
      (
        RegExp(r'gtk_header_bar_set_title\(header_bar, "[^"]+"\);'),
        'gtk_header_bar_set_title(header_bar, "lfc");',
      ),
      (
        RegExp(r'gtk_window_set_title\(window, "[^"]+"\);'),
        'gtk_window_set_title(window, "lfc");',
      ),
    ]),
    required: const [
      'gtk_header_bar_set_title(header_bar, "lfc");',
      'gtk_window_set_title(window, "lfc");',
    ],
  ),
  _BrandRule(
    'linux/packaging/deb/make_config.yaml',
    apply: (c) {
      var out = _replaceAll(c, [
        (RegExp(r'^display_name: .*$', multiLine: true), 'display_name: lfc'),
        (RegExp(r'^package_name: .*$', multiLine: true), 'package_name: lfc'),
        (RegExp(r'^generic_name: .*$', multiLine: true), 'generic_name: lfc'),
        ('flclash-helper.service', 'lfc-helper.service'),
      ]);
      out = _ensureLineAfter(
        out,
        "  - 'rm -f /etc/systemd/system/lfc-helper.service'",
        "  - 'rm -f /run/lfc/helper.sock'",
      );
      out = _ensureLineAfter(
        out,
        '  - x-scheme-handler/flclash',
        '  - x-scheme-handler/lfc',
      );
      return out;
    },
    required: const [
      'display_name: lfc',
      'package_name: lfc',
      'generic_name: lfc',
      'lfc-helper.service',
      '/run/lfc/helper.sock',
      'x-scheme-handler/lfc',
    ],
  ),
  _BrandRule(
    'linux/packaging/rpm/make_config.yaml',
    apply: (c) {
      var out = _replaceAll(c, [
        (RegExp(r'^display_name: .*$', multiLine: true), 'display_name: lfc'),
        (RegExp(r'^generic_name: .*$', multiLine: true), 'generic_name: lfc'),
        ('flclash-helper.service', 'lfc-helper.service'),
      ]);
      out = _ensureLineAfter(
        out,
        "  - 'rm -f /etc/systemd/system/lfc-helper.service'",
        "  - 'rm -f /run/lfc/helper.sock'",
      );
      out = _ensureLineAfter(
        out,
        '  - x-scheme-handler/flclash',
        '  - x-scheme-handler/lfc',
      );
      return out;
    },
    required: const [
      'display_name: lfc',
      'generic_name: lfc',
      'lfc-helper.service',
      '/run/lfc/helper.sock',
      'x-scheme-handler/lfc',
    ],
  ),
  _BrandRule(
    'linux/packaging/appimage/make_config.yaml',
    apply: (c) {
      final out = _replaceAll(c, [
        (RegExp(r'^display_name: .*$', multiLine: true), 'display_name: lfc'),
        (RegExp(r'^generic_name: .*$', multiLine: true), 'generic_name: lfc'),
      ]);
      return _ensureLineAfter(
        out,
        '  - x-scheme-handler/flclash',
        '  - x-scheme-handler/lfc',
      );
    },
    required: const [
      'display_name: lfc',
      'generic_name: lfc',
      'x-scheme-handler/lfc',
    ],
  ),
  _BrandRule(
    'tool/ci/verify_lzc_bridge.sh',
    apply: (c) => _replaceAll(c, [
      (
        RegExp(r'binary_name="\$\{LINUX_BINARY_NAME:-[^}]+\}"'),
        r'binary_name="${LINUX_BINARY_NAME:-lfc}"',
      ),
    ]),
    required: const [r'binary_name="${LINUX_BINARY_NAME:-lfc}"'],
  ),
  _BrandRule(
    'macos/Runner/Configs/AppInfo.xcconfig',
    apply: (c) => _replaceAll(c, [
      (RegExp(r'^PRODUCT_NAME = .*$', multiLine: true), 'PRODUCT_NAME = lfc'),
      (
        RegExp(r'^PRODUCT_BUNDLE_IDENTIFIER = .*$', multiLine: true),
        'PRODUCT_BUNDLE_IDENTIFIER = com.lfc',
      ),
    ]),
    required: const [
      'PRODUCT_NAME = lfc',
      'PRODUCT_BUNDLE_IDENTIFIER = com.lfc',
    ],
  ),
  _BrandRule(
    'macos/Runner/Info.plist',
    apply: (c) => _ensureLineAfter(
      c,
      '\t\t\t\t<string>flclash</string>',
      '\t\t\t\t<string>lfc</string>',
    ),
    required: const [
      '<string>clash</string>',
      '<string>clashmeta</string>',
      '<string>flclash</string>',
      '<string>lfc</string>',
    ],
  ),
  _BrandRule(
    'macos/Runner.xcodeproj/project.pbxproj',
    apply: (c) => _replaceAll(c, [
      ('FlClashCore', 'LfcCore'),
      ('FlClash.app', 'lfc.app'),
      (
        RegExp(r'INFOPLIST_KEY_CFBundleDisplayName = [^;]+;'),
        'INFOPLIST_KEY_CFBundleDisplayName = lfc;',
      ),
      (
        'PRODUCT_BUNDLE_IDENTIFIER = com.follow.clash.debug;',
        'PRODUCT_BUNDLE_IDENTIFIER = com.lfc.debug;',
      ),
      (
        'PRODUCT_BUNDLE_IDENTIFIER = com.follow.flClash.RunnerTests;',
        'PRODUCT_BUNDLE_IDENTIFIER = com.lfc.RunnerTests;',
      ),
    ]),
    required: const [
      'LfcCore',
      'lfc.app',
      'INFOPLIST_KEY_CFBundleDisplayName = lfc;',
      'PRODUCT_BUNDLE_IDENTIFIER = com.lfc.debug;',
      'PRODUCT_BUNDLE_IDENTIFIER = com.lfc.RunnerTests;',
    ],
    forbidden: const ['FlClashCore', 'FlClash.app', 'com.follow.clash'],
  ),
  _BrandRule(
    'macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme',
    apply: (c) => _replaceAll(c, [
      ('BuildableName = "FlClash.app"', 'BuildableName = "lfc.app"'),
    ]),
    required: const ['BuildableName = "lfc.app"'],
    forbidden: const ['FlClash.app'],
  ),
  _BrandRule(
    'macos/packaging/dmg/make_config.yaml',
    apply: (c) => _replaceAll(c, [
      (RegExp(r'^title: .*$', multiLine: true), 'title: lfc'),
      ('path: FlClash.app', 'path: lfc.app'),
    ]),
    required: const ['title: lfc', 'path: lfc.app'],
  ),
  _BrandRule(
    'windows/CMakeLists.txt',
    apply: (c) => _replaceAll(c, [
      (RegExp(r'set\(BINARY_NAME "[^"]+"\)'), 'set(BINARY_NAME "lfc")'),
    ]),
    required: const ['set(BINARY_NAME "lfc")'],
  ),
  _BrandRule(
    'windows/runner/main.cpp',
    apply: (c) => _replaceAll(c, [
      (RegExp(r'window\.Create\(L"[^"]+"'), 'window.Create(L"lfc"'),
    ]),
    required: const ['window.Create(L"lfc"'],
  ),
  _BrandRule(
    'windows/runner/Runner.rc',
    apply: (c) => _replaceAll(c, [
      (
        RegExp(r'VALUE "CompanyName", "[^"]+" "\\0"'),
        'VALUE "CompanyName", "com.lfc" "\\0"',
      ),
      (
        RegExp(r'VALUE "FileDescription", "[^"]+" "\\0"'),
        'VALUE "FileDescription", "lfc" "\\0"',
      ),
      (
        RegExp(r'VALUE "InternalName", "[^"]+" "\\0"'),
        'VALUE "InternalName", "lfc" "\\0"',
      ),
      (
        RegExp(r'VALUE "OriginalFilename", "[^"]+" "\\0"'),
        'VALUE "OriginalFilename", "lfc.exe" "\\0"',
      ),
      (
        RegExp(r'VALUE "ProductName", "[^"]+" "\\0"'),
        'VALUE "ProductName", "lfc" "\\0"',
      ),
    ]),
    required: const [
      'VALUE "CompanyName", "com.lfc" "\\0"',
      'VALUE "FileDescription", "lfc" "\\0"',
      'VALUE "InternalName", "lfc" "\\0"',
      'VALUE "OriginalFilename", "lfc.exe" "\\0"',
      'VALUE "ProductName", "lfc" "\\0"',
    ],
  ),
  _BrandRule(
    'windows/packaging/exe/make_config.yaml',
    apply: (c) => _replaceAll(c, [
      (
        RegExp(r'^app_id: .*$', multiLine: true),
        'app_id: E7C4B912-3D5A-4F86-9A21-6C8E4B7F1D3A',
      ),
      (RegExp(r'^app_name: .*$', multiLine: true), 'app_name: lfc'),
      (RegExp(r'^publisher: .*$', multiLine: true), 'publisher: xxnuo'),
      (
        RegExp(r'^publisher_url: .*$', multiLine: true),
        'publisher_url: https://github.com/xxnuo/FlClash',
      ),
      (RegExp(r'^display_name: .*$', multiLine: true), 'display_name: lfc'),
      (
        RegExp(r'^executable_name: .*$', multiLine: true),
        'executable_name: lfc.exe',
      ),
    ]),
    required: const [
      'app_id: E7C4B912-3D5A-4F86-9A21-6C8E4B7F1D3A',
      'app_name: lfc',
      'publisher: xxnuo',
      'publisher_url: https://github.com/xxnuo/FlClash',
      'display_name: lfc',
      'executable_name: lfc.exe',
    ],
  ),
  _BrandRule(
    'windows/packaging/exe/inno_setup.iss',
    apply: (c) => _replaceAll(c, [
      (
        'Get-Process -Name FlClash,FlClashCore,FlClashHelperService',
        'Get-Process -Name lfc,LfcCore,LfcHelperService',
      ),
      ('FlClashHelperService.exe', 'LfcHelperService.exe'),
      (
        "Result := ['clash', 'clashmeta', 'flclash'];",
        "Result := ['clash', 'clashmeta', 'flclash', 'lfc'];",
      ),
      (r'{userappdata}\com.follow\clash', r'{userappdata}\com.lfc\lfc'),
      (r'{localappdata}\com.follow\clash', r'{localappdata}\com.lfc\lfc'),
      (r'{userappdata}\com.follow', r'{userappdata}\com.lfc'),
      (r'{localappdata}\com.follow', r'{localappdata}\com.lfc'),
    ]),
    required: const [
      'Get-Process -Name lfc,LfcCore,LfcHelperService',
      'LfcHelperService.exe',
      "Result := ['clash', 'clashmeta', 'flclash', 'lfc'];",
      r'{userappdata}\com.lfc\lfc',
      r'{localappdata}\com.lfc\lfc',
    ],
  ),
  _BrandRule(
    'android/app/build.gradle.kts',
    apply: (c) => _replaceAll(c, [
      (RegExp(r'applicationId = "[^"]+"'), 'applicationId = "com.lfc"'),
    ]),
    required: const [
      'namespace = "com.follow.clash"',
      'applicationId = "com.lfc"',
    ],
  ),
  _BrandRule(
    'android/common/src/main/res/values/strings.xml',
    apply: (c) => _replaceAll(c, [
      (
        RegExp(r'<string name="app_name">[^<]+</string>'),
        '<string name="app_name">lfc</string>',
      ),
      (
        RegExp(r'<string name="service_channel_name">[^<]+</string>'),
        '<string name="service_channel_name">lfc Service</string>',
      ),
    ]),
    required: const [
      '<string name="app_name">lfc</string>',
      '<string name="service_channel_name">lfc Service</string>',
    ],
  ),
  _BrandRule(
    'android/app/src/debug/AndroidManifest.xml',
    apply: (c) => _replaceAll(c, [
      (RegExp(r'android:label="[^"]+"'), 'android:label="lfc Debug"'),
    ]),
    required: const ['android:label="lfc Debug"'],
  ),
  _BrandRule(
    'android/app/src/main/AndroidManifest.xml',
    apply: (c) => _ensureLineAfter(
      c,
      '                <data android:scheme="flclash" />',
      '                <data android:scheme="lfc" />',
    ),
    required: const [
      '<data android:scheme="clash" />',
      '<data android:scheme="clashmeta" />',
      '<data android:scheme="flclash" />',
      '<data android:scheme="lfc" />',
    ],
  ),
  _BrandRule(
    'android/app/src/main/kotlin/com/follow/clash/models/State.kt',
    apply: (c) => _replaceAll(c, [
      (
        RegExp(r'val currentProfileName: String = "[^"]+",'),
        'val currentProfileName: String = "lfc",',
      ),
    ]),
    required: const ['val currentProfileName: String = "lfc",'],
  ),
  _BrandRule(
    'android/service/src/main/java/com/follow/clash/service/models/NotificationParams.kt',
    apply: (c) => _replaceAll(c, [
      (RegExp(r'val title: String = "[^"]+",'), 'val title: String = "lfc",'),
    ]),
    required: const ['val title: String = "lfc",'],
  ),
  _BrandRule(
    'android/service/src/main/java/com/follow/clash/service/modules/NotificationModule.kt',
    apply: (c) => _replaceAll(c, [
      (RegExp(r'setContentTitle\("[^"]+"\)'), 'setContentTitle("lfc")'),
    ]),
    required: const ['setContentTitle("lfc")'],
  ),
];

void main(List<String> args) {
  final check = args.contains('--check');
  final failures = <String>[];
  var updated = 0;

  for (final rule in _rules) {
    final file = File(rule.path);
    if (!file.existsSync()) {
      failures.add('${rule.path}: file missing');
      continue;
    }
    final current = file.readAsStringSync();
    final next = rule.apply(current);
    final evaluated = check ? current : next;

    if (next != current) {
      if (check) {
        failures.add('${rule.path}: brand drift detected');
      } else {
        file.writeAsStringSync(next);
        updated++;
      }
    }
    for (final needle in rule.required) {
      if (!evaluated.contains(needle)) {
        failures.add('${rule.path}: missing `$needle`');
      }
    }
    for (final needle in rule.forbidden) {
      if (evaluated.contains(needle)) {
        failures.add('${rule.path}: still contains `$needle`');
      }
    }
  }

  if (failures.isNotEmpty) {
    for (final failure in failures) {
      stderr.writeln(failure);
    }
    exitCode = 1;
    return;
  }

  stdout.writeln(
    check
        ? 'lfc brand verified (${_rules.length} files)'
        : 'lfc brand applied ($updated updated, ${_rules.length} checked)',
  );
}
