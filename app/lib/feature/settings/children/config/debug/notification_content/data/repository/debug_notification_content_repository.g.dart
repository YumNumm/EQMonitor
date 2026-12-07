// GENERATED CODE - DO NOT MODIFY BY HAND

// ignore_for_file: type=lint, type=warning, duplicate_ignore, unused_element_parameter

part of 'debug_notification_content_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(debugNotificationContentRepository)
final debugNotificationContentRepositoryProvider =
    DebugNotificationContentRepositoryProvider._();

final class DebugNotificationContentRepositoryProvider
    extends
        $FunctionalProvider<
          AsyncValue<DebugNotificationContentRepository>,
          DebugNotificationContentRepository,
          FutureOr<DebugNotificationContentRepository>
        >
    with
        $FutureModifier<DebugNotificationContentRepository>,
        $FutureProvider<DebugNotificationContentRepository> {
  DebugNotificationContentRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'debugNotificationContentRepositoryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() =>
      _$debugNotificationContentRepositoryHash();

  @$internal
  @override
  $FutureProviderElement<DebugNotificationContentRepository> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<DebugNotificationContentRepository> create(Ref ref) {
    return debugNotificationContentRepository(ref);
  }
}

String _$debugNotificationContentRepositoryHash() =>
    r'8f2d8570222a3c4ec22df7a9a44c8e288df0e48d';
