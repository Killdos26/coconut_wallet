import 'dart:math' as math;

import 'package:coconut_design_system/coconut_design_system.dart' show CoconutTypography;
import 'package:coconut_wallet/design_system/context/coconut_theme_context_extension.dart';
import 'package:coconut_wallet/widgets/features/home/widgets/home_widget_parts.dart';
import 'package:flutter/material.dart';

/// 차트에 그릴 선 하나
class PnlSeries {
  final String name;
  final List<double> values;
  final Color color;

  /// 0(없으면 맨 아래) 기준선까지 옅게 채운다.
  final bool fill;

  /// 값이 바뀌는 날에만 꺾이는 계단형. 원금처럼 사고팔 때만 변하는 값에 쓴다.
  final bool step;

  /// 점선으로 그린다.
  final bool dashed;

  /// 점을 찍을 날의 인덱스(예: 매수한 날)
  final List<int> markers;

  const PnlSeries({
    required this.name,
    required this.values,
    required this.color,
    this.fill = false,
    this.step = false,
    this.dashed = false,
    this.markers = const [],
  });
}

String _dateLabel(DateTime day) => '${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

/// 차트 영역 좌표. 선 차트와 막대 차트가 같이 쓴다.
class _ChartGeometry {
  static const gutter = 52.0;
  static const rightPadding = 8.0;
  static const verticalPadding = 8.0;

  final Size size;
  final double minimum;
  final double maximum;
  final int count;
  final bool bars;

  const _ChartGeometry({
    required this.size,
    required this.minimum,
    required this.maximum,
    required this.count,
    required this.bars,
  });

  double get left => gutter;
  double get right => size.width - rightPadding;
  double get top => verticalPadding;
  double get bottom => size.height - verticalPadding;
  double get slot => (right - left) / math.max(count, 1);

  double x(int index) {
    if (bars) return left + slot * (index + 0.5);
    return count < 2 ? (left + right) / 2 : left + (right - left) * index / (count - 1);
  }

  double y(double value) {
    final range = maximum - minimum;
    final ratio = range <= 0 ? 0.5 : (value - minimum) / range;
    return top + (bottom - top) * (1 - ratio);
  }

  int indexAt(double dx) {
    if (count == 0) return 0;
    final raw = bars ? ((dx - left) / slot).floor() : (((dx - left) / (right - left)) * (count - 1)).round();
    return raw.clamp(0, count - 1);
  }
}

/// 값 범위를 정한다. 0을 넣으면 0 기준선이 항상 보이고, 위아래로 조금 여유를 둔다.
({double minimum, double maximum}) _rangeOf(Iterable<double> values, {required bool includeZero}) {
  var minimum = values.reduce(math.min);
  var maximum = values.reduce(math.max);
  if (includeZero) {
    minimum = math.min(minimum, 0);
    maximum = math.max(maximum, 0);
  }
  if (maximum - minimum < 1e-9) {
    final pad = maximum.abs() < 1e-9 ? 1.0 : maximum.abs() * 0.05;
    return (minimum: minimum - pad, maximum: maximum + pad);
  }
  final pad = (maximum - minimum) * 0.08;
  return (
    minimum: includeZero && minimum == 0 ? 0 : minimum - pad,
    maximum: includeZero && maximum == 0 ? 0 : maximum + pad,
  );
}

/// 손가락을 대면(끌어도 됨) 그 날짜의 값을 툴팁으로 보여 주는 차트의 공통 틀
class _TouchChart extends StatefulWidget {
  final List<DateTime> days;
  final List<PnlSeries> series;
  final bool bars;
  final bool includeZero;
  final double height;
  final String Function(double value) axisLabel;
  final String Function(double value) tooltipValue;

  /// 막대 차트에서 막대 색을 값 부호로 정한다.
  final Color? upColor;
  final Color? downColor;

  const _TouchChart({
    required this.days,
    required this.series,
    required this.bars,
    required this.includeZero,
    required this.height,
    required this.axisLabel,
    required this.tooltipValue,
    this.upColor,
    this.downColor,
  });

  @override
  State<_TouchChart> createState() => _TouchChartState();
}

class _TouchChartState extends State<_TouchChart> {
  static const tooltipWidth = 148.0;
  int? _selected;

