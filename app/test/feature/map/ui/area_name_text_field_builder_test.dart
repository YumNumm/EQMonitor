import 'package:eqmonitor/feature/map/ui/area_name_text_field_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const builder = AreaNameTextFieldBuilder();

  test('英数字・記号を含む名前だけを区域コードで引き、それ以外はタイルの名前を使うこと', () {
    expect(
      builder.build(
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
      builder.build(
        codeProperty: 'regioncode',
        namesByCode: {'1310100': '千代田区'},
      ),
      ['get', 'name'],
    );
  });
}
