import 'dart:async';
import 'dart:math' as math;

import 'package:coconut_design_system/coconut_design_system.dart' show CoconutTypography;
import 'package:coconut_wallet/design_system/context/coconut_theme_context_extension.dart';
import 'package:coconut_wallet/extensions/int_extensions.dart';
import 'package:coconut_wallet/services/chart/chart_data.dart';
import 'package:coconut_wallet/services/chart/kline.dart';
import 'package:coconut_wallet/services/chart/kline_service.dart';
import 'package:coconut_wallet/services/chart/kline_stream.dart';
import 'package:coconut_wallet/widgets/features/home/widgets/home_widget_parts.dart';
import 'package:flutter/material.dart';

const _emaColors = [Color(0xFFE0A030), Color(0xFF3A7BD5), Color(0xFF8A4FD0)];
const _bollingerColor = Color(0xFF5B7FA6);
const _tenkanColor = Color(0xFFD9534F);
const _kijunColor = Color(0xFF2F6DB5);
const _cloudUpColor = Color(0xFF3FAE7A);
const _cloudDownColor = Color(0xFFD96A6A);

/// 홈의 BTC 차트 위젯. 바이낸스 BTCUSDT 캔들에 이동평균·볼린저·일목을 켜고 끌 수 있다.
class BtcCandleView extends StatefulWidget {
  final ChartInterval interval;
  final Set<ChartIndicator> indicators;
  final bool wide;
  final String errorText;
  final KlineService? service;

  const BtcCandleView({
    super.key,
    required this.interval,
    required this.indicators,
    required this.wide,
    required this.errorText,
    this.service,
  });

  @override
  State<BtcCandleView> createState() => _BtcCandleViewState();
}

class _BtcCandleViewState extends State<BtcCandleView> with WidgetsBindingObserver {
  /// 위젯이 다시 만들어져도 깜빡이지 않도록 시간봉별로 마지막으로 받은 캔들을 둔다.
  static final Map<ChartInterval, List<Kline>> _cache = {};
  static double? _lastChange24h;

  late final KlineService _service = widget.service ?? KlineService();
  List<Kline>? _candles;
  double? _change24h;
  bool _failed = false;
  Timer? _timer;
  KlineStream? _stream;
  DateTime _lastPaint = DateTime.fromMillisecondsSinceEpoch(0);
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _candles = _cache[widget.interval];
    _change24h = _lastChange24h;
    _load();
    // 실시간 연결이 끊긴 동안을 메우는 안전망이라 주기를 느리게 둔다.
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _load());
    _openStream();
  }

  void _openStream() {
    _stream?.stop();
    _stream = KlineStream(interval: widget.interval, onCandle: _onLive, onChange24h: _onChange)..start();
  }

  void _onChange(double percent) {
    if (_disposed) return;
    _change24h = percent;
    _lastChange24h = percent;
  }

  void _onLive(Kline live) {
    if (_disposed) return;
    final current = _candles;
    if (current == null) return; // 과거 캔들을 받기 전에는 합칠 대상이 없다.
    final merged = mergeLiveKline(current, live);
    _candles = merged;
    _cache[widget.interval] = merged;
    final now = DateTime.now();
    // 체결이 몰려도 화면은 초당 4번까지만 다시 그린다.
    if (now.difference(_lastPaint) < const Duration(milliseconds: 250)) return;
    _lastPaint = now;
    setState(() => _failed = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load();
      _openStream();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _stream?.stop();
    }
  }

  @override
  void didUpdateWidget(BtcCandleView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.interval != widget.interval) {
      setState(() {
        _candles = _cache[widget.interval];
        _failed = false;
      });
      _load();
      _openStream();
    }
  }

  Future<void> _load() async {
    final interval = widget.interval;
    try {
      final change = await _service.fetchChange24h().then<double?>((v) => v).catchError((_) => null);
      final candles = await _service.fetch(interval);
      if (change != null) {
        _change24h = change;
        _lastChange24h = change;
      }
      _cache[interval] = candles;
      if (_disposed || interval != widget.interval) return;
      setState(() {
        _candles = candles;
        _failed = false;
      });
    } catch (_) {
      if (_disposed || interval != widget.interval) return;
      if (_candles == null) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _stream?.stop();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.coconutColors;
    final candles = _candles;
    final header = _header(context, candles);
    final Widget body;
    if (candles == null || candles.length < 2) {
      body = Center(
        child:
            _failed
                ? Text(widget.errorText, style: CoconutTypography.body3_12.copyWith(color: colors.tertiaryText))
                : const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
      );
    } else {
      final data = ChartData.build(candles, widget.indicators, count: widget.wide ? 60 : 36);
      body = _ChartBody(key: const Key('btc-candle-chart'), data: data, interval: widget.interval);
    }
    return HomeWidgetCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [header, const SizedBox(height: 6), Expanded(child: body)],
      ),
    );
  }

  Widget _header(BuildContext context, List<Kline>? candles) {
    final colors = context.coconutColors;
    final last = candles == null || candles.isEmpty ? null : candles.last;
    // 바이낸스 24시간 변동률(움직이는 24시간 구간 기준). 시간봉과 상관없이 같다.
    final percent = _change24h;
    final rate = percent == null ? null : percent / 100;
    final tone = rate == null ? colors.primaryText : homePriceColorOf(context, rate, neutral: colors.primaryText);
    final legend = <(String, Color)>[
      if (widget.indicators.contains(ChartIndicator.ma)) ('EMA', _emaColors[0]),
      if (widget.indicators.contains(ChartIndicator.bollinger)) ('BB', _bollingerColor),
      if (widget.indicators.contains(ChartIndicator.ichimoku)) ('Ichimoku', _kijunColor),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'BTC/USDT · ${widget.interval.code.toUpperCase()}',
          style: CoconutTypography.caption_10.copyWith(color: colors.secondaryText),
        ),
        const SizedBox(width: 8),
        for (final (name, color) in legend)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Text(name, style: CoconutTypography.caption_10.copyWith(color: color, fontSize: 9)),
          ),
        const Spacer(),
        if (last != null)
          Text(
            last.close.round().toThousandsSeparatedString(),
            key: const Key('btc-candle-price'),
            style: CoconutTypography.body2_14_Bold.copyWith(color: tone),
          ),
        if (rate != null) ...[
          const SizedBox(width: 6),
          Text(
            '24h ${rate >= 0 ? '+' : '-'}${(rate.abs() * 100).toStringAsFixed(2)}%',
            style: CoconutTypography.caption_10_Number.copyWith(color: tone),
          ),
        ],
      ],
    );
  }
}

