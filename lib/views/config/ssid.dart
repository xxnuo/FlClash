import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SSIDView extends ConsumerStatefulWidget {
  const SSIDView({super.key});

  @override
  ConsumerState createState() => _SSIDViewState();
}

class _SSIDViewState extends ConsumerState<SSIDView> {
  @override
  Widget build(BuildContext context) {
    return const CommonScaffold(body: SizedBox(), title: '按需运行');
  }
}
