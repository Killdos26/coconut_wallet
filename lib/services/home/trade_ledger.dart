import 'package:coconut_wallet/model/home/home_widget_settings.dart' show TradeRecord;

/// 가져온 거래 합산 결과
class TradeSummary {
  /// 보유 수량(BTC)
  final double quantity;

  /// 보유 수량의 매수 원가
  final double costBasis;
  final int buyCount;
  final int sellCount;

  /// 첫 거래일과 마지막 거래일(yyyymmdd)
  final int firstDay;
  final int lastDay;

  const TradeSummary({
    required this.quantity,
    required this.costBasis,
    required this.buyCount,
    required this.sellCount,
    required this.firstDay,
    required this.lastDay,
  });

  double get avgPrice => quantity > 0 ? costBasis / quantity : 0;
}

/// 거래 내역 합치기와 합산. 화면과 무관한 순수 계산이다.
class TradeLedger {
  /// [existing]에 [incoming]을 합친다. 같은 거래(주문번호·시각·수량·금액이 같음)는 한 번만 넣고,
  /// 같은 키가 여러 번 있으면 더 많이 가진 쪽의 개수만큼 둔다. 결과는 시각순(같으면 들어온 순서)이다.
  ///
  /// 주문번호가 없는 거래가 어느 쪽에든 있으면 중복을 가릴 수 없어서 합치지 않고 [incoming]으로 바꾼다.
  static List<TradeRecord> merge(List<TradeRecord> existing, List<TradeRecord> incoming) {
    if (existing.isEmpty || existing.any((trade) => trade.orderNo.isEmpty) || incoming.any((trade) => trade.orderNo.isEmpty)) {
      return _sorted(incoming);
    }
    final existingCount = <String, int>{};
    for (final trade in existing) {
      existingCount.update(trade.key, (count) => count + 1, ifAbsent: () => 1);
    }
    final seen = <String, int>{};
    final merged = [...existing];
    for (final trade in incoming) {
      final count = seen.update(trade.key, (count) => count + 1, ifAbsent: () => 1);
      if (count > (existingCount[trade.key] ?? 0)) merged.add(trade);
    }
    return _sorted(merged);
  }

  /// 안정 정렬: 시각 문자열(yyyy-MM-dd HH:mm:ss)이 같거나 없으면 원래 순서를 지킨다.
  static List<TradeRecord> _sorted(List<TradeRecord> trades) {
    final indexed = [for (var i = 0; i < trades.length; i++) (i, trades[i])];
    indexed.sort((a, b) {
      final byDay = a.$2.day.compareTo(b.$2.day);
      if (byDay != 0) return byDay;
      final byTime = a.$2.time.compareTo(b.$2.time);
      return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
    });
    return [for (final entry in indexed) entry.$2];
  }

  /// 이동평균 원가로 합산한다. 거래가 없으면 null.
  static TradeSummary? summarize(List<TradeRecord> trades) {
    if (trades.isEmpty) return null;
    var quantity = 0.0;
    var cost = 0.0;
    var buys = 0;
    var sells = 0;
    for (final trade in trades) {
      if (trade.isBuy) {
        buys++;
        quantity += trade.qty;
        cost += trade.amount;
      } else {
        sells++;
        final sold = trade.qty > quantity ? quantity : trade.qty;
        if (quantity > 0) cost -= cost / quantity * sold;
        quantity -= sold;
        if (quantity <= 1e-12) {
          quantity = 0;
          cost = 0;
        }
      }
    }
    return TradeSummary(
      quantity: quantity,
      costBasis: cost,
      buyCount: buys,
      sellCount: sells,
      firstDay: trades.first.day,
      lastDay: trades.last.day,
    );
  }
}
