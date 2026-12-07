import 'dart:ui' show ImageFilter;

import 'package:coconut_design_system/coconut_design_system.dart' show CoconutTypography;
import 'package:coconut_wallet/constants/shared_pref_keys.dart';
import 'package:coconut_wallet/design_system/context/coconut_theme_context_extension.dart';
import 'package:coconut_wallet/localization/strings.g.dart';
import 'package:coconut_wallet/model/home/fold_panel_item.dart';
import 'package:coconut_wallet/model/home/home_item_ids.dart';
import 'package:coconut_wallet/model/home/home_widget_settings.dart';
import 'package:coconut_wallet/providers/view_model/home/home_view_model.dart';
import 'package:coconut_wallet/providers/view_model/home/home_widgets_view_model.dart';
import 'package:coconut_wallet/repository/shared_preference/shared_prefs_repository.dart';
import 'package:coconut_wallet/screens/home/avg_price_pnl_screen.dart';
import 'package:coconut_wallet/screens/home/btc_wave_screen.dart';
import 'package:coconut_wallet/services/chart/kline.dart';
import 'package:coconut_wallet/widgets/features/home/widgets/btc_candle_view.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:coconut_wallet/enums/fiat_enums.dart';

/// 폴드를 펼쳤을 때 홈 왼쪽에 고정되는 반투명 패널. 접은 화면에서는 보이지 않는 차트를 최대 3개까지 세로로 쌓아 보여 준다.
class FoldSidePanel extends StatefulWidget {
  /// 이 폭 이상이면(폴드 펼침) 왼쪽 패널을 붙인다.
  static const double minWidth = 700;

  /// 오른쪽 홈 그리드 폭. 폰 화면과 같은 4열이 나오도록 고정한다.
  static const double homeWidth = 460;

  const FoldSidePanel({super.key});

  @override
  State<FoldSidePanel> createState() => _FoldSidePanelState();
}

class _FoldSidePanelState extends State<FoldSidePanel> {
  late List<FoldPanelItem> _items;
  late Set<ChartIndicator> _indicators;

  @override
  void initState() {
    super.initState();
    final prefs = SharedPrefsRepository();
    _items = FoldPanelItem.parseAll(prefs.getString(SharedPrefKeys.kFoldPanelItems));
    final raw = prefs.getString(SharedPrefKeys.kFoldPanelIndicators);
    _indicators =
        raw.isEmpty
            ? {ChartIndicator.ma}
            : {
              for (final name in raw.split(','))
                for (final value in ChartIndicator.values)
                  if (value.name == name) value,
            };
  }

  void _save(List<FoldPanelItem> items, Set<ChartIndicator> indicators) {
    setState(() {
      _items = items;
      _indicators = indicators;
    });
    final prefs = SharedPrefsRepository();
    prefs.setString(SharedPrefKeys.kFoldPanelItems, FoldPanelItem.encodeAll(items));
    prefs.setString(SharedPrefKeys.kFoldPanelIndicators, indicators.map((e) => e.name).join(','));
  }

  Future<void> _edit() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.coconutColors.homeBackground,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder:
          (_) => FoldPanelEditSheet(
            items: _items,
            indicators: _indicators,
            onChanged: _save,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.coconutColors;
    // 펼치는 순간 왼쪽에서 부드럽게 밀려 나온다.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder:
          (context, value, child) =>
              Opacity(opacity: value, child: Transform.translate(offset: Offset(-48 * (1 - value), 0), child: child)),
      child: SafeArea(
        right: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                key: const Key('fold-side-panel'),
                decoration: BoxDecoration(
                  color: colors.secondaryText.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: colors.secondaryText.withValues(alpha: 0.16)),
                ),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Text(
                            t.fold_panel.title,
                            style: CoconutTypography.body2_14_Bold.copyWith(color: colors.primaryText),
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          key: const Key('fold-panel-edit'),
                          tooltip: t.fold_panel.edit,
                          icon: Icon(Icons.tune_rounded, color: colors.secondaryText, size: 20),
                          onPressed: _edit,
                        ),
                      ],
                    ),
                    Expanded(
                      child:
                          _items.isEmpty
                              ? Center(
                                child: Text(
                                  t.fold_panel.empty,
                                  style: CoconutTypography.body3_12.copyWith(color: colors.tertiaryText),
                                ),
                              )
                              : ListView.separated(
                                padding: EdgeInsets.zero,
                                itemCount: _items.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 12),
                                itemBuilder: (context, index) => _buildItem(context, _items[index]),
                              ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItem(BuildContext context, FoldPanelItem item) {
    if (item.kind == FoldPanelKind.btc) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => BtcWaveScreen.open(context),
        child: SizedBox(
          height: 240,
          child: BtcCandleView(
            key: ValueKey(item.id),
            interval: item.interval!,
            indicators: _indicators,
            wide: true,
            errorText: t.home_widgets.btc_chart_error,
          ),
        ),
      );
    }
    return _PnlPanelCard(chart: item.pnl!);
  }
}

/// 홈의 평단 손익 위젯 설정(지갑·통화·평단·거래 내역)을 그대로 써서 차트 카드 하나를 보여 준다.
class _PnlPanelCard extends StatelessWidget {
  final PnlPanelChart chart;

  const _PnlPanelCard({required this.chart});

