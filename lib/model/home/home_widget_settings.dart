import 'package:coconut_wallet/enums/fiat_enums.dart';
import 'package:coconut_wallet/model/home/home_item.dart';
import 'package:coconut_wallet/services/chart/kline.dart' show ChartIndicator, ChartInterval;
import 'package:collection/collection.dart';

enum HomeWidgetPeriod {
  week(7),
  month(30),
  threeMonths(90),
  year(365),

  /// 첫 거래부터 지금까지
  /// 일수는 지갑마다 달라서 쓰는 곳에서 정한다. 호들 인사이트에서만 쓴다.
  all(0);

  final int days;

  const HomeWidgetPeriod(this.days);

  /// 위젯 설정에서 고를 수 있는 기간
  static const widgetPeriods = [week, month, threeMonths, year];
}

/// 통화 설정 방삭
/// [single]은 하나만, [multiple]은 [HomeWidgetSettingsSpec.maxCurrencies]개까지 고른다.
enum HomeWidgetCurrencyMode { none, single, multiple }

/// 가져온 거래 한 건(BTC 현물). 하루 안의 순서는 목록 순서가 곧 체결 순서다.
/// 매수: [qty]는 수수료를 뺀 받은 수량, [amount]는 낸 금액(견적 자산 수수료 포함).
/// 매도: [qty]는 판 수량(BTC 수수료 포함), [amount]는 받은 금액.
class TradeRecord {
  /// yyyymmdd
  final int day;
  final bool isBuy;
  final double qty;
  final double amount;

  /// 거래소 주문번호와 체결 시각 문자열. 같은 거래를 다시 가져왔을 때 중복을 가리는 데 쓴다. 없으면 빈 문자열.
  final String orderNo;
  final String time;

  const TradeRecord({
    required this.day,
    required this.isBuy,
    required this.qty,
    required this.amount,
    this.orderNo = '',
    this.time = '',
  });

  /// 같은 거래인지 가리는 키. 같은 주문이 나눠 체결된 건 시각이나 수량이 달라 서로 다른 키가 된다.
  String get key => '$orderNo|$time|${isBuy ? 'B' : 'S'}|$qty|$amount';

  static int dayKeyOf(DateTime date) => date.year * 10000 + date.month * 100 + date.day;

  static DateTime dateOf(int day) => DateTime(day ~/ 10000, (day ~/ 100) % 100, day % 100);

  @override
  bool operator ==(Object other) =>
      other is TradeRecord &&
      other.day == day &&
      other.isBuy == isBuy &&
      other.qty == qty &&
      other.amount == amount &&
      other.orderNo == orderNo &&
      other.time == time;

  @override
  int get hashCode => Object.hash(day, isBuy, qty, amount, orderNo, time);
}

/// 위젯 정의가 지원하는 설정 항목
class HomeWidgetSettingsSpec {
  final bool wallets;
  final HomeWidgetCurrencyMode currencies;
  final int maxCurrencies;
  final bool period;

  /// 고를 수 있는 기간
  /// 법정화폐 추이처럼 과거 시세가 짧은 위젯은 일부만 연다.
  final List<HomeWidgetPeriod> periods;
  final bool fakeBalance;

  /// 지갑별 목표 수량 입력
  /// 값은 위젯이 아니라 지갑에 저장한다.
  final bool goals;

  /// 매수 평단가 입력(선택한 통화 기준 정수)
  /// 값은 위젯 설정([HomeWidgetSettings.avgPrice])에 저장한다.
  final bool avgPrice;

  /// 차트 시간봉과 겹쳐 볼 지표 선택
  final bool chart;

  /// 통화를 하나만 고르는 위젯의 기본 통화. null이면 앱 기본 통화.
  final FiatCode? defaultFiat;

  /// 고를 수 있는 위젯 크기
  /// 고른 크기는 [HomeItem.span]에 저장한다.
  final List<HomeSpan> sizes;

  const HomeWidgetSettingsSpec({
    this.wallets = false,
    this.currencies = HomeWidgetCurrencyMode.none,
    this.maxCurrencies = 1,
    this.period = false,
    this.periods = HomeWidgetPeriod.widgetPeriods,
    this.fakeBalance = false,
    this.goals = false,
    this.avgPrice = false,
    this.chart = false,
    this.defaultFiat,
    this.sizes = const [],
  });

  bool get isEmpty =>
      !wallets && currencies == HomeWidgetCurrencyMode.none && !period && !fakeBalance && !goals && !avgPrice && !chart && sizes.isEmpty;
}

/// 홈에 놓인 위젯 하나의 설정값
/// [HomeItem.configuration]에 저장한다. 값이 없으면 기본값(전체 지갑, 앱 기본 통화, 1주)을 쓴다.
class HomeWidgetSettings {
  static const _walletIdsKey = 'walletIds';
  static const _fiatsKey = 'fiats';
  static const _periodKey = 'period';
  static const _avgPriceKey = 'avgPrice';
  static const _tradesKey = 'trades';
  static const _chartIntervalKey = 'chartInterval';
  static const _chartIndicatorsKey = 'chartIndicators';

