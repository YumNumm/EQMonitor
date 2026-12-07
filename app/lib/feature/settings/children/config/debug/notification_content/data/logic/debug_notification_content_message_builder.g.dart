// GENERATED CODE - DO NOT MODIFY BY HAND

// ignore_for_file: type=lint, type=warning, duplicate_ignore, unused_element_parameter

part of 'debug_notification_content_message_builder.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(debugNotificationContentMessageBuilder)
final debugNotificationContentMessageBuilderProvider =
    DebugNotificationContentMessageBuilderProvider._();

final class DebugNotificationContentMessageBuilderProvider
    extends
        $FunctionalProvider<
          DebugNotificationContentMessageBuilder,
          DebugNotificationContentMessageBuilder,
          DebugNotificationContentMessageBuilder
        >
    with $Provider<DebugNotificationContentMessageBuilder> {
  DebugNotificationContentMessageBuilderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'debugNotificationContentMessageBuilderProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() =>
      _$debugNotificationContentMessageBuilderHash();

  @$internal
  @override
  $ProviderElement<DebugNotificationContentMessageBuilder> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DebugNotificationContentMessageBuilder create(Ref ref) {
    return debugNotificationContentMessageBuilder(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DebugNotificationContentMessageBuilder value) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<DebugNotificationContentMessageBuilder>(value),
    );
  }
}

String _$debugNotificationContentMessageBuilderHash() =>
    r'a0c822b3069e997070ed3fa2f62ec64c3287cc0a';
