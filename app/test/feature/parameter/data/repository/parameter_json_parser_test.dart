import 'package:eqmonitor/feature/parameter/data/repository/parameter_json_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('文字列の全角英数字・記号と全角スペースを入れ子まで半角にそろえること', () {
    final json = const ParameterJsonParser().decodeObject(
      '{"name":"東京都２３区","items":[{"name":"新篠津村第４７線（旧）＊"}],'
      '"label":"釧路沖１００ｋｍＡ　北","count":3,"kana":"トウキョウトニジュウサンク"}',
    );

    expect(json, {
      'name': '東京都23区',
      'items': [
        {'name': '新篠津村第47線(旧)*'},
      ],
      'label': '釧路沖100kmA 北',
      'count': 3,
      'kana': 'トウキョウトニジュウサンク',
    });
  });
}
