import 'package:coconut_wallet/model/home/fold_panel_item.dart';
import 'package:coconut_wallet/screens/home/avg_price_pnl_screen.dart' show PnlPanelChart;
import 'package:coconut_wallet/services/chart/kline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('저장 문자열과 항목이 서로 변환된다', () {
    const items = [FoldPanelItem.btc(ChartInterval.h1), FoldPanelItem.pnl(PnlPanelChart.rate)];
    final raw = FoldPanelItem.encodeAll(items);
    expect(raw, 'btc:1h,pnl:rate');
    expect(FoldPanelItem.parseAll(raw), items);
  });

  test('비어 있으면 기본값, none이면 일부러 비운 것', () {
    expect(FoldPanelItem.parseAll(''), FoldPanelItem.defaults);
    expect(FoldPanelItem.parseAll('none'), isEmpty);
    expect(FoldPanelItem.encodeAll(const []), 'none');
  });

  test('알 수 없는 항목과 중복을 버리고 3개까지만 쓴다', () {
    final parsed = FoldPanelItem.parseAll('btc:4h,xxx,btc:4h,pnl:daily,btc:1d,btc:1w');
    expect(parsed.map((e) => e.id), ['btc:4h', 'pnl:daily', 'btc:1d']);
  });

  test('모든 선택지가 id로 다시 읽힌다', () {
    for (final option in FoldPanelItem.allOptions) {
      expect(FoldPanelItem.parse(option.id), option);
    }
  });
}
