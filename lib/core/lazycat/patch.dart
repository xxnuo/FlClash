import 'package:collection/collection.dart';
import 'package:fl_clash/common/recipe.dart';
import 'package:flutter/foundation.dart';

@immutable
final class LazyCatPatchArg {
  final bool? enable;
  final String? proxyAddr;
  final String? username;
  final String? password;
  final List<String>? domains;
  final List<String>? cidrs;
  final String? bypassExecutable;

  const LazyCatPatchArg({
    this.enable,
    this.proxyAddr,
    this.username,
    this.password,
    this.domains,
    this.cidrs,
    this.bypassExecutable,
  });

  Map<String, Object?> toJson() => {
    'enable': ?enable,
    'proxy-addr': ?proxyAddr,
    'username': ?username,
    'password': ?password,
    'domains': ?domains,
    'cidrs': ?cidrs,
    'bypass-executable': ?bypassExecutable,
  };

  @override
  bool operator ==(Object other) =>
      other is LazyCatPatchArg &&
      const DeepCollectionEquality().equals(toJson(), other.toJson());

  @override
  int get hashCode => const DeepCollectionEquality().hash(toJson());
}

List<PatchEntry> lazycatPatchEntries(LazyCatPatchArg? patch) {
  if (patch == null || patch.enable != true) {
    return const [
      PatchEntry.delete(['lazycat']),
    ];
  }
  return [
    PatchEntry.replace(['lazycat'], patch.toJson()),
  ];
}
