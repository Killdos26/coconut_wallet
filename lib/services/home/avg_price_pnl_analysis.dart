import 'package:coconut_wallet/model/home/home_widget_settings.dart' show TradeRecord;

/// 거래 한 건과 그 시점의 평단. 거래 내역 목록에 쓴다.
class TradeRow {
  final DateTime day;
  final bool isBuy;
  final double qty;

  /// 체결 단가 = 금액 / 수량
  final double price;

  /// 이 거래 직후의 평단. 보유 수량이 0이면 null.
  final double? avgAfter;

  const TradeRow({
    required this.day,
    required this.isBuy,
    required this.qty,
    required this.price,
    required this.avgAfter,
  });
}

/// 평단 손익 상세 화면용 계산. 화면과 무관한 순수 계산이라 따로 둔다.
///
/// 거래 내역([trades])이 있으면 수량·원금·평단을 거래로 날짜마다 다시 계산한다(이동평균 원가).
/// 없으면 날짜별 지갑 잔액에 평단 하나를 고정해서 쓴다.
/// 가격은 일별 종가이고 마지막 값은 현재가다.
class AvgPricePnlAnalysis {
  final List<DateTime> days;

  /// 그날 끝의 보유 수량(BTC)
  final List<double> holdings;

  /// 자산 가치 = 보유 BTC × 그날 가격
  final List<double> netWorth;

  /// 투입 원금 = 보유 BTC의 매수 원가(그날의 평단 × 수량)
  final List<double> costBasis;

  /// 그날의 평단. 보유 수량이 없던 날은 직전 값을 이어 쓴다.
  final List<double> avgSeries;

  /// 그날의 BTC 가격
  final List<double> priceSeries;

  /// 누적 평가손익 = 자산 가치 - 투입 원금
  final List<double> profit;

  /// 평단 대비 수익률 = 그날 가격 / 그날 평단 - 1
  final List<double> pnlRate;

  /// 기간 시작 대비 BTC 가격 변동률
  final List<double> btcRate;

  /// 일별 손익 = 전날 보유 수량 × (그날 가격 - 전날 가격). 매수·입금으로 늘고 준 수량의 효과는 넣지 않는다.
  final List<double> daily;

  /// 기간 안에서 매수가 있었던 날의 인덱스
  final List<int> buyIndexes;

  /// 거래 내역으로 계산했는지
  final bool fromTrades;

  /// 매도로 확정된 손익(전체 기간 누적). 거래 내역이 없으면 0.
  final double realizedPnl;

  final int buyCount;
  final int sellCount;

  /// 최신 거래가 앞. 거래 내역이 없으면 비어 있다.
  final List<TradeRow> tradeRows;

  final double totalValue;
  final double todayPnl;

  /// 어제 종가 대비 현재 가격 변동률
  final double todayRate;
  final double cumulativePnl;
  final double cumulativeRate;

  const AvgPricePnlAnalysis({
    required this.days,
    required this.holdings,
    required this.netWorth,
    required this.costBasis,
    required this.avgSeries,
    required this.priceSeries,
    required this.profit,
    required this.pnlRate,
    required this.btcRate,
    required this.daily,
    required this.buyIndexes,
    required this.fromTrades,
    required this.realizedPnl,
    required this.buyCount,
    required this.sellCount,
    required this.tradeRows,
    required this.totalValue,
    required this.todayPnl,
    required this.todayRate,
    required this.cumulativePnl,
    required this.cumulativeRate,
  });

  double get currentAvg => avgSeries.last;
  double get currentHoldings => holdings.last;
  double get currentCost => costBasis.last;

