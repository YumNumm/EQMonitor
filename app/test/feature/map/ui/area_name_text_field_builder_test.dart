import 'package:eqmonitor/feature/map/ui/area_name_text_field_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const builder = AreaNameTextFieldBuilder();

  group('forPolygons', () {
    test('英数字・記号を含む名前だけを区域コードで引き、それ以外はタイルの名前を使うこと', () {
      expect(
        builder.forPolygons(
          codeProperty: 'code',
          namesByCode: {'350': '東京都23区', '351': '東京都多摩東部'},
        ),
        [
          'match',
          ['get', 'code'],
          '350',
          '東京都23区',
          ['get', 'name'],
        ],
      );
    });

    test('引く名前が無いときは match を作らずタイルの名前を使うこと', () {
      expect(
        builder.forPolygons(
          codeProperty: 'regioncode',
          namesByCode: {'1310100': '千代田区'},
        ),
        ['get', 'name'],
      );
    });
  });

  group('forLabelPoints', () {
    test('すべての名前を区域コードで引き、名前の無い区域は空にすること', () {
      expect(
        builder.forLabelPoints(
          codeProperty: 'code',
          namesByCode: {'350': '東京都23区', '351': '東京都多摩東部', '999': ''},
        ),
        [
          'match',
          ['get', 'code'],
          '350',
          '東京都23区',
          '351',
          '東京都多摩東部',
          '',
        ],
      );
    });

    test('名前が無いときは match を作らず空にすること', () {
      expect(
        builder.forLabelPoints(codeProperty: 'code', namesByCode: const {}),
        ['literal', ''],
      );
    });
  });
}
