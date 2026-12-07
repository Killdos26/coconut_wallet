import 'dart:math' as math;

import 'package:coconut_design_system/coconut_design_system.dart' show CoconutTypography;
import 'package:coconut_wallet/design_system/context/coconut_theme_context_extension.dart';
import 'package:coconut_wallet/enums/fiat_enums.dart';
import 'package:coconut_wallet/widgets/features/home/widgets/home_widget_parts.dart';
import 'package:flutter/cupertino.dart';

class HomeFiatRow {
  final FiatCode fiat;
  final String amountText;
  final double? rate;

  const HomeFiatRow({required this.fiat, required this.amountText, this.rate});
}

/// 2×2: BTC 잔액 + 추이 + 법정화폐 환산액 + 기간 변화율
class BitcoinBalanceTrendView extends StatelessWidget {
  final HomeAmount balance;
  final String fiatText;
  final double? rate;
  final List<num> values;

  const BitcoinBalanceTrendView({
    super.key,
    required this.balance,
    required this.fiatText,
    required this.rate,
    required this.values,
  });

  @override
  Widget build(BuildContext context) {
    return HomeWidgetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HomeAmountText(
            amount: balance,
            numberStyle: CoconutTypography.heading4_18_NumberBold,
            unitStyle: CoconutTypography.body3_12_Number,
          ),
          Expanded(
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: HomeSparkline(values: values)),
          ),
          _TrendFooter(valueText: fiatText, rate: rate, valueColor: context.coconutColors.primaryText),
        ],
      ),
    );
  }
}

/// 2×2: 법정화폐 평가액 + 추이 + BTC 시세 + 24시간 변화율
/// 2×2: 비트코인 시세 추이. 잔액을 보여 주지 않아 가짜 잔액과 상관없다.
class FiatPriceTrendView extends StatelessWidget {
  final HomeAmount price;

  /// 아래 줄 왼쪽의 통화와 등락률 기준 기간(예: KRW · 1주)
  final String pairLabel;

  /// 기간 동안의 시세 등락률
  final double? rate;
  final List<num> values;

  const FiatPriceTrendView({
    super.key,
    required this.price,
    required this.pairLabel,
    required this.rate,
    required this.values,
  });

  @override
  Widget build(BuildContext context) {
    return HomeWidgetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HomeAmountText(
            amount: price,
            numberStyle: CoconutTypography.heading4_18_NumberBold,
            unitStyle: CoconutTypography.body3_12_Number,
          ),
          Expanded(
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: HomeSparkline(values: values)),
          ),
          _TrendFooter(
            valueText: pairLabel,
            rate: rate,
            valueColor: context.coconutColors.tertiaryText,
            valueStyle: CoconutTypography.body3_12_Bold,
          ),
        ],
      ),
    );
  }
}

class _TrendFooter extends StatelessWidget {
  static const changeWidth = 48.0;

  /// 줄 높이를 고정하고 아래 끝에 맞춰, 값의 길이가 바뀌어 글자가 줄어들어도 위치가 움직이지 않게 한다.
  static const height = 17.0;

  final String valueText;
  final double? rate;

  /// 정하지 않으면 변화율에 따른 상승/하락 색
  final Color? valueColor;
  final TextStyle? valueStyle;

  const _TrendFooter({required this.valueText, required this.rate, this.valueColor, this.valueStyle});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const Key('home-trend-footer'),
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomLeft,
              child: Text(
                valueText,
                maxLines: 1,
                style: (valueStyle ?? CoconutTypography.body3_12_NumberBold).copyWith(
                  color: valueColor ?? homePriceColorOf(context, rate, neutral: context.coconutColors.primaryText),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          HomeTrendChange(rate: rate, width: changeWidth),
        ],
      ),
    );
  }
}

/// 2×2: 통화별 BTC 시세
class FiatValuesView extends StatelessWidget {
  final List<HomeFiatRow> rows;