  void _select(_ChartGeometry geometry, double dx) {
    final index = geometry.indexAt(dx);
    if (index != _selected) setState(() => _selected = index);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.coconutColors;
    final count = widget.days.length;
    if (count < 2 || widget.series.isEmpty || widget.series.any((s) => s.values.length != count)) {
      return SizedBox(height: widget.height);
    }
    final range = _rangeOf(widget.series.expand((s) => s.values), includeZero: widget.includeZero || widget.bars);
    final selected = _selected != null && _selected! < count ? _selected : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(constraints.maxWidth, widget.height);
              final geometry = _ChartGeometry(
                size: size,
                minimum: range.minimum,
                maximum: range.maximum,
                count: count,
                bars: widget.bars,
              );
              final tooltip = selected == null ? null : _buildTooltip(context, geometry, selected);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (details) => _select(geometry, details.localPosition.dx),
                      onHorizontalDragStart: (details) => _select(geometry, details.localPosition.dx),
                      onHorizontalDragUpdate: (details) => _select(geometry, details.localPosition.dx),
                      child: CustomPaint(
                        painter: _PnlChartPainter(
                          geometry: geometry,
                          series: widget.series,
                          selected: selected,
                          axisLabel: widget.axisLabel,
                          gridColor: colors.tertiaryText.withValues(alpha: 0.18),
                          zeroColor: colors.tertiaryText.withValues(alpha: 0.5),
                          labelColor: colors.tertiaryText,
                          guideColor: colors.secondaryText,
                          upColor: widget.upColor ?? colors.priceUpText,
                          downColor: widget.downColor ?? colors.priceDownText,
                        ),
                      ),
                    ),
                  ),
                  if (tooltip != null) tooltip,
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.only(left: _ChartGeometry.gutter, right: _ChartGeometry.rightPadding),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _dateLabel(widget.days.first),
                style: CoconutTypography.caption_10_Number.copyWith(color: colors.tertiaryText),
              ),
              Text(
                _dateLabel(widget.days.last),
                style: CoconutTypography.caption_10_Number.copyWith(color: colors.tertiaryText),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTooltip(BuildContext context, _ChartGeometry geometry, int index) {
    final colors = context.coconutColors;
    final x = geometry.x(index);
    final onLeft = x > geometry.size.width / 2;
    final left = (onLeft ? x - 10 - tooltipWidth : x + 10).clamp(0.0, math.max(0.0, geometry.size.width - tooltipWidth)).toDouble();
    return Positioned(
      left: left,
      top: 0,
      width: tooltipWidth,
      child: IgnorePointer(
        child: DecoratedBox(
          key: const Key('pnl-chart-tooltip'),
          decoration: BoxDecoration(
            color: colors.homeBackground,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.tertiaryText.withValues(alpha: 0.35)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${widget.days[index].year}-${_dateLabel(widget.days[index])}',
                  style: CoconutTypography.caption_10_Number.copyWith(color: colors.secondaryText),
                ),
                const SizedBox(height: 4),
                for (final series in widget.series)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      children: [
                        if (widget.series.length > 1) ...[
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(color: series.color, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              widget.series.length > 1
                                  ? '${series.name} ${widget.tooltipValue(series.values[index])}'
                                  : widget.tooltipValue(series.values[index]),
                              maxLines: 1,
                              style: CoconutTypography.body3_12_Number.copyWith(
                                color: colors.primaryText,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PnlChartPainter extends CustomPainter {
  final _ChartGeometry geometry;
  final List<PnlSeries> series;
  final int? selected;
  final String Function(double value) axisLabel;
  final Color gridColor;
  final Color zeroColor;
  final Color labelColor;
  final Color guideColor;
  final Color upColor;
  final Color downColor;

  _PnlChartPainter({
    required this.geometry,
    required this.series,
    required this.selected,
    required this.axisLabel,
    required this.gridColor,
    required this.zeroColor,
    required this.labelColor,
    required this.guideColor,
    required this.upColor,
    required this.downColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _paintGrid(canvas);
    if (geometry.bars) {
      _paintBars(canvas);
    } else {
      _paintLines(canvas);
    }
    _paintSelection(canvas);
  }

  void _paintGrid(Canvas canvas) {
    final gridPaint =
        Paint()
          ..color = gridColor
          ..strokeWidth = 1;
    const ticks = 4;
    for (var i = 0; i < ticks; i++) {
      final value = geometry.maximum - (geometry.maximum - geometry.minimum) * i / (ticks - 1);
      final y = geometry.y(value);
      canvas.drawLine(Offset(geometry.left, y), Offset(geometry.right, y), gridPaint);
      final painter = TextPainter(
        text: TextSpan(
          text: axisLabel(value),
          style: CoconutTypography.caption_10_Number.copyWith(color: labelColor, fontSize: 9),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: _ChartGeometry.gutter - 4);
      painter.paint(canvas, Offset(0, y - painter.height / 2));
    }
    if (geometry.minimum < 0 && geometry.maximum > 0) {
      final y = geometry.y(0);
      canvas.drawLine(
        Offset(geometry.left, y),
        Offset(geometry.right, y),
        Paint()
          ..color = zeroColor
          ..strokeWidth = 1,
      );
    }
  }

  double get _baseline => geometry.minimum < 0 && geometry.maximum > 0 ? geometry.y(0) : geometry.bottom;

  void _paintLines(Canvas canvas) {
    for (final line in series) {
      final points = [for (var i = 0; i < line.values.length; i++) Offset(geometry.x(i), geometry.y(line.values[i]))];
      final Path path;
      if (line.step) {
        path = Path()..moveTo(points.first.dx, points.first.dy);
        for (var i = 1; i < points.length; i++) {
          path
            ..lineTo(points[i].dx, points[i - 1].dy)
            ..lineTo(points[i].dx, points[i].dy);
        }
      } else {
        path = smoothPath(points);
      }
      if (line.fill) {
        final area =
            Path.from(path)
              ..lineTo(points.last.dx, _baseline)
              ..lineTo(points.first.dx, _baseline)
              ..close();
        canvas.drawPath(
          area,
          Paint()
            ..style = PaintingStyle.fill
            ..color = line.color.withValues(alpha: 0.14),
        );
      }
      final stroke =
          Paint()
            ..color = line.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round;
      canvas.drawPath(line.dashed ? _dashed(path, 6, 4) : path, stroke);
      for (final index in line.markers) {
        if (index < 0 || index >= points.length) continue;
        canvas.drawCircle(points[index], 4.5, Paint()..color = zeroColor.withValues(alpha: 1));
        canvas.drawCircle(points[index], 3, Paint()..color = line.color);
      }
    }
  }

  static Path _dashed(Path source, double dash, double gap) {
    final result = Path();
    for (final metric in source.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        result.addPath(metric.extractPath(distance, math.min(distance + dash, metric.length)), Offset.zero);
        distance += dash + gap;
      }
    }
    return result;
  }

  void _paintBars(Canvas canvas) {
    final values = series.first.values;
    final barWidth = math.min(geometry.slot * 0.5, 14.0);
    final zeroY = geometry.y(0);
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      if (value == 0) continue;
      final y = geometry.y(value);
      final rect = Rect.fromLTRB(geometry.x(i) - barWidth / 2, math.min(y, zeroY), geometry.x(i) + barWidth / 2, math.max(y, zeroY));
      final color = value > 0 ? upColor : downColor;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2)),
        Paint()..color = selected == null || selected == i ? color : color.withValues(alpha: 0.45),
      );
    }
  }

  void _paintSelection(Canvas canvas) {
    final index = selected;
    if (index == null) return;
    final x = geometry.x(index);
    final guide =
        Paint()
          ..color = guideColor.withValues(alpha: 0.7)
          ..strokeWidth = 1;
    for (var y = geometry.top; y < geometry.bottom; y += 6) {
      canvas.drawLine(Offset(x, y), Offset(x, math.min(y + 3, geometry.bottom)), guide);
    }
    if (geometry.bars) return;
    for (final line in series) {
      canvas.drawCircle(Offset(x, geometry.y(line.values[index])), 4, Paint()..color = line.color);
    }
  }

  @override
  bool shouldRepaint(_PnlChartPainter old) =>
      old.series != series || old.selected != selected || old.geometry.size != geometry.size || old.geometry.minimum != geometry.minimum || old.geometry.maximum != geometry.maximum;
}

/// 선 차트(여러 줄, 영역 채우기 가능). 터치하면 그 날짜의 값을 툴팁으로 보여 준다.
class PnlLineChart extends StatelessWidget {
  final List<DateTime> days;
  final List<PnlSeries> series;
  final String Function(double value) axisLabel;
  final String Function(double value) tooltipValue;
  final bool includeZero;
  final double height;

  const PnlLineChart({
    super.key,
    required this.days,
    required this.series,
    required this.axisLabel,
    required this.tooltipValue,
    this.includeZero = false,
    this.height = 180,
  });

  @override
  Widget build(BuildContext context) => _TouchChart(
    days: days,
    series: series,
    bars: false,
    includeZero: includeZero,
    height: height,
    axisLabel: axisLabel,
    tooltipValue: tooltipValue,
  );
}

/// 막대 차트(0 기준 위는 상승색, 아래는 하락색). 터치하면 그 날짜의 값을 툴팁으로 보여 준다.
class PnlBarChart extends StatelessWidget {
  final List<DateTime> days;
  final List<double> values;
  final String Function(double value) axisLabel;
  final String Function(double value) tooltipValue;
  final double height;

  const PnlBarChart({
    super.key,
    required this.days,
    required this.values,
    required this.axisLabel,
    required this.tooltipValue,
    this.height = 160,
  });

  @override
  Widget build(BuildContext context) => _TouchChart(
    days: days,
    series: [PnlSeries(name: '', values: values, color: context.coconutColors.primaryText)],
    bars: true,
    includeZero: true,
    height: height,
    axisLabel: axisLabel,
    tooltipValue: tooltipValue,
  );
}