  /// null이면 전체 지갑
  final List<int>? walletIds;
  final List<FiatCode>? fiats;
  final HomeWidgetPeriod? period;

  /// 매수 평단가. [fiats]의 첫 통화 기준이고 null이면 아직 입력하지 않은 것.
  final int? avgPrice;

  /// 가져온 거래 내역(오래된 것부터). 있으면 수량·원금·평단을 거래로 계산하고, 없으면 [avgPrice]로 고정한다.
  final List<TradeRecord>? trades;

  /// 차트 시간봉. null이면 [ChartInterval.defaultInterval].
  final ChartInterval? chartInterval;

  /// 차트에 겹쳐 그릴 지표. null이나 빈 목록이면 지표 없음.
  final List<ChartIndicator>? chartIndicators;

  /// 고른 위젯 크기
  /// 설정값이 아니라 [HomeItem.span]으로 저장하므로 [toConfiguration]에는 넣지 않는다.
  final HomeSpan? span;

  const HomeWidgetSettings({this.walletIds, this.fiats, this.period, this.avgPrice, this.trades, this.chartInterval, this.chartIndicators, this.span});

  factory HomeWidgetSettings.fromConfiguration(Map<String, Object?> configuration) {
    final walletIds = configuration[_walletIdsKey];
    final fiats = configuration[_fiatsKey];
    final period = configuration[_periodKey];
    final avgPrice = configuration[_avgPriceKey];
    final trades = configuration[_tradesKey];
    final parsedFiats =
        fiats is List
            ? fiats.map((code) => FiatCode.values.firstWhereOrNull((fiat) => fiat.code == code)).nonNulls.toList()
            : null;
    return HomeWidgetSettings(
      walletIds: walletIds is List ? walletIds.whereType<int>().toList() : null,
      fiats: parsedFiats == null || parsedFiats.isEmpty ? null : parsedFiats,
      period: HomeWidgetPeriod.values.firstWhereOrNull((value) => value.name == period),
      avgPrice: avgPrice is int && avgPrice > 0 ? avgPrice : null,
      trades: _parseTrades(trades),
      chartInterval: ChartInterval.fromCode(configuration[_chartIntervalKey]),
      chartIndicators:
          configuration[_chartIndicatorsKey] is List
              ? [for (final code in configuration[_chartIndicatorsKey] as List) ChartIndicator.fromCode(code)].nonNulls.toList()
              : null,
    );
  }

  static List<TradeRecord>? _parseTrades(Object? value) {
    if (value is! List) return null;
    final trades = <TradeRecord>[];
    for (final entry in value) {
      if (entry is! List || (entry.length != 4 && entry.length != 6)) continue;
      final day = entry[0];
      final side = entry[1];
      final qty = entry[2];
      final amount = entry[3];
      final orderNo = entry.length == 6 && entry[4] is String ? entry[4] as String : '';
      final time = entry.length == 6 && entry[5] is String ? entry[5] as String : '';
      if (day is int && side is int && qty is num && amount is num && qty > 0 && amount >= 0) {
        trades.add(
          TradeRecord(
            day: day,
            isBuy: side == 1,
            qty: qty.toDouble(),
            amount: amount.toDouble(),
            orderNo: orderNo,
            time: time,
          ),
        );
      }
    }
    return trades.isEmpty ? null : trades;
  }

  Map<String, Object?> toConfiguration() => {
    if (walletIds != null) _walletIdsKey: walletIds,
    if (fiats != null) _fiatsKey: [for (final fiat in fiats!) fiat.code],
    if (period != null) _periodKey: period!.name,
    if (avgPrice != null) _avgPriceKey: avgPrice,
    if (avgPrice != null && trades != null)
      _tradesKey: [
        for (final trade in trades!) [trade.day, trade.isBuy ? 1 : 0, trade.qty, trade.amount, trade.orderNo, trade.time],
      ],
    if (chartInterval != null) _chartIntervalKey: chartInterval!.code,
    if (chartIndicators != null) _chartIndicatorsKey: [for (final indicator in chartIndicators!) indicator.code],
  };

  ChartInterval get interval => chartInterval ?? ChartInterval.defaultInterval;

  int get days => (period ?? HomeWidgetPeriod.week).days;

  @override
  bool operator ==(Object other) =>
      other is HomeWidgetSettings &&
      const ListEquality<int>().equals(other.walletIds, walletIds) &&
      const ListEquality<FiatCode>().equals(other.fiats, fiats) &&
      other.period == period &&
      other.avgPrice == avgPrice &&
      const ListEquality<TradeRecord>().equals(other.trades, trades) &&
      other.chartInterval == chartInterval &&
      const ListEquality<ChartIndicator>().equals(other.chartIndicators, chartIndicators) &&
      other.span == span;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(walletIds ?? const []),
    Object.hashAll(fiats ?? const []),
    period,
    avgPrice,
    Object.hashAll(trades ?? const []),
    chartInterval,
    Object.hashAll(chartIndicators ?? const []),
    span,
  );
}
