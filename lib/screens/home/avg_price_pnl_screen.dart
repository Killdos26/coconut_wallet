import 'package:coconut_design_system/coconut_design_system.dart';
import 'package:coconut_wallet/design_system/context/coconut_theme_context_extension.dart';
import 'package:coconut_wallet/enums/fiat_enums.dart';
import 'package:coconut_wallet/extensions/int_extensions.dart';
import 'package:coconut_wallet/localization/strings.g.dart';
import 'package:coconut_wallet/model/home/home_widget_settings.dart';
import 'package:coconut_wallet/providers/view_model/home/home_widgets_view_model.dart';
import 'package:coconut_wallet/services/home/avg_price_pnl_analysis.dart';
import 'package:coconut_wallet/widgets/features/home/widgets/home_widget_parts.dart';
import 'package:coconut_wallet/widgets/features/home/widgets/pnl_charts.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// 폴드 패널에 넣을 수 있는 평단 손익 차트 카드.
enum PnlPanelChart { netWorth, rate, daily, profits, avgTrend }

/// 평단 손익 위젯을 누르면 여는 상세 화면.
/// 평가금액, 누적 수익률, 일별 손익, 누적 평가손익 차트를 보여 주고, 차트를 터치하면 그날의 값을 툴팁으로 보여 준다.
class AvgPricePnlScreen extends StatefulWidget {
  static const routeName = '/avg-price-pnl';

  final List<int>? walletIds;
  final FiatCode fiat;
  final int avgPrice;

  /// 가져온 거래 내역. 있으면 수량·원금·평단을 거래로 계산한다.
  final List<TradeRecord>? trades;
  final HomeWidgetPeriod initialPeriod;

  /// 폴드 왼쪽 패널처럼 화면 없이 차트 카드 하나만 넣을 때 고른 차트. null이면 전체 상세 화면.
  final PnlPanelChart? embeddedChart;

  const AvgPricePnlScreen({
    super.key,
    required this.walletIds,
    required this.fiat,
    required this.avgPrice,
    required this.initialPeriod,
    this.trades,
    this.embeddedChart,
  });

  static Future<void> open(
    BuildContext context, {
    required HomeWidgetsViewModel data,
    required List<int>? walletIds,
    required FiatCode fiat,
    required int avgPrice,
    required HomeWidgetPeriod period,
    List<TradeRecord>? trades,
  }) {
    return Navigator.of(context).push(
      CupertinoPageRoute<void>(
        settings: const RouteSettings(name: routeName),
        builder:
            (_) => ChangeNotifierProvider<HomeWidgetsViewModel>.value(
              value: data,
              child: AvgPricePnlScreen(
                walletIds: walletIds,
                fiat: fiat,
                avgPrice: avgPrice,
                trades: trades,
                initialPeriod: period,
              ),
            ),
      ),
    );
  }

  @override
  State<AvgPricePnlScreen> createState() => _AvgPricePnlScreenState();
}

class _AvgPricePnlScreenState extends State<AvgPricePnlScreen> {
  static const periods = [HomeWidgetPeriod.week, HomeWidgetPeriod.month];

  late HomeWidgetPeriod _period =
      periods.contains(widget.initialPeriod) ? widget.initialPeriod : HomeWidgetPeriod.week;
  bool _showAllTrades = false;

  FiatCode get _fiat => widget.fiat;

  String _number(double value) => value.round().abs().toThousandsSeparatedString();

  String _signed(double value) {
    final rounded = value.round();
    final sign = rounded > 0 ? '+' : (rounded < 0 ? '-' : '');
    return '$sign${_fiat.symbol}${_number(value)}';
  }

  String _percent(double rate, {int digits = 2}) {
    final sign = rate > 0 ? '+' : (rate < 0 ? '-' : '');
    return '$sign${(rate.abs() * 100).toStringAsFixed(digits)}%';
  }

