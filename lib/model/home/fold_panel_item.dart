import 'package:coconut_wallet/screens/home/avg_price_pnl_screen.dart' show PnlPanelChart;
import 'package:coconut_wallet/services/chart/kline.dart';

enum FoldPanelKind { btc, pnl }

/// 폴드 펼침 패널에 세로로 쌓이는 차트 한 칸. 저장할 때는 [id] 문자열(`btc:4h`, `pnl:rate`)로 쓴다.
class FoldPanelItem {
  static const maxItems = 3;
  static const emptyMarker = 'none';

  final FoldPanelKind kind;
  final ChartInterval? interval;
  final PnlPanelChart? pnl;

  const FoldPanelItem.btc(ChartInterval this.interval) : kind = FoldPanelKind.btc, pnl = null;
  const FoldPanelItem.pnl(PnlPanelChart this.pnl) : kind = FoldPanelKind.pnl, interval = null;

  String get id => kind == FoldPanelKind.btc ? 'btc:${interval!.code}' : 'pnl:${pnl!.name}';

  static FoldPanelItem? parse(String id) {
    final parts = id.split(':');
    if (parts.length != 2) return null;
    if (parts[0] == 'btc') {
      final interval = ChartInterval.fromCode(parts[1]);
      return interval == null ? null : FoldPanelItem.btc(interval);
    }
    if (parts[0] == 'pnl') {
      for (final chart in PnlPanelChart.values) {
        if (chart.name == parts[1]) return FoldPanelItem.pnl(chart);
      }
    }
    return null;
  }

  /// 처음 상태: 4시간봉과 일봉 BTC 차트.
  static const defaults = [FoldPanelItem.btc(ChartInterval.h4), FoldPanelItem.btc(ChartInterval.d1)];

  /// 고를 수 있는 모든 차트.
  static List<FoldPanelItem> get allOptions => [
    for (final interval in ChartInterval.values) FoldPanelItem.btc(interval),
    for (final chart in PnlPanelChart.values) FoldPanelItem.pnl(chart),
  ];

  /// 저장된 문자열을 읽는다. 아무것도 저장된 적 없으면(빈 문자열) 기본값, `none`이면 일부러 비운 것이다.
  /// 알 수 없는 항목과 중복은 버리고 [maxItems]개까지만 쓴다.
  static List<FoldPanelItem> parseAll(String raw) {
    if (raw.isEmpty) return defaults;
    if (raw == emptyMarker) return const [];
    final result = <FoldPanelItem>[];
    for (final id in raw.split(',')) {
      final item = parse(id);
      if (item != null && !result.contains(item)) result.add(item);
    }
    return result.take(maxItems).toList();
  }

  static String encodeAll(List<FoldPanelItem> items) =>
      items.isEmpty ? emptyMarker : items.take(maxItems).map((item) => item.id).join(',');

  @override
  bool operator ==(Object other) => other is FoldPanelItem && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
