import 'dart:ui' show ImageFilter;

import 'package:coconut_wallet/design_system/context/coconut_theme_context_extension.dart';
import 'package:coconut_wallet/localization/strings.g.dart';
import 'package:coconut_wallet/screens/home/btc_wave_screen.dart';
import 'package:coconut_wallet/services/chart/kline.dart';
import 'package:coconut_wallet/widgets/features/home/widgets/btc_candle_view.dart';
import 'package:flutter/material.dart';

/// 폴드를 펼쳤을 때 홈 왼쪽에 고정되는 반투명 패널. 접은 화면에서는 보이지 않는 추가 위젯이 들어간다.
class FoldSidePanel extends StatelessWidget {
  /// 이 폭 이상이면(폴드 펼침) 왼쪽 패널을 붙인다.
  static const double minWidth = 700;

  /// 오른쪽 홈 그리드 폭. 폰 화면과 같은 4열이 나오도록 고정한다.
  static const double homeWidth = 460;

  const FoldSidePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.coconutColors;
    return SafeArea(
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
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 3, child: _chart(context, ChartInterval.h4, {ChartIndicator.ma})),
                  const SizedBox(height: 12),
                  Expanded(flex: 2, child: _chart(context, ChartInterval.d1, {ChartIndicator.bollinger})),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chart(BuildContext context, ChartInterval interval, Set<ChartIndicator> indicators) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => BtcWaveScreen.open(context),
      child: BtcCandleView(
        interval: interval,
        indicators: indicators,
        wide: true,
        errorText: t.home_widgets.btc_chart_error,
      ),
    );
  }
}
