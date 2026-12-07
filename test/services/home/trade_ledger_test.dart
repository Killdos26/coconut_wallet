import 'package:coconut_wallet/model/home/home_widget_settings.dart';
import 'package:coconut_wallet/services/home/trade_ledger.dart';
import 'package:flutter_test/flutter_test.dart';

TradeRecord _buy(String orderNo, String time, double qty, double amount) => TradeRecord(
  day: int.parse(time.substring(0, 10).replaceAll('-', '')),
  isBuy: true,
  qty: qty,
  amount: amount,
  orderNo: orderNo,
  time: time,
);

void main() {
  final a = _buy('1', '2026-12-01 08:00:00', 1, 50000);
  final b = _buy('2', '2026-12-03 08:00:00', 1, 60000);
  final c = _buy('3', '2026-12-05 08:00:00', 0.5, 30000);

  test('같은 거래는 한 번만 넣고 시각순으로 정렬한다', () {
    final merged = TradeLedger.merge([a, b], [b, c]);
    expect(merged, [a, b, c]);
    // 전체를 다시 가져와도 그대로
    expect(TradeLedger.merge(merged, [a, b, c]), [a, b, c]);
  });

  test('나눠 받은 파일을 순서와 상관없이 합친다', () {
    final merged = TradeLedger.merge(TradeLedger.merge([c], [a]), [b]);
    expect(merged, [a, b, c]);
  });

  test('같은 키가 여러 번 있는 체결은 더 많이 가진 쪽의 개수만큼 둔다', () {
    final fill = _buy('9', '2026-12-06 08:00:00', 0.1, 6000);
    expect(TradeLedger.merge([fill, fill], [fill]).length, 2);
    expect(TradeLedger.merge([fill], [fill, fill]).length, 2);
  });

  test('주문번호가 없는 저장분이나 파일은 합치지 않고 바꾼다', () {
    const legacy = TradeRecord(day: 20261201, isBuy: true, qty: 1, amount: 1);
    expect(TradeLedger.merge([legacy], [b, c]), [b, c]);
    expect(TradeLedger.merge([a], [legacy]), [legacy]);
  });

  test('이동평균으로 합산한다', () {
    final sell = TradeRecord(day: 20261206, isBuy: false, qty: 1, amount: 70000, orderNo: '4', time: '2026-12-06 08:00:00');
    final summary = TradeLedger.summarize([a, b, sell])!;
    expect(summary.buyCount, 2);
    expect(summary.sellCount, 1);
    expect(summary.quantity, closeTo(1, 1e-12));
    expect(summary.avgPrice, closeTo(55000, 1e-9));
    expect(summary.firstDay, 20261201);
    expect(summary.lastDay, 20261206);
    expect(TradeLedger.summarize(const []), isNull);
  });
}
