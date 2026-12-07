/// 캔들 한 개. [time]은 시작 시각(밀리초, UTC).
class Kline {
  final int time;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;

  const Kline({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
  });

  bool get isUp => close >= open;

  /// 바이낸스 klines 응답의 한 줄 [openTime, open, high, low, close, volume, ...]. 잘못된 줄이면 null.
  static Kline? fromBinance(Object? row) {
    if (row is! List || row.length < 6) return null;
    final time = row[0];
    final values = [for (var i = 1; i <= 5; i++) double.tryParse('${row[i]}')];
    if (time is! num || values.any((value) => value == null)) return null;
    return Kline(
      time: time.toInt(),
      open: values[0]!,
      high: values[1]!,
      low: values[2]!,
      close: values[3]!,
      volume: values[4]!,
    );
  }
}

/// 위젯에서 고를 수 있는 시간봉. [code]는 바이낸스 interval 값.
enum ChartInterval {
  m15('15m', Duration(minutes: 15)),
  h1('1h', Duration(hours: 1)),
  h4('4h', Duration(hours: 4)),
  d1('1d', Duration(days: 1)),
  w1('1w', Duration(days: 7));

  final String code;
  final Duration duration;

  const ChartInterval(this.code, this.duration);

  static const defaultInterval = ChartInterval.h4;

  static ChartInterval? fromCode(Object? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return null;
  }
}

/// 차트에 겹쳐 그리는 지표
enum ChartIndicator {
  ma('ma'),
  ichimoku('ichimoku'),
  bollinger('bollinger');

  final String code;

  const ChartIndicator(this.code);

  static ChartIndicator? fromCode(Object? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return null;
  }
}