class _ChartBody extends StatelessWidget {
  final ChartData data;
  final ChartInterval interval;

  const _ChartBody({super.key, required this.data, required this.interval});

  String _label(Kline candle) {
    final time = DateTime.fromMillisecondsSinceEpoch(candle.time);
    final date = '${time.month.toString().padLeft(2, '0')}-${time.day.toString().padLeft(2, '0')}';
    if (interval.duration >= const Duration(days: 1)) return date;
    return '$date ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.coconutColors;
    final labelStyle = CoconutTypography.caption_10_Number.copyWith(color: colors.tertiaryText, fontSize: 9);
    return Column(
      children: [
        Expanded(
          child: CustomPaint(
            size: Size.infinite,
            painter: _CandlePainter(
              data: data,
              upColor: colors.priceUpText,
              downColor: colors.priceDownText,
              gridColor: colors.tertiaryText.withValues(alpha: 0.18),
              labelColor: colors.tertiaryText,
              lastLineColor: colors.secondaryText,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.only(right: _CandlePainter.gutter),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_label(data.visible.first), style: labelStyle),
              Text(_label(data.visible.last), style: labelStyle),
            ],
          ),
        ),
      ],
    );
  }
}

class _CandlePainter extends CustomPainter {
  static const gutter = 44.0;
  static const _pad = 4.0;

  final ChartData data;
  final Color upColor;
  final Color downColor;
  final Color gridColor;
  final Color labelColor;
  final Color lastLineColor;