  String _axisAmount(double value) {
    final abs = value.abs();
    final text = abs >= 1000000 ? '${(abs / 1000000).toStringAsFixed(1)}M' : abs >= 10000 ? '${(abs / 1000).toStringAsFixed(0)}K' : abs.round().toThousandsSeparatedString();
    return '${value < 0 ? '-' : ''}$text';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.coconutColors;
    final data = context.watch<HomeWidgetsViewModel>();
    final days = _period.days;
    final closesLoading = data.isDailyClosesLoading(_fiat);
    final prices = data.dailyPrices(_fiat, days: days);
    final analysis =
        prices == null
            ? null
            : AvgPricePnlAnalysis.compute(
              balancesSats: data.dailyBalances(walletIds: widget.walletIds, days: days),
              prices: prices,
              avgPrice: widget.avgPrice,
              today: DateTime.now(),
              trades: widget.trades,
            );
    final embedded = widget.embeddedChart;
    if (embedded != null) {
      if (analysis == null) {
        return SizedBox(
          height: 120,
          child: Center(
            child:
                closesLoading || data.isPriceLoading(_fiat)
                    ? const CircularProgressIndicator()
                    : Text(
                      t.avg_pnl_detail.unavailable,
                      style: CoconutTypography.body3_12.copyWith(color: colors.tertiaryText),
                    ),
          ),
        );
      }
      return switch (embedded) {
        PnlPanelChart.netWorth => _netWorthCard(context, analysis),
        PnlPanelChart.rate => _rateCard(context, analysis),
        PnlPanelChart.daily => _dailyCard(context, analysis),
        PnlPanelChart.profits => _profitsCard(context, analysis),
        PnlPanelChart.avgTrend =>
          analysis.fromTrades ? _avgTrendCard(context, analysis) : _netWorthCard(context, analysis),
      };
    }
    return Scaffold(
      backgroundColor: colors.homeBackground,
      appBar: CoconutAppBar.build(
        context: context,
        backgroundColor: colors.homeBackground,
        title: t.avg_pnl_detail.title,
      ),
      body: SafeArea(
        child:
            analysis == null
                ? Center(
                  child:
                      closesLoading || data.isPriceLoading(_fiat)
                          ? const CircularProgressIndicator()
                          : Text(
                            t.avg_pnl_detail.unavailable,
                            style: CoconutTypography.body3_12.copyWith(color: colors.tertiaryText),
                          ),
                )
                : ListView(
                  key: const Key('avg-price-pnl-detail'),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    _buildSummary(context, data, analysis, prices!.last),
                    const SizedBox(height: 20),
                    _buildPeriodChips(context),
                    const SizedBox(height: 12),
                    _netWorthCard(context, analysis),
                    const SizedBox(height: 12),
                    _rateCard(context, analysis),
                    const SizedBox(height: 12),
                    _dailyCard(context, analysis),
                    const SizedBox(height: 12),
                    _profitsCard(context, analysis),
                    if (analysis.fromTrades) ...[
                      const SizedBox(height: 12),
                      _avgTrendCard(context, analysis),
                      const SizedBox(height: 12),
                      _buildTradeSummary(context, analysis),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      t.avg_pnl_detail.note,
                      style: CoconutTypography.caption_10.copyWith(color: colors.tertiaryText),
                    ),
                  ],
                ),
      ),
    );
  }

  Widget _netWorthCard(BuildContext context, AvgPricePnlAnalysis analysis) {
    final colors = context.coconutColors;
    return _buildCard(
                      context,
                      title: t.avg_pnl_detail.net_worth,
                      description: t.avg_pnl_detail.net_worth_desc,
                      headline: '${_fiat.symbol}${_number(analysis.totalValue)}',
                      legend: [
                        (t.avg_pnl_detail.line_value, colors.homeChartLine),
                        (t.avg_pnl_detail.line_cost, colors.secondaryText),
                      ],
                      chart: PnlLineChart(
                        key: const Key('avg-price-pnl-chart-net-worth'),
                        days: analysis.days,
                        series: [
                          PnlSeries(
                            name: t.avg_pnl_detail.line_value,
                            values: analysis.netWorth,
                            color: colors.homeChartLine,
                            fill: true,
                            markers: analysis.buyIndexes,
                          ),
                          PnlSeries(
                            name: t.avg_pnl_detail.line_cost,
                            values: analysis.costBasis,
                            color: colors.secondaryText,
                            step: true,
                            dashed: true,
                          ),
                        ],
                        axisLabel: _axisAmount,
                        tooltipValue: (value) => '${_fiat.symbol}${_number(value)}',
                      ),
                    );
  }

  Widget _rateCard(BuildContext context, AvgPricePnlAnalysis analysis) {
    final colors = context.coconutColors;
    return _buildCard(
                      context,
                      title: t.avg_pnl_detail.cumulative_rate,
                      description: t.avg_pnl_detail.cumulative_rate_desc,
                      headline: _percent(analysis.cumulativeRate),
                      headlineColor: homePriceColorOf(context, analysis.cumulativeRate, neutral: colors.primaryText),
                      legend: [
                        (t.avg_pnl_detail.line_vs_avg, colors.homeChartLine),
                        (t.avg_pnl_detail.line_btc, colors.secondaryText),
                      ],
                      chart: PnlLineChart(
                        key: const Key('avg-price-pnl-chart-rate'),
                        days: analysis.days,
                        includeZero: true,
                        series: [
                          PnlSeries(
                            name: t.avg_pnl_detail.line_vs_avg,
                            values: analysis.pnlRate,
                            color: colors.homeChartLine,
                          ),
                          PnlSeries(
                            name: t.avg_pnl_detail.line_btc,
                            values: analysis.btcRate,
                            color: colors.secondaryText,
                          ),
                        ],
                        axisLabel: (value) => _percent(value, digits: 1),
                        tooltipValue: _percent,
                      ),
                    );
  }

  Widget _dailyCard(BuildContext context, AvgPricePnlAnalysis analysis) {
    final colors = context.coconutColors;
    return _buildCard(
                      context,
                      title: t.avg_pnl_detail.daily_pnl,
                      description: t.avg_pnl_detail.daily_pnl_desc,
                      headline: _signed(analysis.todayPnl),
                      headlineColor: homePriceColorOf(context, analysis.todayPnl, neutral: colors.primaryText),
                      chart: PnlBarChart(
                        key: const Key('avg-price-pnl-chart-daily'),
                        days: analysis.days,
                        values: analysis.daily,
                        axisLabel: _axisAmount,
                        tooltipValue: _signed,
                      ),
                    );
  }

  Widget _profitsCard(BuildContext context, AvgPricePnlAnalysis analysis) {
    final colors = context.coconutColors;
    return _buildCard(
                      context,
                      title: t.avg_pnl_detail.profits,
                      description: t.avg_pnl_detail.profits_desc,
                      headline: _signed(analysis.cumulativePnl),
                      headlineColor: homePriceColorOf(context, analysis.cumulativePnl, neutral: colors.primaryText),
                      chart: PnlLineChart(
                        key: const Key('avg-price-pnl-chart-profits'),
                        days: analysis.days,
                        includeZero: true,
                        series: [
                          PnlSeries(
                            name: t.avg_pnl_detail.profits,
                            values: analysis.profit,
                            color: homePriceColorOf(context, analysis.cumulativePnl, neutral: colors.homeChartLine),
                            fill: true,
                          ),
                        ],
                        axisLabel: _axisAmount,
                        tooltipValue: _signed,
                      ),
                    );
  }

  Widget _avgTrendCard(BuildContext context, AvgPricePnlAnalysis analysis) {
    final colors = context.coconutColors;
    return _buildCard(
                        context,
                        title: t.avg_pnl_detail.avg_trend,
                        description: t.avg_pnl_detail.avg_trend_desc,
                        headline: '${_fiat.symbol}${_number(analysis.currentAvg)}',
                        legend: [
                          (t.avg_pnl_detail.line_avg, colors.homeChartLine),
                          (t.avg_pnl_detail.line_btc, colors.secondaryText),
                        ],
                        chart: PnlLineChart(
                          key: const Key('avg-price-pnl-chart-avg'),
                          days: analysis.days,
                          series: [
                            PnlSeries(
                              name: t.avg_pnl_detail.line_avg,
                              values: analysis.avgSeries,
                              color: colors.homeChartLine,
                              step: true,
                              markers: analysis.buyIndexes,
                            ),
                            PnlSeries(
                              name: t.avg_pnl_detail.line_btc,
                              values: analysis.priceSeries,
                              color: colors.secondaryText,
                            ),
                          ],
                          axisLabel: _axisAmount,
                          tooltipValue: (value) => '${_fiat.symbol}${_number(value)}',
                        ),
                      );
  }

  /// 앱 기본 통화(예: 원화)로 환산한 금액. 같은 통화이거나 시세가 없으면 null.
  String? _localText(HomeWidgetsViewModel data, double amount, {bool signed = false}) {
    final local = data.fiat;
    if (local == _fiat) return null;
    final value = data.convertFiat(amount, from: _fiat, to: local);
    if (value == null) return null;
    return '≈ ${signed ? formatSignedFiat(value, local) : '${local.symbol}${_number(value)}'}';
  }

  Widget _buildSummary(BuildContext context, HomeWidgetsViewModel data, AvgPricePnlAnalysis analysis, int currentPrice) {
    final colors = context.coconutColors;
    Color tone(double value) => homePriceColorOf(context, value, neutral: colors.primaryText);
    Widget? localLine(String? text, {Color? color}) =>
        text == null
            ? null
            : Text(text, style: CoconutTypography.caption_10_Number.copyWith(color: color ?? colors.tertiaryText));
    Widget pnlColumn(String title, double amount, double rate) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: CoconutTypography.caption_10.copyWith(color: colors.secondaryText)),
          const SizedBox(height: 4),
          Text(
            _percent(rate),
            style: CoconutTypography.body2_14_Bold.copyWith(color: tone(amount)),
          ),
          Text(
            _signed(amount),
            style: CoconutTypography.body3_12_Number.copyWith(color: tone(amount)),
          ),
          if (localLine(_localText(data, amount, signed: true), color: tone(amount)) case final line?) line,
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t.avg_pnl_detail.total_value(fiat: _fiat.code),
          style: CoconutTypography.body3_12.copyWith(color: colors.secondaryText),
        ),
        const SizedBox(height: 4),
        Text(
          '${_fiat.symbol}${_number(analysis.totalValue)}',
          key: const Key('avg-price-pnl-total-value'),
          style: CoconutTypography.heading4_18_NumberBold.copyWith(fontSize: 30, color: colors.primaryText),
        ),
        if (localLine(_localText(data, analysis.totalValue)) case final line?) line,
        const SizedBox(height: 4),
        Text(
          '${t.avg_pnl_detail.avg_price} ${_fiat.symbol}${analysis.currentAvg.round().toThousandsSeparatedString()}'
          '  ·  ${t.avg_pnl_detail.current_price} ${_fiat.symbol}${currentPrice.toThousandsSeparatedString()}',
          style: CoconutTypography.caption_10_Number.copyWith(color: colors.tertiaryText),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            pnlColumn(t.avg_pnl_detail.today_pnl, analysis.todayPnl, analysis.todayRate),
            pnlColumn(t.avg_pnl_detail.cumulative_pnl, analysis.cumulativePnl, analysis.cumulativeRate),
          ],
        ),
      ],
    );
  }

  Widget _buildPeriodChips(BuildContext context) {
    final colors = context.coconutColors;
    return Row(
      children: [
        for (final period in periods)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              key: ValueKey('avg-price-pnl-period-${period.name}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _period = period),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: period == _period ? colors.homeSurface : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  homePeriodLabel(period),
                  style: CoconutTypography.body3_12_Bold.copyWith(
                    color: period == _period ? colors.primaryText : colors.tertiaryText,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  String _btc(double value) => value.toStringAsFixed(8);

  String _tradeDate(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  /// 보유 수량, 투입 원금, 실현손익과 거래 내역 목록
  Widget _buildTradeSummary(BuildContext context, AvgPricePnlAnalysis analysis) {
    final colors = context.coconutColors;
    Widget stat(String title, String value, {Color? color}) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: CoconutTypography.caption_10.copyWith(color: colors.secondaryText)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: CoconutTypography.body3_12_Number.copyWith(color: color ?? colors.primaryText),
            ),
          ),
        ],
      ),
    );
    final rows = _showAllTrades ? analysis.tradeRows : analysis.tradeRows.take(5).toList();
    return DecoratedBox(
      key: const Key('avg-price-pnl-trade-summary'),
      decoration: BoxDecoration(color: colors.homeSurface, borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.avg_pnl_detail.summary_title,
              style: CoconutTypography.body2_14_Bold.copyWith(color: colors.primaryText),
            ),
            const SizedBox(height: 2),
            Text(
              t.avg_pnl_detail.trade_count(buys: analysis.buyCount, sells: analysis.sellCount),
              style: CoconutTypography.caption_10.copyWith(color: colors.tertiaryText),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                stat(t.avg_pnl_detail.holdings, '${_btc(analysis.currentHoldings)} BTC'),
                stat(t.avg_pnl_detail.invested, '${_fiat.symbol}${_number(analysis.currentCost)}'),
                stat(
                  t.avg_pnl_detail.realized_pnl,
                  _signed(analysis.realizedPnl),
                  color: homePriceColorOf(context, analysis.realizedPnl, neutral: colors.primaryText),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              t.avg_pnl_detail.trade_list,
              style: CoconutTypography.body3_12_Bold.copyWith(color: colors.secondaryText),
            ),
            const SizedBox(height: 6),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    SizedBox(
                      width: 78,
                      child: Text(
                        _tradeDate(row.day),
                        style: CoconutTypography.caption_10_Number.copyWith(color: colors.tertiaryText),
                      ),
                    ),
                    SizedBox(
                      width: 34,
                      child: Text(
                        row.isBuy ? t.avg_pnl_detail.trade_buy : t.avg_pnl_detail.trade_sell,
                        style: CoconutTypography.caption_10.copyWith(
                          color: row.isBuy ? colors.priceUpText : colors.priceDownText,
                        ),
                      ),
                    ),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${_btc(row.qty)} @ ${_fiat.symbol}${_number(row.price)}',
                          maxLines: 1,
                          style: CoconutTypography.caption_10_Number.copyWith(color: colors.primaryText),
                        ),
                      ),
                    ),
                    if (row.avgAfter != null)
                      Text(
                        '${t.avg_pnl_detail.trade_avg_after} ${_fiat.symbol}${_number(row.avgAfter!)}',
                        style: CoconutTypography.caption_10_Number.copyWith(color: colors.tertiaryText),
                      ),
                  ],
                ),
              ),
            if (analysis.tradeRows.length > 5)
              GestureDetector(
                key: const Key('avg-price-pnl-trades-toggle'),
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _showAllTrades = !_showAllTrades),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Center(
                    child: Text(
                      _showAllTrades ? t.avg_pnl_detail.show_less : t.avg_pnl_detail.show_all,
                      style: CoconutTypography.body3_12_Bold.copyWith(color: colors.secondaryText),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCard(
    BuildContext context, {
    required String title,
    required String description,
    required String headline,
    required Widget chart,
    Color? headlineColor,
    List<(String, Color)> legend = const [],
  }) {
    final colors = context.coconutColors;
    return DecoratedBox(
      decoration: BoxDecoration(color: colors.homeSurface, borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: CoconutTypography.body2_14_Bold.copyWith(color: colors.primaryText)),
            const SizedBox(height: 2),
            Text(description, style: CoconutTypography.caption_10.copyWith(color: colors.tertiaryText)),
            const SizedBox(height: 8),
            Text(
              headline,
              style: CoconutTypography.heading4_18_NumberBold.copyWith(color: headlineColor ?? colors.primaryText),
            ),
            if (legend.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 12,
                children: [
                  for (final (name, color) in legend)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 4),
                        Text(name, style: CoconutTypography.caption_10.copyWith(color: colors.secondaryText)),
                      ],
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            chart,
          ],
        ),
      ),
    );
  }
}
