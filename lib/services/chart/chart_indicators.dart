import 'dart:math' as math;

import 'package:coconut_wallet/services/chart/kline.dart';

/// 차트 지표 계산. HTML(BTC Wave)의 계산과 같은 기준이다.
/// 값이 아직 정해지지 않은 자리는 null이고, 결과 길이는 항상 캔들 수와 같다.
class ChartIndicators {
  /// 지수이동평균. 처음 [period]개의 단순평균을 시작값으로 쓴다.
  static List<double?> ema(List<double> values, int period) {
    final out = List<double?>.filled(values.length, null);
    if (values.length < period || period <= 0) return out;
    final k = 2 / (period + 1);
    var prev = 0.0;
    for (var i = 0; i < period; i++) {
      prev += values[i];
    }
    prev /= period;
    out[period - 1] = prev;
    for (var i = period; i < values.length; i++) {
      prev = values[i] * k + prev * (1 - k);
      out[i] = prev;
    }
    return out;
  }

  static List<double?> sma(List<double> values, int period) {
    final out = List<double?>.filled(values.length, null);
    var sum = 0.0;
    for (var i = 0; i < values.length; i++) {
      sum += values[i];
      if (i >= period) sum -= values[i - period];
      if (i >= period - 1) out[i] = sum / period;
    }
    return out;
  }

  /// 볼린저밴드(기본 20봉, 2표준편차). 표준편차는 모집단 기준이다.
  static ({List<double?> mid, List<double?> upper, List<double?> lower}) bollinger(
    List<double> closes, {
    int period = 20,
    double k = 2,
  }) {
    final mid = sma(closes, period);
    final upper = List<double?>.filled(closes.length, null);
    final lower = List<double?>.filled(closes.length, null);
    for (var i = period - 1; i < closes.length; i++) {
      final m = mid[i]!;
      var variance = 0.0;
      for (var j = i - period + 1; j <= i; j++) {
        variance += math.pow(closes[j] - m, 2);
      }
      final sd = math.sqrt(variance / period);
      upper[i] = m + k * sd;
      lower[i] = m - k * sd;
    }
    return (mid: mid, upper: upper, lower: lower);
  }

  /// 일목균형표(9/26/52). [cloudA], [cloudB]는 구름을 [shift]봉 앞에 그리므로 인덱스 i에 대응하는 구름 값이고,
  /// 길이는 캔들 수 + [shift]다. 즉 마지막 캔들 뒤 [shift]봉까지 구름이 이어진다.
  static ({List<double?> tenkan, List<double?> kijun, List<double?> cloudA, List<double?> cloudB}) ichimoku(
    List<Kline> candles, {
    int tenkanPeriod = 9,
    int kijunPeriod = 26,
    int spanBPeriod = 52,
    int shift = 26,
  }) {
    final n = candles.length;
    double highest(int i, int period) {
      var best = -double.infinity;
      for (var j = math.max(0, i - period + 1); j <= i; j++) {
        best = math.max(best, candles[j].high);
      }
      return best;
    }

    double lowest(int i, int period) {
      var best = double.infinity;
      for (var j = math.max(0, i - period + 1); j <= i; j++) {
        best = math.min(best, candles[j].low);
      }
      return best;
    }

    final tenkan = List<double?>.filled(n, null);
    final kijun = List<double?>.filled(n, null);
    final rawA = List<double?>.filled(n, null);
    final rawB = List<double?>.filled(n, null);
    for (var i = 0; i < n; i++) {
      if (i >= tenkanPeriod - 1) tenkan[i] = (highest(i, tenkanPeriod) + lowest(i, tenkanPeriod)) / 2;
      if (i >= kijunPeriod - 1) kijun[i] = (highest(i, kijunPeriod) + lowest(i, kijunPeriod)) / 2;
      if (tenkan[i] != null && kijun[i] != null) rawA[i] = (tenkan[i]! + kijun[i]!) / 2;
      if (i >= spanBPeriod - 1) rawB[i] = (highest(i, spanBPeriod) + lowest(i, spanBPeriod)) / 2;
    }
    final cloudA = List<double?>.generate(n + shift, (j) => j - shift >= 0 && j - shift < n ? rawA[j - shift] : null);
    final cloudB = List<double?>.generate(n + shift, (j) => j - shift >= 0 && j - shift < n ? rawB[j - shift] : null);
    return (tenkan: tenkan, kijun: kijun, cloudA: cloudA, cloudB: cloudB);
  }
}