  const FiatValuesView({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    return HomeWidgetCard(
      child: _FiatRows(
        rows: rows,
        amountStyle: CoconutTypography.body2_14_NumberBold,
        dividerKeyPrefix: 'fiat-values-divider',
      ),
    );
  }
}

/// 2×2: BTC 잔액 + 통화별 환산액
class BitcoinBalanceByFiatView extends StatelessWidget {
  final HomeAmount balance;
  final List<HomeFiatRow> rows;

  const BitcoinBalanceByFiatView({super.key, required this.balance, required this.rows});

  @override
  Widget build(BuildContext context) {
    return HomeWidgetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HomeAmountText(
            amount: balance,
            numberStyle: CoconutTypography.heading4_18_NumberBold,
            unitStyle: CoconutTypography.body3_12_Number,
          ),
          const SizedBox(height: 8),
          Expanded(child: _FiatRows(rows: rows, amountStyle: CoconutTypography.body3_12_NumberBold)),
        ],
      ),
    );
  }
}

/// 통화별 줄. 금액이 칸보다 길면 가장 긴 금액에 맞춘 같은 크기로 모든 줄의 금액을 줄인다.
class _FiatRows extends StatelessWidget {
  static const arrowGap = 3.0;
  static const amountGap = 8.0;
  static final codeStyle = CoconutTypography.body3_12_Bold;

  final List<HomeFiatRow> rows;
  final TextStyle amountStyle;
  final String? dividerKeyPrefix;

  const _FiatRows({required this.rows, required this.amountStyle, this.dividerKeyPrefix});

  @override
  Widget build(BuildContext context) {
    final colors = context.coconutColors;
    final arrowSize = codeStyle.fontSize ?? 14;
    final numberStyle = amountStyle.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return LayoutBuilder(
      builder: (context, constraints) {
        final codeWidth = rows.fold<double>(0, (max, row) {
          final width = measureHomeText(context, row.fiat.code, codeStyle);
          return width > max ? width : max;
        });
        final available = constraints.maxWidth - arrowSize - arrowGap - codeWidth - amountGap;
        var scale = 1.0;
        for (final row in rows) {
          final width = measureHomeText(context, row.amountText, numberStyle);
          if (width > available && available > 0) scale = scale < available / width ? scale : available / width;
        }
        final scaledStyle = numberStyle.copyWith(fontSize: (numberStyle.fontSize ?? 14) * scale);
        Widget rowOf(HomeFiatRow row) => Row(
          children: [
            SizedBox(width: arrowSize, child: Center(child: _RateArrow(rate: row.rate, size: arrowSize))),
            const SizedBox(width: arrowGap),
            SizedBox(
              width: codeWidth,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(row.fiat.code, maxLines: 1, style: codeStyle.copyWith(color: colors.primaryText)),
              ),
            ),
            const SizedBox(width: amountGap),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  row.amountText,
                  maxLines: 1,
                  style: scaledStyle.copyWith(color: homePriceColorOf(context, row.rate, neutral: colors.primaryText)),
                ),
              ),
            ),
          ],
        );
        if (dividerKeyPrefix == null) {
          return Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (final row in rows) rowOf(row)],
          );
        }
        return Column(
          children: [
            for (final (index, row) in rows.indexed) ...[
              if (index > 0)
                Expanded(
                  child: Center(
                    child: Container(key: ValueKey('$dividerKeyPrefix-$index'), height: 1, color: colors.divider),
                  ),
                ),
              rowOf(row),
            ],
          ],
        );
      },
    );
  }
}

/// 통화 줄의 등락 표시. 글자 대신 도형 아이콘이라 글꼴과 상관없이 줄 가운데에 놓인다.
class _RateArrow extends StatelessWidget {
  final double? rate;
  final double size;

  const _RateArrow({required this.rate, required this.size});