  @override
  Widget build(BuildContext context) {
    final colors = context.coconutColors;
    final home = context.watch<HomeViewModel>();
    final matches = home.configuration.items.where((item) => item.definitionId == HomeItemIds.avgPricePnl);
    final settings = matches.isEmpty ? null : HomeWidgetSettings.fromConfiguration(matches.first.configuration);
    final avgPrice = settings?.avgPrice;
    final hasTrades = settings?.trades?.isNotEmpty ?? false;
    if (settings == null || (avgPrice == null && !hasTrades)) {
      return DecoratedBox(
        decoration: BoxDecoration(color: colors.homeSurface, borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            t.fold_panel.no_avg_widget,
            style: CoconutTypography.body3_12.copyWith(color: colors.tertiaryText),
          ),
        ),
      );
    }
    return AvgPricePnlScreen(
      walletIds: settings.walletIds,
      fiat: settings.fiats?.first ?? FiatCode.USD,
      avgPrice: avgPrice ?? 0,
      trades: settings.trades,
      initialPeriod: settings.period ?? HomeWidgetPeriod.week,
      embeddedChart: chart,
    );
  }
}

/// 패널에 보일 차트를 고르고 순서를 바꾸는 시트.
class FoldPanelEditSheet extends StatefulWidget {
  final List<FoldPanelItem> items;
  final Set<ChartIndicator> indicators;
  final void Function(List<FoldPanelItem> items, Set<ChartIndicator> indicators) onChanged;

  const FoldPanelEditSheet({super.key, required this.items, required this.indicators, required this.onChanged});

  @override
  State<FoldPanelEditSheet> createState() => _FoldPanelEditSheetState();
}

class _FoldPanelEditSheetState extends State<FoldPanelEditSheet> {
  late List<FoldPanelItem> _items = [...widget.items];
  late Set<ChartIndicator> _indicators = {...widget.indicators};

  void _commit() => widget.onChanged([..._items], {..._indicators});

  String _label(FoldPanelItem item) {
    if (item.kind == FoldPanelKind.btc) return 'BTC · ${item.interval!.code.toUpperCase()}';
    return switch (item.pnl!) {
      PnlPanelChart.netWorth => t.avg_pnl_detail.net_worth,
      PnlPanelChart.rate => t.avg_pnl_detail.cumulative_rate,
      PnlPanelChart.daily => t.avg_pnl_detail.daily_pnl,
      PnlPanelChart.profits => t.avg_pnl_detail.profits,
      PnlPanelChart.avgTrend => t.avg_pnl_detail.avg_trend,
    };
  }

  String _indicatorLabel(ChartIndicator indicator) => switch (indicator) {
    ChartIndicator.ma => 'EMA',
    ChartIndicator.bollinger => t.home_edit.chart_indicator_bollinger,
    ChartIndicator.ichimoku => t.home_edit.chart_indicator_ichimoku,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.coconutColors;
    final full = _items.length >= FoldPanelItem.maxItems;
    final rest = FoldPanelItem.allOptions.where((option) => !_items.contains(option)).toList();
    Widget group(String title, FoldPanelKind kind) {
      final options = rest.where((option) => option.kind == kind).toList();
      if (options.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: CoconutTypography.caption_10.copyWith(color: colors.tertiaryText)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in options)
                  ActionChip(
                    key: Key('fold-panel-add-${option.id}'),
                    label: Text(_label(option)),
                    onPressed:
                        full
                            ? null
                            : () {
                              setState(() => _items.add(option));
                              _commit();
                            },
                  ),
              ],
            ),
          ],
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t.fold_panel.selected(max: FoldPanelItem.maxItems),
                style: CoconutTypography.body2_14_Bold.copyWith(color: colors.primaryText),
              ),
              const SizedBox(height: 8),
              if (_items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    t.fold_panel.empty,
                    style: CoconutTypography.body3_12.copyWith(color: colors.tertiaryText),
                  ),
                ),
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                onReorder: (oldIndex, newIndex) {
                  setState(() {
                    if (newIndex > oldIndex) newIndex -= 1;
                    _items.insert(newIndex, _items.removeAt(oldIndex));
                  });
                  _commit();
                },
                children: [
                  for (final item in _items)
                    ListTile(
                      key: ValueKey(item.id),
                      contentPadding: EdgeInsets.zero,
                      title: Text(_label(item), style: CoconutTypography.body2_14.copyWith(color: colors.primaryText)),
                      trailing: IconButton(
                        icon: Icon(Icons.remove_circle_outline, color: colors.secondaryText),
                        onPressed: () {
                          setState(() => _items.remove(item));
                          _commit();
                        },
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                t.fold_panel.available,
                style: CoconutTypography.body2_14_Bold.copyWith(color: colors.primaryText),
              ),
              const SizedBox(height: 8),
              group(t.fold_panel.btc_group, FoldPanelKind.btc),
              group(t.fold_panel.pnl_group, FoldPanelKind.pnl),
              Text(
                t.fold_panel.indicators,
                style: CoconutTypography.body2_14_Bold.copyWith(color: colors.primaryText),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final indicator in ChartIndicator.values)
                    FilterChip(
                      label: Text(_indicatorLabel(indicator)),
                      selected: _indicators.contains(indicator),
                      onSelected: (on) {
                        setState(() => on ? _indicators.add(indicator) : _indicators.remove(indicator));
                        _commit();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: TextButton(onPressed: () => Navigator.pop(context), child: Text(t.fold_panel.done)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
