import 'dart:io';
import 'dart:typed_data';

import 'types.dart';

const List<String> lazyCatBaseAddresses = <String>['fc03:1136:3800::/40'];

final _prefixPattern = RegExp(r'^(0|[1-9][0-9]{0,2})$');
final _whitespacePattern = RegExp(r'\s');
final _targetSeparators = RegExp(r'[\n,，;；]+');

({Uint8List bytes, int prefix})? _parseAddressPrefix(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty ||
      trimmed.contains('%') ||
      _whitespacePattern.hasMatch(trimmed)) {
    return null;
  }
  final slash = trimmed.indexOf('/');
  if (slash >= 0) {
    if (trimmed.indexOf('/', slash + 1) >= 0) {
      return null;
    }
    final rawHost = trimmed.substring(0, slash);
    final rawPrefix = trimmed.substring(slash + 1);
    if (!_prefixPattern.hasMatch(rawPrefix)) {
      return null;
    }
    final parsedHost = _parseHost(rawHost);
    if (parsedHost == null) {
      return null;
    }
    final bits = parsedHost.rawAddress.length * 8;
    final prefix = int.parse(rawPrefix);
    if (prefix < 0 || prefix > bits) {
      return null;
    }
    return (bytes: _maskPrefix(parsedHost.rawAddress, prefix), prefix: prefix);
  }
  final parsedHost = _parseHost(trimmed);
  if (parsedHost == null) {
    return null;
  }
  return (
    bytes: parsedHost.rawAddress,
    prefix: parsedHost.rawAddress.length * 8,
  );
}

InternetAddress? _parseHost(String rawHost) {
  if (rawHost.isEmpty) {
    return null;
  }
  final bracketed = rawHost.startsWith('[') && rawHost.endsWith(']');
  final host = bracketed ? rawHost.substring(1, rawHost.length - 1) : rawHost;
  final parsed = InternetAddress.tryParse(host);
  if (parsed == null) {
    return null;
  }
  if (bracketed && parsed.type != InternetAddressType.IPv6) {
    return null;
  }
  return parsed;
}

Uint8List _maskPrefix(Uint8List raw, int prefix) {
  final masked = Uint8List(raw.length);
  for (var i = 0; i < raw.length; i++) {
    final remaining = prefix - i * 8;
    if (remaining >= 8) {
      masked[i] = raw[i];
    } else if (remaining > 0) {
      masked[i] = raw[i] & ((0xFF << (8 - remaining)) & 0xFF);
    } else {
      masked[i] = 0;
    }
  }
  return masked;
}

bool _isCoveredByCidr(String candidateCidr, String parentCidr) {
  final candidate = _parseAddressPrefix(candidateCidr);
  final parent = _parseAddressPrefix(parentCidr);
  if (candidate == null ||
      parent == null ||
      candidate.bytes.length != parent.bytes.length ||
      candidate.prefix < parent.prefix) {
    return false;
  }
  final maskedCandidate = _maskPrefix(candidate.bytes, parent.prefix);
  for (var i = 0; i < maskedCandidate.length; i++) {
    if (maskedCandidate[i] != parent.bytes[i]) {
      return false;
    }
  }
  return true;
}

String normalizeLazyCatAddress(String raw) {
  final parsed = _parseAddressPrefix(raw);
  if (parsed == null) {
    return '';
  }
  final address = InternetAddress.fromRawAddress(parsed.bytes).address;
  return '$address/${parsed.prefix}';
}

List<String> collectLazyCatAddresses(
  List<LazyCatBoxInfo> boxes, {
  List<String> extraAddresses = const <String>[],
}) {
  final addresses = <String>{...lazyCatBaseAddresses};
  for (final box in boxes) {
    final normalized = normalizeLazyCatAddress(box.boxVirtualIp);
    if (normalized.isEmpty) {
      continue;
    }
    if (!lazyCatBaseAddresses.any(
      (base) => _isCoveredByCidr(normalized, base),
    )) {
      addresses.add(normalized);
    }
  }
  for (final raw in extraAddresses) {
    final normalized = normalizeLazyCatAddress(raw);
    if (normalized.isNotEmpty) {
      addresses.add(normalized);
    }
  }
  final sorted = addresses.toList()..sort();
  return List<String>.unmodifiable(sorted);
}

({List<String> domains, List<String> addresses}) splitLazyCatTargets(
  String rawInput,
) {
  final seenDomains = <String>{};
  final seenAddresses = <String>{};
  final domains = <String>[];
  final addresses = <String>[];
  for (final part in rawInput.split(_targetSeparators)) {
    final trimmed = part.trim();
    if (trimmed.isEmpty) {
      continue;
    }
    final address = normalizeLazyCatAddress(trimmed);
    if (address.isNotEmpty) {
      if (seenAddresses.add(address)) {
        addresses.add(address);
      }
      continue;
    }
    if (trimmed.contains('/')) {
      continue;
    }
    if (seenDomains.add(trimmed.toLowerCase())) {
      domains.add(trimmed);
    }
  }
  return (domains: domains, addresses: addresses);
}