  @override
  Widget build(BuildContext context) {
    final rate = this.rate;
    if (rate == null || rate == 0) {
      return Text(
        '–',
        key: const Key('fiat-rate-neutral'),
        style: CoconutTypography.body3_12.copyWith(color: context.coconutColors.tertiaryText, height: 1),
      );
    }
    return Icon(
      rate > 0 ? CupertinoIcons.arrowtriangle_up_fill : CupertinoIcons.arrowtriangle_down_fill,
      key: Key(rate > 0 ? 'fiat-rate-up' : 'fiat-rate-down'),
      size: size,
      color: homePriceColorOf(context, rate, neutral: context.coconutColors.tertiaryText),
    );
  }
}

/// 4×2: BTC 잔액 + 법정화폐 + 기간 변화율·변화량 + 일별 추이
class BalanceChangeOverTimeView extends StatelessWidget {
  final HomeAmount balance;
  final String fiatText;
  final double? rate;
  final String deltaText;
  final int deltaSign;
  final List<num> values;
  final List<String> dayLabels;

  const BalanceChangeOverTimeView({
    super.key,
    required this.balance,
    required this.fiatText,
    required this.rate,
    required this.deltaText,
    required this.deltaSign,
    required this.values,
    required this.dayLabels,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.coconutColors;
    final deltaColor = homePriceColorOf(context, deltaSign.toDouble(), neutral: colors.primaryText);
    return HomeWidgetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HomeAmountText(
                      amount: balance,
                      numberStyle: CoconutTypography.heading4_18_NumberBold,
                      unitStyle: CoconutTypography.body3_12_Number,
                    ),
                    Text(
                      fiatText,
                      key: const Key('balance-change-fiat'),
                      style: CoconutTypography.caption_10_Number.copyWith(color: colors.secondaryText),
                    ),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  HomeTrendChange(key: const Key('balance-change-rate'), rate: rate),
                  const SizedBox(height: 2),
                  Text(
                    deltaText,
                    key: const Key('balance-change-delta'),
                    style: CoconutTypography.body3_12_Number.copyWith(color: deltaColor),
                  ),
                ],
              ),
            ],
          ),
          Expanded(
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: HomeSparkline(values: values)),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final (index, label) in dayLabels.indexed) ...[
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: CoconutTypography.caption_10_Number.copyWith(color: colors.tertiaryText),
                    ),
                  ),
                ),
                if (index < dayLabels.length - 1) const SizedBox(width: 2),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// 평단 손익. 바이낸스의 PNL처럼 손익 금액과 수익률, 손익 추이(0 기준선)를 보여 준다.
/// [pnlText]가 null이면 평단가나 시세가 아직 없는 것이다.
class AvgPricePnlView extends StatelessWidget {
  final String title;
  final String? pnlText;

  /// (현재가 - 평단) / 평단
  final double? rate;

  /// 앱 기본 통화로 환산한 손익(예: -₩10,650,000). 없으면 표시하지 않는다.
  final String? secondaryText;

  /// 위 금액들의 부호. 색을 정한다.
  final int sign;
  final String avgPriceLabel;
  final String avgPriceText;
  final String priceLabel;
  final String priceText;
  final List<double> values;

  /// 차트 아래 날짜 라벨. 비어 있으면 표시하지 않는다.
  final List<String> dayLabels;
  final String emptyText;
  final bool wide;

