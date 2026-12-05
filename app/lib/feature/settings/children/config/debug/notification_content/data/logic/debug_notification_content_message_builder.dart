import 'package:eqmonitor/core/model/intensity/jma_intensity.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_depth.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_magnitude.dart';
import 'package:eqmonitor/feature/eew/data/model/eew_telegram_item.dart';
import 'package:eqmonitor/feature/settings/children/config/debug/notification_content/data/model/debug_notification_content_message.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'debug_notification_content_message_builder.g.dart';

@Riverpod(keepAlive: true)
DebugNotificationContentMessageBuilder debugNotificationContentMessageBuilder(
  Ref ref,
) => const DebugNotificationContentMessageBuilder();

// バックエンドの packages/notification-message（日本語）と同じ文面を組み立てる。
class const DebugNotificationContentMessageBuilder() {
  static const _maxPrefectures = 10;
  static const _jst = Duration(hours: 9);

  DebugNotificationContentMessage eew(EewTelegramItem eew) {
    if (eew.isCanceled) {
      return (title: '緊急地震速報の取り消し', body: '先ほどの緊急地震速報を取り消します');
    }
    final headline = eew.headline ?? '';
    final title = (eew.isWarning ?? false)
        ? '🚨緊急地震速報(警報) $headline'.trimRight()
        : '⚠️緊急地震速報(予報)';
    final isLevel = eew.isLevelMethod;
    final hypocenter = eew.hypocenter;
    final lines = <String>[
      if (eew.forecastIntensity?.maxIntensity case final intensity?)
        '予想最大震度 ${_intensity(intensity)}',
      if (headline.isNotEmpty)
        headline
      else if (hypocenter == null)
        '地震が発生しました'
      else if (isLevel)
        '${hypocenter.name}で強い揺れを検知'
      else if (eew.isPlum)
        '${hypocenter.name}で地震検知'
      else
        '${hypocenter.name}で地震発生',
      [
        if (eew.isLastInfo) '最終',
        '第${eew.serialNo}報',
        if (eew.isPlum) '(PLUM法)' else if (!isLevel) _eewSource(eew),
      ].join(' '),
      if (eew.originTime case final originTime?)
        '${_time(originTime)}発生'
      else if (eew.arrivalTime case final arrivalTime?)
        '${_time(arrivalTime)}検知',
    ];
    return (title: _halfWidth(title), body: _halfWidth(lines.join('\n')));
  }

  DebugNotificationContentMessage earthquake(Earthquake earthquake) {
    final maxIntensity = earthquake.intensity?.maxIntensity;
    final title = maxIntensity == null
        ? '地震情報'
        : '地震情報 最大震度 ${_intensity(maxIntensity)}';
    final hypocenter = earthquake.hypocenter;
    final time = earthquake.originTime ?? earthquake.arrivalTime;
    final name = hypocenter?.name;
    final lines = <String>[
      if (hypocenter != null && name != null && time != null)
        '${_dayTime(time)}、$nameで地震がありました '
            '(${_magnitude(hypocenter.magnitude)} 深さ${_depth(hypocenter.depth)})',
      if (maxIntensity == null)
        '震度1以上を観測した地域はありません'
      else
        ..._prefectureLines(earthquake),
    ];
    return (title: _halfWidth(title), body: _halfWidth(lines.join('\n')));
  }

  String _eewSource(EewTelegramItem eew) {
    final magnitude = switch (eew.hypocenter?.magnitude) {
      final value? => 'M${value.toStringAsFixed(1)}',
      null => 'M不明',
    };
    final depth = switch (eew.hypocenter?.depth) {
      null => '不明',
      0 => 'ごく浅い',
      >= 700 => '700km以上',
      final value => '${value}km',
    };
    final source = '$magnitude 深さ$depth';
    return eew.isOnePointDetection ? '($source IPF1点低精度の震源要素)' : source;
  }

  List<String> _prefectureLines(Earthquake earthquake) {
    final byIntensity = <JmaIntensity, List<String>>{};
    final seen = <String>{};
    final tree = earthquake.intensity?.intensityTree ?? const {};
    for (final nodes in tree.values) {
      for (final node in nodes) {
        final intensity = node.prefecture.maxIntensity;
        final name = node.prefecture.prefecture.name.ja;
        if (intensity == null || !seen.add(name)) {
          continue;
        }
        byIntensity.putIfAbsent(intensity, () => []).add(name);
      }
    }
    final entries = byIntensity.entries.toList()
      ..sort((a, b) => b.key.orderIndex.compareTo(a.key.orderIndex));
    final lines = <String>[];
    var count = 0;
    for (final MapEntry(key: intensity, value: names) in entries) {
      final remaining = _maxPrefectures - count;
      if (remaining <= 0) {
        break;
      }
      final isTruncated = names.length > remaining;
      final shown = names.take(remaining);
      lines.add(
        '[震度 ${_intensity(intensity)}] ${shown.join(' ')}'
        '${isTruncated ? ' (他)' : ''}',
      );
      count += shown.length;
    }
    return lines;
  }

  String _intensity(JmaIntensity intensity) => switch (intensity) {
    .fiveUnknown => '5弱未満',
    .sixUnknown => '6弱未満',
    _ => intensity.label,
  };

  String _magnitude(EarthquakeMagnitude magnitude) => switch (magnitude) {
    EarthquakeMagnitudeValue(:final value) => 'M${value.toStringAsFixed(1)}',
    EarthquakeMagnitudeOverM8() => 'M8を超える巨大地震',
    EarthquakeMagnitudeUnknown() => 'M不明',
  };

  String _depth(EarthquakeDepth depth) => switch (depth) {
    EarthquakeDepthShallow() => 'ごく浅い',
    EarthquakeDepthValue(:final value) => '${value}km',
    EarthquakeDepthOver700km() => '700km以上',
    EarthquakeDepthUnknown() => '不明',
  };

  String _time(DateTime time) {
    final jst = time.toUtc().add(_jst);
    return '${_pad(jst.hour)}:${_pad(jst.minute)}:${_pad(jst.second)}';
  }

  String _dayTime(DateTime time) {
    final jst = time.toUtc().add(_jst);
    return '${jst.day}日${_pad(jst.hour)}時${_pad(jst.minute)}分頃';
  }

  String _halfWidth(String text) => String.fromCharCodes(
    text.runes.map(
      (rune) => switch (rune) {
        >= 0xFF01 && <= 0xFF5E => rune - 0xFEE0,
        _ => rune,
      },
    ),
  );

  String _pad(int value) => value.toString().padLeft(2, '0');
}
