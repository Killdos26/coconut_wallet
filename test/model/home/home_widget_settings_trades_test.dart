import 'dart:convert';

import 'package:coconut_wallet/model/home/home_widget_settings.dart';
import 'package:coconut_wallet/services/chart/kline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('거래 내역은 설정에 저장했다가 그대로 읽는다', () {
    const settings = HomeWidgetSettings(
      avgPrice: 54773,
      trades: [
        TradeRecord(day: 20261203, isBuy: true, qty: 0.4995, amount: 25000, orderNo: '101', time: '2026-12-03 08:00:00'),
        TradeRecord(day: 20261206, isBuy: false, qty: 0.25, amount: 17500),
      ],
    );
    final json = jsonDecode(jsonEncode(settings.toConfiguration())) as Map<String, Object?>;
    final restored = HomeWidgetSettings.fromConfiguration(json);
    expect(restored.trades, settings.trades);
    expect(restored, settings);
  });

  test('평단이 없으면 거래 내역도 저장하지 않고, 잘못된 항목은 건너뛴다', () {
    expect(const HomeWidgetSettings(trades: [TradeRecord(day: 20261203, isBuy: true, qty: 1, amount: 1)]).toConfiguration(), isEmpty);
    final restored = HomeWidgetSettings.fromConfiguration({
      'avgPrice': 100,
      'trades': [
        [20261203, 1, 1.0, 100.0],
        [1, 2],
        'x',
      ],
    });
    expect(restored.trades!.length, 1);
  });

  test('차트 시간봉과 지표를 저장했다가 읽는다', () {
    const settings = HomeWidgetSettings(
      chartInterval: ChartInterval.h1,
      chartIndicators: [ChartIndicator.ma, ChartIndicator.bollinger],
    );
    final json = jsonDecode(jsonEncode(settings.toConfiguration())) as Map<String, Object?>;
    final restored = HomeWidgetSettings.fromConfiguration(json);
    expect(restored, settings);
    expect(restored.interval, ChartInterval.h1);
    // 저장값이 없으면 4시간봉, 지표 없음
    final empty = HomeWidgetSettings.fromConfiguration(const {});
    expect(empty.interval, ChartInterval.h4);
    expect(empty.chartIndicators, isNull);
    // 모르는 코드는 건너뛴다
    final odd = HomeWidgetSettings.fromConfiguration({'chartInterval': 'zz', 'chartIndicators': ['ma', 'foo']});
    expect(odd.interval, ChartInterval.h4);
    expect(odd.chartIndicators, [ChartIndicator.ma]);
  });
}