  const AvgPricePnlView({
    super.key,
    required this.title,
    required this.pnlText,
    required this.rate,
    this.secondaryText,
    required this.sign,
    required this.avgPriceLabel,
    required this.avgPriceText,
    required this.priceLabel,
    required this.priceText,
    required this.values,
    required this.dayLabels,
    required this.emptyText,
    required this.wide,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.coconutColors;
    final pnlText = this.pnlText;
    if (pnlText == null) {
      return HomeWidgetCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: CoconutTypography.body3_12_Bold.copyWith(color: colors.secondaryText)),
            Expanded(
              child: Center(
                child: Text(
                  emptyText,
                  textAlign: TextAlign.center,
                  style: CoconutTypography.body3_12.copyWith(color: colors.tertiaryText),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final tone = homePriceColorOf(context, sign.toDouble(), neutral: colors.primaryText);
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: CoconutTypography.caption_10.copyWith(color: colors.secondaryText)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            pnlText,
            key: const Key('avg-price-pnl-amount'),
            maxLines: 1,
            style: CoconutTypography.heading4_18_NumberBold.copyWith(
              color: tone,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            HomeTrendChange(key: const Key('avg-price-pnl-rate'), rate: rate),
            if (secondaryText != null) ...[
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '≈ $secondaryText',
                    key: const Key('avg-price-pnl-secondary'),
                    maxLines: 1,
                    style: CoconutTypography.caption_10_Number.copyWith(color: tone),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
    final prices = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _PnlPriceLine(label: avgPriceLabel, value: avgPriceText),
        const SizedBox(height: 2),
        _PnlPriceLine(label: priceLabel, value: priceText),
      ],
    );
    final chart = _PnlChart(values: values, color: tone);
    final labels = dayLabels.isEmpty ? null : _PnlDayLabels(labels: dayLabels);

    if (wide) {
      return HomeWidgetCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [header, const Spacer(), prices],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: chart)),
                  if (labels != null) labels,
                ],
              ),
            ),
          ],
        ),
      );
    }
    return HomeWidgetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: chart)),
          if (labels != null) ...[labels, const SizedBox(height: 4)],
          _PnlPriceLine(label: avgPriceLabel, value: avgPriceText),
        ],
      ),
    );
  }
}

/// 차트 아래 날짜 라벨 줄
class _PnlDayLabels extends StatelessWidget {
  final List<String> labels;

  const _PnlDayLabels({required this.labels});

  @override
  Widget build(BuildContext context) {
    final color = context.coconutColors.tertiaryText;
    return Row(
      key: const Key('avg-price-pnl-day-labels'),
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final (index, label) in labels.indexed) ...[
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, maxLines: 1, style: CoconutTypography.caption_10_Number.copyWith(color: color)),
            ),
          ),
          if (index < labels.length - 1) const SizedBox(width: 2),
        ],
      ],
    );
  }
}

class _PnlPriceLine extends StatelessWidget {
  final String label;
  final String value;

  const _PnlPriceLine({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colors = context.coconutColors;
    return Row(
      children: [
        Text(label, style: CoconutTypography.caption_10.copyWith(color: colors.tertiaryText)),
        const SizedBox(width: 6),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: CoconutTypography.caption_10_Number.copyWith(
                color: colors.secondaryText,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 손익 추이선과 0(평단) 기준 점선
class _PnlChart extends StatelessWidget {
  static const strokeWidth = 2.0;

  final List<double> values;
  final Color color;

  const _PnlChart({required this.values, required this.color});

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) return const SizedBox.shrink();
    // 0이 항상 보이도록 범위에 포함한다.
    final minimum = math.min(0.0, values.reduce(math.min));
    final maximum = math.max(0.0, values.reduce(math.max));
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _ZeroLinePainter(
            minimum: minimum,
            maximum: maximum,
            inset: strokeWidth,
            color: context.coconutColors.tertiaryText.withValues(alpha: 0.5),
          ),
        ),
        HomeSparkline(values: values, color: color, strokeWidth: strokeWidth, minimum: minimum, maximum: maximum),
      ],
    );
  }
}

class _ZeroLinePainter extends CustomPainter {
  final double minimum;
  final double maximum;
  final double inset;
  final Color color;

  const _ZeroLinePainter({required this.minimum, required this.maximum, required this.inset, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final range = maximum - minimum;
    if (range <= 0 || size.isEmpty) return;
    final y = inset + (size.height - inset * 2) * (1 - (0 - minimum) / range);
    final paint =
        Paint()
          ..color = color
          ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 3, size.width), y), paint);
    }
  }

  @override
  bool shouldRepaint(_ZeroLinePainter oldDelegate) =>
      oldDelegate.minimum != minimum ||
      oldDelegate.maximum != maximum ||
      oldDelegate.inset != inset ||
      oldDelegate.color != color;
}
