import 'dart:async';
import 'dart:convert';

import 'package:coconut_wallet/services/chart/kline.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// 바이낸스 웹소켓으로 진행 중인 캔들을 실시간으로 받는다. 끊기면 잠시 뒤 다시 연결한다.
class KlineStream {
  static const _hosts = ['wss://data-stream.binance.vision/ws', 'wss://stream.binance.com:9443/ws'];

  final ChartInterval interval;
  final void Function(Kline candle) onCandle;
  final String symbol;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _retry;
  int _hostIndex = 0;
  int _failures = 0;
  bool _closed = true;

  KlineStream({required this.interval, required this.onCandle, this.symbol = 'btcusdt'});

  bool get isOpen => !_closed;

  void start() {
    if (!_closed) return;
    _closed = false;
    _connect();
  }

  void _connect() {
    if (_closed) return;
    final url = '${_hosts[_hostIndex % _hosts.length]}/$symbol@kline_${interval.code}';
    try {
      final channel = WebSocketChannel.connect(Uri.parse(url));
      _channel = channel;
      _subscription = channel.stream.listen(
        (data) {
          _failures = 0;
          try {
            final candle = Kline.fromStream(jsonDecode(data as String));
            if (candle != null) onCandle(candle);
          } catch (_) {}
        },
        onError: (_) => _reconnect(),
        onDone: _reconnect,
        cancelOnError: true,
      );
    } catch (_) {
      _reconnect();
    }
  }

  void _reconnect() {
    if (_closed) return;
    _release();
    _failures++;
    // 두 주소를 번갈아 시도하고, 실패가 이어질수록 간격을 늘린다(최대 30초).
    _hostIndex++;
    final seconds = (_failures * 3).clamp(2, 30);
    _retry = Timer(Duration(seconds: seconds), _connect);
  }

  void _release() {
    _retry?.cancel();
    _retry = null;
    _subscription?.cancel();
    _subscription = null;
    _channel?.sink.close();
    _channel = null;
  }

  void stop() {
    _closed = true;
    _release();
  }
}
