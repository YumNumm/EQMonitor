// GENERATED CODE - DO NOT MODIFY BY HAND

// ignore_for_file: type=lint, type=warning, duplicate_ignore, unused_element_parameter

part of 'notification_content_debug_data_source.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(notificationContentDebugDataSource)
final notificationContentDebugDataSourceProvider =
    NotificationContentDebugDataSourceProvider._();

final class NotificationContentDebugDataSourceProvider
    extends
        $FunctionalProvider<
          NotificationContentDebugDataSource,
          NotificationContentDebugDataSource,
          NotificationContentDebugDataSource
        >
    with $Provider<NotificationContentDebugDataSource> {
  NotificationContentDebugDataSourceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'notificationContentDebugDataSourceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() =>
      _$notificationContentDebugDataSourceHash();

  @$internal
  @override
  $ProviderElement<NotificationContentDebugDataSource> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  NotificationContentDebugDataSource create(Ref ref) {
    return notificationContentDebugDataSource(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(NotificationContentDebugDataSource value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<NotificationContentDebugDataSource>(
        value,
      ),
    );
  }
}

String _$notificationContentDebugDataSourceHash() =>
    r'2c894efebdf1df917f128422a25e947bc28b33bf';
