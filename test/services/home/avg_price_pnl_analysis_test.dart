import 'package:coconut_wallet/model/home/home_widget_settings.dart';
import 'package:coconut_wallet/services/home/avg_price_pnl_analysis.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('자산 가치, 누적 손익, 수익률, 일별 손익을 계산한다', () {
    final result =
        AvgPricePnlAnalysis.compute(
          balancesSats: [100000000, 100000000, 200000000],
          prices: [50000, 60000, 55000],
          avgPrice: 50000,
          today: DateTime(2026, 12, 7, 15),
        )!;
    expect(result.days.first, DateTime(2026, 12, 5));
    expect(result.days.last, DateTime(2026, 12, 7));
    expect(result.netWorth, [50000, 60000, 110000]);
    expect(result.profit, [0, 10000, 10000]);
    expect(result.pnlRate[2], closeTo(0.1, 1e-12));
    expect(result.btcRate[2], closeTo(0.1, 1e-12));
    // 일별 손익은 전날 수량(1 BTC) 기준: 입금으로 늘어난 1 BTC는 넣지 않는다.
    expect(result.daily, [0, 10000, -5000]);
    expect(result.totalValue, 110000);
    expect(result.todayPnl, -5000);
    expect(result.todayRate, closeTo(-5000 / 60000, 1e-12));
    expect(result.cumulativePnl, 10000);
  });

  test('길이가 다르면 최근 쪽에 맞추고, 데이터가 부족하면 null', () {
    final result = AvgPricePnlAnalysis.compute(
      balancesSats: [1, 100000000, 100000000],
      prices: [60000, 50000],
      avgPrice: 40000,
      today: DateTime(2026, 12, 7),
    );
    expect(result!.netWorth, [60000, 50000]);
    expect(
      AvgPricePnlAnalysis.compute(balancesSats: [1], prices: [1], avgPrice: 1, today: DateTime(2026, 12, 7)),
      isNull,
    );
    expect(
      AvgPricePnlAnalysis.compute(balancesSats: [1, 1], prices: [1, 1], avgPrice: 0, today: DateTime(2026, 12, 7)),
      isNull,
    );
  });

  group('거래 내역 기준', () {
    // 12-05: 1 BTC를 50,000에 매수 / 12-07: 1 BTC를 60,000에 매수
    const trades = [
      TradeRecord(day: 20261205, isBuy: true, qty: 1, amount: 50000),
      TradeRecord(day: 20261207, isBuy: true, qty: 1, amount: 60000),
    ];

    test('날짜별 수량, 원금, 평단으로 손익을 계산한다', () {
      final result =
          AvgPricePnlAnalysis.compute(
            balancesSats: [0, 0, 0],
            prices: [50000, 60000, 55000],
            avgPrice: 55000,
            today: DateTime(2026, 12, 7, 15),
            trades: trades,
          )!;
      expect(result.fromTrades, isTrue);
      expect(result.holdings, [1, 1, 2]);
      expect(result.costBasis, [50000, 50000, 110000]);
      expect(result.avgSeries, [50000, 50000, 55000]);
      expect(result.netWorth, [50000, 60000, 110000]);
      expect(result.profit, [0, 10000, 0]);
      expect(result.pnlRate[1], closeTo(0.2, 1e-12));
      expect(result.pnlRate[2], closeTo(0, 1e-12));
      expect(result.buyIndexes, [0, 2]);
      expect(result.daily, [0, 10000, -5000]);
      expect(result.buyCount, 2);
      expect(result.tradeRows.first.day, DateTime(2026, 12, 7));
      expect(result.tradeRows.first.avgAfter, closeTo(55000, 1e-9));
      expect(result.cumulativePnl, 0);
    });

    test('기간 시작 전의 거래도 시작 상태에 반영하고, 매도는 실현손익으로 센다', () {
      final result =
          AvgPricePnlAnalysis.compute(
            balancesSats: [0, 0],
            prices: [60000, 70000],
            avgPrice: 1,
            today: DateTime(2026, 12, 7),
            trades: const [
              TradeRecord(day: 20261101, isBuy: true, qty: 1, amount: 50000),
              TradeRecord(day: 20261207, isBuy: false, qty: 0.5, amount: 35000),
            ],
          )!;
      expect(result.holdings, [1, 0.5]);
      expect(result.costBasis, [50000, 25000]);
      expect(result.avgSeries, [50000, 50000]);
      expect(result.realizedPnl, closeTo(10000, 1e-9));
      expect(result.sellCount, 1);
      expect(result.buyIndexes, isEmpty);
    });
  });
}
