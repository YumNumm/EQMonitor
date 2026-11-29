// GENERATED CODE - DO NOT MODIFY BY HAND

// ignore_for_file: type=lint, type=warning, duplicate_ignore, unused_element_parameter

part of 'eew_display_index_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(EewDisplayIndex)
final eewDisplayIndexProvider = EewDisplayIndexProvider._();

final class EewDisplayIndexProvider
    extends $NotifierProvider<EewDisplayIndex, Map<String, int>> {
  EewDisplayIndexProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'eewDisplayIndexProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$eewDisplayIndexHash();

  @$internal
  @override
  EewDisplayIndex create() => EewDisplayIndex();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<String, int> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<String, int>>(value),
    );
  }
}

String _$eewDisplayIndexHash() => r'7a3aabfe45eebbfbc068d80c1d3af0c4e1c33db4';

abstract class _$EewDisplayIndex extends $Notifier<Map<String, int>> {
  Map<String, int> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<Map<String, int>, Map<String, int>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<Map<String, int>, Map<String, int>>,
              Map<String, int>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
