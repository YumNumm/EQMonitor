/// 起動フェーズごとの所要時間をマイクロ秒で記録する。
///
/// [clockMicros] を注入するとテストで決定的に検証できる。省略時は内部の
/// [Stopwatch] を時刻源に使う。
class StartupProfiler({int Function()? clockMicros}) {
  static int Function() _defaultClock() {
    final stopwatch = Stopwatch()..start();
    return () => stopwatch.elapsedMicroseconds;
  }

  final int Function() _clockMicros = clockMicros ?? _defaultClock();
  final Map<String, int> _timings = {};

  void mark(String phase) => _timings[phase] = _clockMicros();

  /// 地図の再生成などで繰り返し起きるフェーズは、最初の1回だけを記録する。
  void markOnce(String phase) =>
      _timings.putIfAbsent(phase, () => _clockMicros());

  void measure(String phase, int micros) => _timings[phase] = micros;

  Map<String, int> get timingsMicros => Map.unmodifiable(_timings);
}
