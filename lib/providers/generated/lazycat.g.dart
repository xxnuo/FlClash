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

String _$lazyCatPatchArgHash() => r'aaca641543e15c092cec9e6b975b5507b9022756';

@ProviderFor(LazyCatUpdateStates)
final lazyCatUpdateStatesProvider = LazyCatUpdateStatesProvider._();

final class LazyCatUpdateStatesProvider
    extends
        $NotifierProvider<
          LazyCatUpdateStates,
          Map<String, LazyCatSystemUpdateCheckResult>
        > {
  LazyCatUpdateStatesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lazyCatUpdateStatesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lazyCatUpdateStatesHash();

  @$internal
  @override
  LazyCatUpdateStates create() => LazyCatUpdateStates();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(
    Map<String, LazyCatSystemUpdateCheckResult> value,
  ) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<Map<String, LazyCatSystemUpdateCheckResult>>(
            value,
          ),
    );
  }
}

String _$lazyCatUpdateStatesHash() =>
    r'31d5822509947d0c56d8c1ceed74a3139afef36a';

abstract class _$LazyCatUpdateStates
    extends $Notifier<Map<String, LazyCatSystemUpdateCheckResult>> {
  Map<String, LazyCatSystemUpdateCheckResult> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              Map<String, LazyCatSystemUpdateCheckResult>,
              Map<String, LazyCatSystemUpdateCheckResult>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                Map<String, LazyCatSystemUpdateCheckResult>,
                Map<String, LazyCatSystemUpdateCheckResult>
              >,
              Map<String, LazyCatSystemUpdateCheckResult>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(LazyCatUnreadCount)
final lazyCatUnreadCountProvider = LazyCatUnreadCountProvider._();

final class LazyCatUnreadCountProvider
    extends $NotifierProvider<LazyCatUnreadCount, int> {
  LazyCatUnreadCountProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'lazyCatUnreadCountProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$lazyCatUnreadCountHash();

  @$internal
  @override
  LazyCatUnreadCount create() => LazyCatUnreadCount();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$lazyCatUnreadCountHash() =>
    r'2b3796437f27382d479d29b5e0e58ec3be20c95f';

abstract class _$LazyCatUnreadCount extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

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

String _$lazyCatActionHash() => r'524ae88332651b050617702f704723380dccddfe';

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
