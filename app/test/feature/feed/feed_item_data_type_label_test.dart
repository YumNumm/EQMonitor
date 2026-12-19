import 'package:eqmonitor/feature/feed/data/model/feed_items.dart';
import 'package:eqmonitor/feature/feed/ui/component/feed_item_card.dart';
import 'package:eqmonitor_api/eqmonitor_api.dart' as api;
import 'package:flutter_test/flutter_test.dart';

FeedItemData _nankai(String telegramType) => api.FeedItemDataUnion.fromJson({
  'type': 'EARTHQUAKE_NANKAI',
  'infoType': 'PUBLICATION',
  'telegramType': telegramType,
}).toFeedItemData();

void main() {
  test('南海トラフ地震臨時情報は「南海トラフ」と表示する', () {
    expect(_nankai('南海トラフ地震臨時情報').typeLabel, '南海トラフ');
  });

  test('南海トラフ地震関連解説情報は「南海トラフ」と表示する', () {
    expect(_nankai('南海トラフ地震関連解説情報').typeLabel, '南海トラフ');
  });

  test('北海道・三陸沖後発地震注意情報は「後発地震注意情報」と表示する', () {
    expect(_nankai('北海道・三陸沖後発地震注意情報').typeLabel, '後発地震注意情報');
  });
}
