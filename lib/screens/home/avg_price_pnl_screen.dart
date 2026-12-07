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

/// 평단 손익 위젯을 누르면 여는 상세 화면.
/// 평가금액, 누적 수익률, 일별 손익, 누적 평가손익 차트를 보여 주고, 차트를 터치하면 그날의 값을 툴팁으로 보여 준다.
class AvgPricePnlScreen extends StatefulWidget {
  static const routeName = '/avg-price-pnl';

  final List<int>? walletIds;
  final FiatCode fiat;
  final int avgPrice;
  final HomeWidgetPeriod initialPeriod;

  const AvgPricePnlScreen({
    super.key,
    required this.walletIds,
    required this.fiat,
    required this.avgPrice,
    required this.initialPeriod,
  });

  static Future<void> open(
    BuildContext context, {
    required HomeWidgetsViewModel data,
    required List<int>? walletIds,
    required FiatCode fiat,
    required int avgPrice,
    required HomeWidgetPeriod period,
  }) {
    return Navigator.of(context).push(
      CupertinoPageRoute<void>(
        settings: const RouteSettings(name: routeName),
        builder:
            (_) => ChangeNotifierProvider<HomeWidgetsViewModel>.value(
              value: data,
              child: AvgPricePnlScreen(walletIds: walletIds, fiat: fiat, avgPrice: avgPrice, initialPeriod: period),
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
            );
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
                    _buildSummary(context, analysis, prices!.last),
                    const SizedBox(height: 20),
                    _buildPeriodChips(context),
                    const SizedBox(height: 12),
                    _buildCard(
                      context,
                      title: t.avg_pnl_detail.net_worth,
                      description: t.avg_pnl_detail.net_worth_desc,
                      headline: '${_fiat.symbol}${_number(analysis.totalValue)}',
                      chart: PnlLineChart(
                        key: const Key('avg-price-pnl-chart-net-worth'),
                        days: analysis.days,
                        series: [
                          PnlSeries(
                            name: t.avg_pnl_detail.net_worth,
                            values: analysis.netWorth,
                            color: colors.homeChartLine,
                            fill: true,
                          ),
                        ],
                        axisLabel: _axisAmount,
                        tooltipValue: (value) => '${_fiat.symbol}${_number(value)}',
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildCard(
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
                    ),
                    const SizedBox(height: 12),
                    _buildCard(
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
                    ),
                    const SizedBox(height: 12),
                    _buildCard(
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
                    ),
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

  Widget _buildSummary(BuildContext context, AvgPricePnlAnalysis analysis, int currentPrice) {
    final colors = context.coconutColors;
    Color tone(double value) => homePriceColorOf(context, value, neutral: colors.primaryText);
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
        const SizedBox(height: 4),
        Text(
          '${t.avg_pnl_detail.avg_price} ${_fiat.symbol}${widget.avgPrice.toThousandsSeparatedString()}'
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
