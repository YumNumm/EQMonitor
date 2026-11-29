class const AreaLabelRankFilterBuilder() {
  static const rankProperty = 'rank';

  // `zoom` は最上位の step の入力にしか使えない。
  List<Object> build({
    required int maxRank,
    required List<({double zoom, int maxRank})> steps,
  }) {
    List<Object> withinRank(int rank) => [
      '<=',
      ['get', rankProperty],
      rank,
    ];
    if (steps.isEmpty) {
      return withinRank(maxRank);
    }
    return [
      'step',
      ['zoom'],
      withinRank(maxRank),
      for (final step in steps) ...[step.zoom, withinRank(step.maxRank)],
    ];
  }
}
