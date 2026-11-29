// GENERATED CODE - DO NOT MODIFY BY HAND

// ignore_for_file: type=lint, type=warning, duplicate_ignore, unused_element_parameter

part of 'home_map_selection_action.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(homeMapSelectionAction)
final homeMapSelectionActionProvider = HomeMapSelectionActionProvider._();

final class HomeMapSelectionActionProvider
    extends
        $FunctionalProvider<
          HomeMapSelectionAction,
          HomeMapSelectionAction,
          HomeMapSelectionAction
        >
    with $Provider<HomeMapSelectionAction> {
  HomeMapSelectionActionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'homeMapSelectionActionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$homeMapSelectionActionHash();

  @$internal
  @override
  $ProviderElement<HomeMapSelectionAction> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HomeMapSelectionAction create(Ref ref) {
    return homeMapSelectionAction(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HomeMapSelectionAction value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HomeMapSelectionAction>(value),
    );
  }
}

String _$homeMapSelectionActionHash() =>
    r'eb9a9b646a70e342f888f275e7052d1d1d0f68c7';
