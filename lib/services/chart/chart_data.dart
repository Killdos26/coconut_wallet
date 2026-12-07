import 'package:coconut_wallet/services/chart/chart_indicators.dart';
import 'package:coconut_wallet/services/chart/kline.dart';

/// 화면에 그릴 캔들과 지표 선. 지표는 받은 전체 캔들로 계산한 뒤 화면 구간만 잘라 담는다.
/// 모든 선의 길이는 [visible]과 같고, 구름만 앞쪽 [futureSlots]봉이 더 붙는다.
class ChartData {
  static const emaPeriods = [20, 50, 200];
  static const cloudShift = 26;

  final List<Kline> visible;
  final List<List<double?>> emaLines;
  final List<double?> bbUpper;
  final List<double?> bbMid;
  final List<double?> bbLower;
  final List<double?> tenkan;
  final List<double?> kijun;
  final List<double?> cloudA;
  final List<double?> cloudB;

  /// 마지막 캔들 뒤로 구름이 이어지는 칸 수. 일목을 끄면 0.
  final int futureSlots;

  const ChartData({
    required this.visible,
    required this.emaLines,
    required this.bbUpper,
    required this.bbMid,
    required this.bbLower,
    required this.tenkan,
    required this.kijun,
    required this.cloudA,
    required this.cloudB,
    required this.futureSlots,
  });

  int get slots => visible.length + futureSlots;

  bool get hasEma => emaLines.isNotEmpty;
  bool get hasBollinger => bbUpper.isNotEmpty;
  bool get hasIchimoku => futureSlots > 0;

  /// [candles]는 오래된 것부터. 마지막 [count]개를 보여 준다.
  static ChartData build(List<Kline> candles, Set<ChartIndicator> indicators, {required int count}) {
    final n = candles.length;
    final start = n > count ? n - count : 0;
    List<double?> slice(List<double?> values) => values.sublist(start, n);

    final closes = [for (final candle in candles) candle.close];
    final emaLines = <List<double?>>[
      if (indicators.contains(ChartIndicator.ma))
        for (final period in emaPeriods) slice(ChartIndicators.ema(closes, period)),
    ];
    var upper = const <double?>[];
    var mid = const <double?>[];
    var lower = const <double?>[];
    if (indicators.contains(ChartIndicator.bollinger)) {
      final bands = ChartIndicators.bollinger(closes);
      upper = slice(bands.upper);
      mid = slice(bands.mid);
      lower = slice(bands.lower);
    }
    var tenkan = const <double?>[];
    var kijun = const <double?>[];
    var cloudA = const <double?>[];
    var cloudB = const <double?>[];
    var future = 0;
    if (indicators.contains(ChartIndicator.ichimoku)) {
      final ichimoku = ChartIndicators.ichimoku(candles, shift: cloudShift);
      tenkan = slice(ichimoku.tenkan);
      kijun = slice(ichimoku.kijun);
      // 구름은 캔들 수 + shift칸이라 화면 구간 시작부터 끝까지 그대로 자른다.
      cloudA = ichimoku.cloudA.sublist(start);
      cloudB = ichimoku.cloudB.sublist(start);
      future = cloudShift;
    }
    return ChartData(
      visible: candles.sublist(start),
      emaLines: emaLines,
      bbUpper: upper,
      bbMid: mid,
      bbLower: lower,
      tenkan: tenkan,
      kijun: kijun,
      cloudA: cloudA,
      cloudB: cloudB,
      futureSlots: future,
    );
  }
}
