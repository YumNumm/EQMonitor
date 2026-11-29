class const AreaNameTextFieldBuilder() {
  // タイルの地名は全角の英数字を含み、式では置き換えられないため、半角にそろえた名前を区域コードで引く。
  List<Object> forPolygons({
    required String codeProperty,
    required Map<String, String> namesByCode,
  }) {
    final names = <Object>[
      for (final MapEntry(:key, :value) in namesByCode.entries)
        if (value.codeUnits.any((unit) => unit >= 0x21 && unit <= 0x7E)) ...[
          key,
          value,
        ],
    ];
    if (names.isEmpty) {
      return const ['get', 'name'];
    }
    return [
      'match',
      ['get', codeProperty],
      ...names,
      ['get', 'name'],
    ];
  }

  // 点層は区域コードしか持たない。
  List<Object> forLabelPoints({
    required String codeProperty,
    required Map<String, String> namesByCode,
  }) {
    final names = <Object>[
      for (final MapEntry(:key, :value) in namesByCode.entries)
        if (value.isNotEmpty) ...[key, value],
    ];
    if (names.isEmpty) {
      return const ['literal', ''];
    }
    return [
      'match',
      ['get', codeProperty],
      ...names,
      '',
    ];
  }
}
