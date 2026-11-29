import 'package:extensions/extensions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('toHalfWidth', () {
    test('全角の英数字・記号と全角スペースを半角にすること', () {
      expect('東京都２３区　（旧）＊ＡＢｃ！～'.toHalfWidth, '東京都23区 (旧)*ABc!~');
    });

    test('変換する文字が無ければ同じ文字列を返すこと', () {
      const name = '石川県能登地方、トウキョウ';
      expect(identical(name.toHalfWidth, name), isTrue);
    });
  });
}
