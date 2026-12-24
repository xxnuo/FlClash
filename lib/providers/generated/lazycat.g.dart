// GENERATED CODE - DO NOT MODIFY BY HAND

part of '../lazycat.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(lazyCatRuntimeManager)
final lazyCatRuntimeManagerProvider = LazyCatRuntimeManagerProvider._();

final class LazyCatRuntimeManagerProvider
    extends
        $FunctionalProvider<
          LazyCatRuntimeManager,
          LazyCatRuntimeManager,
          LazyCatRuntimeManager
        >
    with $Provider<LazyCatRuntimeManager> {
  LazyCatRuntimeManagerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lazyCatRuntimeManagerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lazyCatRuntimeManagerHash();

  @$internal
  @override
  $ProviderElement<LazyCatRuntimeManager> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  LazyCatRuntimeManager create(Ref ref) {
    return lazyCatRuntimeManager(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LazyCatRuntimeManager value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LazyCatRuntimeManager>(value),
    );
  }
}

String _$lazyCatRuntimeManagerHash() =>
    r'2bccbc109bdb5fadc970a5a66aebe1572db4b073';

@ProviderFor(LazyCatRuntime)
final lazyCatRuntimeProvider = LazyCatRuntimeProvider._();

final class LazyCatRuntimeProvider
    extends $NotifierProvider<LazyCatRuntime, LazyCatRuntimeSnapshot> {
  LazyCatRuntimeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lazyCatRuntimeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lazyCatRuntimeHash();

  @$internal
  @override
  LazyCatRuntime create() => LazyCatRuntime();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LazyCatRuntimeSnapshot value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LazyCatRuntimeSnapshot>(value),
    );
  }
}

String _$lazyCatRuntimeHash() => r'60a26e9cd75a12a71f71cb85f9d1a26f3c2edc4a';

abstract class _$LazyCatRuntime extends $Notifier<LazyCatRuntimeSnapshot> {
  LazyCatRuntimeSnapshot build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<LazyCatRuntimeSnapshot, LazyCatRuntimeSnapshot>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<LazyCatRuntimeSnapshot, LazyCatRuntimeSnapshot>,
              LazyCatRuntimeSnapshot,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(lazyCatPatchArg)
final lazyCatPatchArgProvider = LazyCatPatchArgProvider._();

final class LazyCatPatchArgProvider
    extends
        $FunctionalProvider<LazyCatPatchArg, LazyCatPatchArg, LazyCatPatchArg>
    with $Provider<LazyCatPatchArg> {
  LazyCatPatchArgProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lazyCatPatchArgProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lazyCatPatchArgHash();

  @$internal
  @override
  $ProviderElement<LazyCatPatchArg> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  LazyCatPatchArg create(Ref ref) {
    return lazyCatPatchArg(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LazyCatPatchArg value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LazyCatPatchArg>(value),
    );
  }
}

String _$lazyCatPatchArgHash() => r'0dd264abe2001cab668764eef00c3f26e3593660';

@ProviderFor(LazyCatAction)
final lazyCatActionProvider = LazyCatActionProvider._();

final class LazyCatActionProvider
    extends $NotifierProvider<LazyCatAction, void> {
  LazyCatActionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lazyCatActionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lazyCatActionHash();

  @$internal
  @override
  LazyCatAction create() => LazyCatAction();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$lazyCatActionHash() => r'c4a41400c68e6d2796bd95c4424b389a7d674c3e';

abstract class _$LazyCatAction extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<void, void>,
              void,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
