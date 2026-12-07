/// 평단 손익 상세 화면용 계산. 화면과 무관한 순수 계산이라 따로 둔다.
///
/// 보유 수량은 날짜별 지갑 잔액, 가격은 일별 종가(마지막은 현재가)를 쓴다.
/// 평단은 보유한 모든 BTC에 같다고 본다.
class AvgPricePnlAnalysis {
  final List<DateTime> days;

  /// 자산 가치 = 보유 BTC × 그날 가격
  final List<double> netWorth;

  /// 누적 평가손익 = 자산 가치 - 보유 BTC × 평단
  final List<double> profit;

  /// 평단 대비 수익률 = 그날 가격 / 평단 - 1
  final List<double> pnlRate;

  /// 기간 시작 대비 BTC 가격 변동률
  final List<double> btcRate;

  /// 일별 손익 = 전날 보유 수량 × (그날 가격 - 전날 가격). 입출금으로 늘고 준 수량의 효과는 넣지 않는다.
  final List<double> daily;

  final double totalValue;
  final double todayPnl;

  /// 어제 종가 대비 현재 가격 변동률
  final double todayRate;
  final double cumulativePnl;
  final double cumulativeRate;

  const AvgPricePnlAnalysis({
    required this.days,
    required this.netWorth,
    required this.profit,
    required this.pnlRate,
    required this.btcRate,
    required this.daily,
    required this.totalValue,
    required this.todayPnl,
    required this.todayRate,
    required this.cumulativePnl,
    required this.cumulativeRate,
  });

  /// [balancesSats]와 [prices]는 오래된 날부터 오늘까지의 일별 값이다. 길이가 다르면 최근 쪽에 맞춘다.
  /// 두 날 미만이거나 평단·가격이 올바르지 않으면 null.
  static AvgPricePnlAnalysis? compute({
    required List<int> balancesSats,
    required List<int> prices,
    required int avgPrice,
    required DateTime today,
  }) {
    final n = balancesSats.length < prices.length ? balancesSats.length : prices.length;
    if (n < 2 || avgPrice <= 0) return null;
    final balances = [for (final sats in balancesSats.sublist(balancesSats.length - n)) sats / 100000000];
    final closes = [for (final price in prices.sublist(prices.length - n)) price.toDouble()];
    if (closes.any((price) => price <= 0)) return null;

    final base = DateTime(today.year, today.month, today.day);
    final days = [for (var i = 0; i < n; i++) DateTime(base.year, base.month, base.day - (n - 1 - i))];
    final netWorth = [for (var i = 0; i < n; i++) balances[i] * closes[i]];
    final profit = [for (var i = 0; i < n; i++) balances[i] * (closes[i] - avgPrice)];
    final pnlRate = [for (final price in closes) price / avgPrice - 1];
    final btcRate = [for (final price in closes) price / closes.first - 1];
    final daily = [for (var i = 0; i < n; i++) i == 0 ? 0.0 : balances[i - 1] * (closes[i] - closes[i - 1])];

    return AvgPricePnlAnalysis(
      days: days,
      netWorth: netWorth,
      profit: profit,
      pnlRate: pnlRate,
      btcRate: btcRate,
      daily: daily,
      totalValue: netWorth.last,
      todayPnl: daily.last,
      todayRate: closes[n - 1] / closes[n - 2] - 1,
      cumulativePnl: profit.last,
      cumulativeRate: pnlRate.last,
    );
  }
}
