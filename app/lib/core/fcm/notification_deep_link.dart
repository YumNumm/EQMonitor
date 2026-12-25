sealed class const NotificationDeepLink() {
  static const _internalScheme = 'eqmonitor';
  // 通知(link)とOSディープリンク(app_links)は意図的に同一の許可リストを共用する。
  // 流入経路によって開ける画面が変わると契約が二重化するため。
  // `/earthquake-history` を通知 link で受けるのもこの統一の一部。
  static const _allowedPathPrefixes = [
    '/earthquake-history-details/',
    '/feed/source/',
  ];
  static const _allowedExactPaths = [
    '/earthquake-history',
    '/earthquake-history/search',
    '/settings/notification/test',
  ];

  static NotificationDeepLink? fromUri(Uri uri) {
    if (uri.scheme == _internalScheme) {
      if (_allowedExactPaths.contains(uri.path) ||
          _allowedPathPrefixes.any(uri.path.startsWith)) {
        return NotificationRouteLink(
          location: Uri(
            path: uri.path,
            query: uri.hasQuery ? uri.query : null,
          ).toString(),
        );
      }
      return null;
    }
    if (uri.scheme == 'https' || uri.scheme == 'http') {
      return NotificationUrlLink(uri: uri);
    }
    return null;
  }

  /// OS から渡された書類（リプレイファイル）は app_links 経由でのみ受け付け、
  /// 通知の link からは開かせない。
  static NotificationDeepLink? fromAppLinkUri(Uri uri) => switch (uri.scheme) {
    'file' || 'content' => NotificationRouteLink(
      location: Uri(
        path: '/replay/open',
        queryParameters: {'source': uri.toString()},
      ).toString(),
    ),
    'eqmonitor' when uri.path == '/' => const NotificationRouteLink(
      location: '/',
    ),
    _ => fromUri(uri),
  };

  static NotificationDeepLink? fromData(Map<String, Object?> data) {
    if (data['isTest'] == 'true' || data['type'] == 'TEST') {
      return const NotificationRouteLink(
        location: '/settings/notification/test',
      );
    }
    final link = data['link'];
    if (link is String) {
      final uri = Uri.tryParse(link);
      if (uri != null) {
        final result = fromUri(uri);
        if (result != null) {
          return result;
        }
      }
    }
    final eventId = data['eventId'];
    if (eventId is String && eventId.isNotEmpty) {
      return NotificationRouteLink(
        location: switch (data['type']) {
          'EARTHQUAKE' => '/earthquake-history-details/$eventId',
          _ => '/',
        },
      );
    }
    return null;
  }
}

class const NotificationRouteLink({required final String location})
    extends NotificationDeepLink;

class const NotificationUrlLink({required final Uri uri})
    extends NotificationDeepLink;
