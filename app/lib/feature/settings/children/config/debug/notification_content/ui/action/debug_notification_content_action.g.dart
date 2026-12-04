// GENERATED CODE - DO NOT MODIFY BY HAND

// ignore_for_file: type=lint, type=warning, duplicate_ignore, unused_element_parameter

part of 'debug_notification_content_action.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(debugNotificationContentAction)
final debugNotificationContentActionProvider =
    DebugNotificationContentActionProvider._();

final class DebugNotificationContentActionProvider
    extends
        $FunctionalProvider<
          DebugNotificationContentAction,
          DebugNotificationContentAction,
          DebugNotificationContentAction
        >
    with $Provider<DebugNotificationContentAction> {
  DebugNotificationContentActionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'debugNotificationContentActionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$debugNotificationContentActionHash();

  @$internal
  @override
  $ProviderElement<DebugNotificationContentAction> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DebugNotificationContentAction create(Ref ref) {
    return debugNotificationContentAction(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DebugNotificationContentAction value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DebugNotificationContentAction>(
        value,
      ),
    );
  }
}

String _$debugNotificationContentActionHash() =>
    r'4b8a81f35cda98d15fab0bba3379c9fe8c9a365a';