  const _CandlePainter({
    required this.data,
    required this.upColor,
    required this.downColor,
    required this.gridColor,
    required this.labelColor,
    required this.lastLineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final candles = data.visible;
    if (candles.isEmpty || size.width <= gutter || size.height <= 2 * _pad) return;
    final width = size.width - gutter;
    final slot = width / data.slots;
    double x(int i) => (i + 0.5) * slot;

    var low = candles.map((c) => c.low).reduce(math.min);
    var high = candles.map((c) => c.high).reduce(math.max);
    for (final value in [...data.bbUpper, ...data.bbLower]) {
      if (value == null) continue;
      low = math.min(low, value);
      high = math.max(high, value);
    }
    final pad = (high - low) * 0.06;
    low -= pad;
    high += pad;
    final range = high - low <= 0 ? 1.0 : high - low;
    double y(double value) => _pad + (size.height - 2 * _pad) * (1 - (value - low) / range);

    final gridPaint =
        Paint()
          ..color = gridColor
          ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final value = high - range * (i + 0.5) / 3;
      final dy = y(value);
      canvas.drawLine(Offset(0, dy), Offset(width, dy), gridPaint);
      final painter = TextPainter(
        text: TextSpan(
          text: value.round().toThousandsSeparatedString(),
          style: CoconutTypography.caption_10_Number.copyWith(color: labelColor, fontSize: 9),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: gutter - 2);
      painter.paint(canvas, Offset(width + 4, dy - painter.height / 2));
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, width, size.height));

    if (data.hasIchimoku) _paintCloud(canvas, x, y);
    if (data.hasBollinger) {
      _fillBand(canvas, data.bbUpper, data.bbLower, x, y, _bollingerColor.withValues(alpha: 0.10));
      _line(canvas, data.bbUpper, x, y, _bollingerColor, 1);
      _line(canvas, data.bbLower, x, y, _bollingerColor, 1);
      _line(canvas, data.bbMid, x, y, _bollingerColor.withValues(alpha: 0.7), 1, dashed: true);
    }
    if (data.hasIchimoku) {
      _line(canvas, data.cloudA, x, y, _cloudUpColor, 1);
      _line(canvas, data.cloudB, x, y, _cloudDownColor, 1);
      _line(canvas, data.kijun, x, y, _kijunColor, 1);
      _line(canvas, data.tenkan, x, y, _tenkanColor, 1);
    }
    for (var i = 0; i < data.emaLines.length; i++) {
      _line(canvas, data.emaLines[i], x, y, _emaColors[i % _emaColors.length], i == data.emaLines.length - 1 ? 1.6 : 1.2);
    }

    final bodyWidth = math.max(1.0, slot * 0.62);
    for (var i = 0; i < candles.length; i++) {
      final candle = candles[i];
      final color = candle.isUp ? upColor : downColor;
      final paint =
          Paint()
            ..color = color
            ..strokeWidth = 1;
      canvas.drawLine(Offset(x(i), y(candle.high)), Offset(x(i), y(candle.low)), paint);
      final top = y(math.max(candle.open, candle.close));
      final bottom = y(math.min(candle.open, candle.close));
      canvas.drawRect(
        Rect.fromLTRB(x(i) - bodyWidth / 2, top, x(i) + bodyWidth / 2, math.max(bottom, top + 1)),
        paint..style = PaintingStyle.fill,
      );
    }

    // 현재가 점선
    final lastY = y(candles.last.close);
    final dash =
        Paint()
          ..color = lastLineColor.withValues(alpha: 0.6)
          ..strokeWidth = 1;
    for (var dx = 0.0; dx < width; dx += 6) {
      canvas.drawLine(Offset(dx, lastY), Offset(math.min(dx + 3, width), lastY), dash);
    }
    canvas.restore();
  }

  void _line(
    Canvas canvas,
    List<double?> values,
    double Function(int) x,
    double Function(double) y,
    Color color,
    double strokeWidth, {
    bool dashed = false,
  }) {
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeJoin = StrokeJoin.round;
    var path = Path();
    var open = false;
    void flush() {
      if (open) canvas.drawPath(dashed ? _dashed(path) : path, paint);
      path = Path();
      open = false;
    }

    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      if (value == null) {
        flush();
        continue;
      }
      if (open) {
        path.lineTo(x(i), y(value));
      } else {
        path.moveTo(x(i), y(value));
        open = true;
      }
    }
    flush();
  }

  static Path _dashed(Path source) {
    final result = Path();
    for (final metric in source.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7) {
        result.addPath(metric.extractPath(d, math.min(d + 4, metric.length)), Offset.zero);
      }
    }
    return result;
  }

  void _fillBand(
    Canvas canvas,
    List<double?> upper,
    List<double?> lower,
    double Function(int) x,
    double Function(double) y,
    Color color,
  ) {
    final paint = Paint()..color = color;
    for (var i = 0; i + 1 < upper.length; i++) {
      final a = upper[i], b = upper[i + 1], c = lower[i + 1], d = lower[i];
      if (a == null || b == null || c == null || d == null) continue;
      canvas.drawPath(
        Path()
          ..moveTo(x(i), y(a))
          ..lineTo(x(i + 1), y(b))
          ..lineTo(x(i + 1), y(c))
          ..lineTo(x(i), y(d))
          ..close(),
        paint,
      );
    }
  }

  /// 선행스팬 A, B 사이를 채운다. A가 위면 초록, 아래면 빨강.
  void _paintCloud(Canvas canvas, double Function(int) x, double Function(double) y) {
    for (var i = 0; i + 1 < data.cloudA.length; i++) {
      final a0 = data.cloudA[i], a1 = data.cloudA[i + 1], b0 = data.cloudB[i], b1 = data.cloudB[i + 1];
      if (a0 == null || a1 == null || b0 == null || b1 == null) continue;
      final up = (a0 + a1) >= (b0 + b1);
      canvas.drawPath(
        Path()
          ..moveTo(x(i), y(a0))
          ..lineTo(x(i + 1), y(a1))
          ..lineTo(x(i + 1), y(b1))
          ..lineTo(x(i), y(b0))
          ..close(),
        Paint()..color = (up ? _cloudUpColor : _cloudDownColor).withValues(alpha: 0.16),
      );
    }
  }

  @override
  bool shouldRepaint(_CandlePainter old) =>
      old.data != data ||
      old.upColor != upColor ||
      old.downColor != downColor ||
      old.gridColor != gridColor;
}
