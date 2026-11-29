/// 全角・半角の変換拡張関数
extension StringExtension on String {
  /// 全角を半角に変換する
  String get toHalfWidth {
    final units = codeUnits;
    if (!units.any(_isFullWidth)) {
      return this;
    }
    return String.fromCharCodes([
      for (final unit in units)
        if (unit == 0x3000)
          0x0020
        else if (unit >= 0xFF01 && unit <= 0xFF5E)
          unit - 0xFEE0
        else
          unit,
    ]);
  }

  static bool _isFullWidth(int unit) =>
      unit == 0x3000 || (unit >= 0xFF01 && unit <= 0xFF5E);

  /// 半角を全角に変換する
  String get toFullWidth {
    return split('').map((char) {
      final charCode = char.codeUnitAt(0);
      if (charCode >= 0x0021 && charCode <= 0x007E) {
        return String.fromCharCode(charCode + 0xFEE0);
      } else if (charCode == 0x0020) {
        return String.fromCharCode(0x3000);
      } else {
        return char;
      }
    }).join();
  }
}
