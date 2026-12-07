import 'package:coconut_wallet/services/chart/chart_data.dart';
import 'package:coconut_wallet/services/chart/chart_indicators.dart';
import 'package:coconut_wallet/services/chart/kline.dart';
import 'package:flutter_test/flutter_test.dart';

Kline _k(int i, double close, {double? high, double? low}) => Kline(
  time: i * 14400000,
  open: close,
  high: high ?? close + 1,
  low: low ?? close - 1,
  close: close,
  volume: 1,
);

void main() {
  test('단순 이동평균과 지수 이동평균', () {
    expect(ChartIndicators.sma([1, 2, 3, 4], 2), [null, 1.5, 2.5, 3.5]);
    final ema = ChartIndicators.ema([1, 2, 3, 4, 5], 3);
    expect(ema[0], isNull);
    expect(ema[1], isNull);
    expect(ema[2], closeTo(2, 1e-12)); // 처음 3개의 평균
    expect(ema[3], closeTo(3, 1e-12)); // 4*0.5 + 2*0.5
    expect(ema[4], closeTo(4, 1e-12));
    expect(ChartIndicators.ema([1, 2], 3), [null, null]);
  });

  test('볼린저밴드는 모집단 표준편차를 쓴다', () {
    final bands = ChartIndicators.bollinger([2, 4, 4, 4, 5, 5, 7, 9], period: 8, k: 2);
    // 평균 5, 모집단 표준편차 2
    expect(bands.mid.last, closeTo(5, 1e-12));
    expect(bands.upper.last, closeTo(9, 1e-12));
    expect(bands.lower.last, closeTo(1, 1e-12));
    expect(bands.upper.first, isNull);
  });

  test('일목균형표: 전환선·기준선·구름(26칸 앞)', () {
    // 종가가 1씩 오르는 60개 캔들, 고가 = 종가+1, 저가 = 종가-1
    final candles = [for (var i = 0; i < 60; i++) _k(i, 100.0 + i)];
    final ichimoku = ChartIndicators.ichimoku(candles);
    expect(ichimoku.tenkan[7], isNull);
    // i=8: 최근 9개 고가 최대 = 100+8+1, 저가 최소 = 100-1
    expect(ichimoku.tenkan[8], closeTo((109 + 99) / 2, 1e-12));
    expect(ichimoku.kijun[24], isNull);
    expect(ichimoku.kijun[25], closeTo((126 + 99) / 2, 1e-12));
    expect(ichimoku.cloudA.length, 60 + 26);
    expect(ichimoku.cloudB.length, 60 + 26);
    // 선행스팬 B는 52봉이 쌓인 i=51에서 처음 나오고 26칸 뒤(77)에 그려진다.
    expect(ichimoku.cloudB[76], isNull);
    expect(ichimoku.cloudB[77], closeTo((151 + 99) / 2, 1e-12));
    // 선행스팬 A는 i=25에서 처음 나오고 51에 그려진다.
    expect(ichimoku.cloudA[50], isNull);
    expect(ichimoku.cloudA[51], isNotNull);
  });

  test('ChartData: 화면 구간만 자르고 켠 지표만 담는다', () {
    final candles = [for (var i = 0; i < 300; i++) _k(i, 100.0 + i)];
    final plain = ChartData.build(candles, const {}, count: 60);
    expect(plain.visible.length, 60);
    expect(plain.visible.last.close, 399);
    expect(plain.emaLines, isEmpty);
    expect(plain.hasBollinger, isFalse);
    expect(plain.hasIchimoku, isFalse);
    expect(plain.slots, 60);

    final all = ChartData.build(candles, ChartIndicator.values.toSet(), count: 60);
    expect(all.emaLines.length, 3);
    expect(all.emaLines.every((line) => line.length == 60), isTrue);
    expect(all.emaLines.last.last, isNotNull); // 200봉 EMA도 300봉이면 값이 있다
    expect(all.bbUpper.length, 60);
    expect(all.tenkan.length, 60);
    expect(all.cloudA.length, 60 + 26);
    expect(all.slots, 60 + 26);

    // 캔들이 화면 수보다 적으면 있는 만큼만
    expect(ChartData.build(candles.sublist(0, 10), const {}, count: 60).visible.length, 10);
  });

  test('바이낸스 klines 한 줄을 읽는다', () {
    final k = Kline.fromBinance([1700000000000, '100.5', '110', '90', '105.25', '12.5', 1700000000999]);
    expect(k!.open, 100.5);
    expect(k.close, 105.25);
    expect(k.isUp, isTrue);
    expect(Kline.fromBinance([1, 'x']), isNull);
    expect(ChartInterval.fromCode('4h'), ChartInterval.h4);
    expect(ChartInterval.fromCode('zz'), isNull);
  });
}
