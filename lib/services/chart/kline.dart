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

  /// 웹소켓 kline 메시지(`{"e":"kline","k":{...}}`)의 캔들. 형식이 다르면 null.
  static Kline? fromStream(Object? message) {
    if (message is! Map) return null;
    final k = message['k'];
    if (k is! Map) return null;
    return fromBinance([k['t'], k['o'], k['h'], k['l'], k['c'], k['v']]);
  }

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

/// 웹소켓 24시간 티커 메시지(`{"e":"24hrTicker","P":"-1.23"}`)의 24시간 변동률(%). 형식이 다르면 null.
double? change24hFromStream(Object? message) {
  if (message is! Map || message['e'] != '24hrTicker') return null;
  return double.tryParse('${message['P']}');
}

/// 실시간으로 들어온 캔들 [live]를 [candles]에 합친다. 진행 중인 캔들이면 마지막 것을 바꾸고,
/// 새 캔들이면 뒤에 붙이고, 이미 지난 캔들이면 무시한다. 원본은 바꾸지 않는다.
List<Kline> mergeLiveKline(List<Kline> candles, Kline live) {
  if (candles.isEmpty) return [live];
  final last = candles.last;
  if (live.time == last.time) return [...candles.sublist(0, candles.length - 1), live];
  if (live.time > last.time) return [...candles, live];
  return candles;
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
