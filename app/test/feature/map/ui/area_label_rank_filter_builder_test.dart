import 'package:eqmonitor/feature/map/ui/area_label_rank_filter_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const builder = AreaLabelRankFilterBuilder();

  test('ズームごとに出す rank の上限を最上位の step で切り替えること', () {
    expect(
      builder.build(
        maxRank: 30,
        steps: const [(zoom: 6, maxRank: 80), (zoom: 7, maxRank: 140)],
      ),
      [
        'step',
        ['zoom'],
        [
          '<=',
          ['get', 'rank'],
          30,
        ],
        6.0,
        [
          '<=',
          ['get', 'rank'],
          80,
        ],
        7.0,
        [
          '<=',
          ['get', 'rank'],
          140,
        ],
      ],
    );
  });

  test('切り替えが無ければ上限の比較だけにすること', () {
    expect(builder.build(maxRank: 10, steps: const []), [
      '<=',
      ['get', 'rank'],
      10,
    ]);
  });
}
