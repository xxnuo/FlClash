import 'dart:io';

import 'package:path/path.dart' as p;

import 'context.dart';
import 'macos.dart';
import 'steps.dart';

Future<void> bundleLazyCatSidecar(PackageContext context, String stage) async {
  final sidecar = File(context.path('$macosProductsPath/lzc-bridge'));
  if (!sidecar.existsSync()) return;
  final appPath = macosAppPath(context);
  final dest = p.join(
    stage,
    p.basename(appPath),
    'Contents',
    'MacOS',
    'lzc-bridge',
  );
  sidecar.copySync(dest);
  await Command('chmod', ['+x', dest]).run(verbose: false);
  await Command('codesign', [
    '--force',
    '--sign',
    '-',
    dest,
  ]).run(verbose: false);
}