  /// [balancesSats]와 [prices]는 오래된 날부터 오늘까지의 일별 값이다. 길이가 다르면 최근 쪽에 맞춘다.
  /// 두 날 미만이거나 평단·가격이 올바르지 않으면 null.
  /// [trades]가 있으면 [balancesSats]는 쓰지 않고(길이만 맞춘다) 거래로 수량과 원금을 계산한다.
  static AvgPricePnlAnalysis? compute({
    required List<int> balancesSats,
    required List<int> prices,
    required int avgPrice,
    required DateTime today,
    List<TradeRecord>? trades,
  }) {
    final n = balancesSats.length < prices.length ? balancesSats.length : prices.length;
    if (n < 2 || avgPrice <= 0) return null;
    final closes = [for (final price in prices.sublist(prices.length - n)) price.toDouble()];
    if (closes.any((price) => price <= 0)) return null;

    final base = DateTime(today.year, today.month, today.day);
    final days = [for (var i = 0; i < n; i++) DateTime(base.year, base.month, base.day - (n - 1 - i))];
    final useTrades = trades != null && trades.isNotEmpty;

    final holdings = <double>[];
    final costBasis = <double>[];
    final avgSeries = <double>[];
    final buyIndexes = <int>[];
    var realized = 0.0;
    var buyCount = 0;
    var sellCount = 0;
    final rows = <TradeRow>[];

    if (useTrades) {
      var qty = 0.0;
      var cost = 0.0;
      var lastAvg = avgPrice.toDouble();
      var next = 0;
      void apply(TradeRecord trade) {
        if (trade.isBuy) {
          buyCount++;
          qty += trade.qty;
          cost += trade.amount;
        } else {
          sellCount++;
          final average = qty > 0 ? cost / qty : 0.0;
          final sold = trade.qty > qty ? qty : trade.qty;
          realized += trade.amount - average * sold;
          cost -= average * sold;
          qty -= sold;
          if (qty <= 1e-12) {
            qty = 0;
            cost = 0;
          }
        }
        if (qty > 0) lastAvg = cost / qty;
        rows.add(
          TradeRow(
            day: TradeRecord.dateOf(trade.day),
            isBuy: trade.isBuy,
            qty: trade.qty,
            price: trade.qty > 0 ? trade.amount / trade.qty : 0,
            avgAfter: qty > 0 ? cost / qty : null,
          ),
        );
      }

      for (var i = 0; i < n; i++) {
        final dayKey = TradeRecord.dayKeyOf(days[i]);
        var boughtToday = false;
        while (next < trades.length && trades[next].day <= dayKey) {
          if (trades[next].isBuy && trades[next].day == dayKey) boughtToday = true;
          apply(trades[next]);
          next++;
        }
        if (boughtToday) buyIndexes.add(i);
        holdings.add(qty);
        costBasis.add(cost);
        avgSeries.add(lastAvg);
      }
      // 오늘 이후로 적힌 거래(시간대 차이 등)도 현재 상태에 넣는다.
      while (next < trades.length) {
        apply(trades[next]);
        next++;
      }
      if (n > 0) {
        holdings[n - 1] = qty;
        costBasis[n - 1] = cost;
        avgSeries[n - 1] = lastAvg;
      }
    } else {
      for (var i = 0; i < n; i++) {
        final btc = balancesSats[balancesSats.length - n + i] / 100000000;
        holdings.add(btc);
        costBasis.add(btc * avgPrice);
        avgSeries.add(avgPrice.toDouble());
      }
    }

    final netWorth = [for (var i = 0; i < n; i++) holdings[i] * closes[i]];
    final profit = [for (var i = 0; i < n; i++) netWorth[i] - costBasis[i]];
    final pnlRate = [for (var i = 0; i < n; i++) closes[i] / avgSeries[i] - 1];
    final btcRate = [for (final price in closes) price / closes.first - 1];
    final daily = [for (var i = 0; i < n; i++) i == 0 ? 0.0 : holdings[i - 1] * (closes[i] - closes[i - 1])];

    return AvgPricePnlAnalysis(
      days: days,
      holdings: holdings,
      netWorth: netWorth,
      costBasis: costBasis,
      avgSeries: avgSeries,
      priceSeries: closes,
      profit: profit,
      pnlRate: pnlRate,
      btcRate: btcRate,
      daily: daily,
      buyIndexes: buyIndexes,
      fromTrades: useTrades,
      realizedPnl: realized,
      buyCount: buyCount,
      sellCount: sellCount,
      tradeRows: rows.reversed.toList(),
      totalValue: netWorth.last,
      todayPnl: daily.last,
      todayRate: closes[n - 1] / closes[n - 2] - 1,
      cumulativePnl: profit.last,
      cumulativeRate: pnlRate.last,
    );
  }
}
