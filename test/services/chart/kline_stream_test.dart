import 'package:coconut_wallet/services/chart/kline.dart';
import 'package:flutter_test/flutter_test.dart';

Kline _k(int t, double close) => Kline(time: t, open: 1, high: 2, low: 0.5, close: close, volume: 1);

void main() {
  test('24시간 티커 메시지에서 변동률을 읽는다', () {
    expect(change24hFromStream({'e': '24hrTicker', 'P': '-1.234'}), -1.234);
    expect(change24hFromStream({'e': 'kline', 'P': '1'}), isNull);
    expect(change24hFromStream(null), isNull);
  });

  test('웹소켓 메시지를 캔들로 바꾼다', () {
    final candle = Kline.fromStream({
      'e': 'kline',
      'k': {'t': 1000, 'o': '100', 'h': '110', 'l': '90', 'c': '105.5', 'v': '3'},
    });
    expect(candle!.time, 1000);
    expect(candle.close, 105.5);
    expect(Kline.fromStream({'e': 'x'}), isNull);
    expect(Kline.fromStream('bad'), isNull);
  });

  test('진행 중인 캔들은 바꾸고 새 캔들은 붙이고 지난 캔들은 무시한다', () {
    final base = [_k(1, 10), _k(2, 20)];
    expect(mergeLiveKline(base, _k(2, 25)).map((c) => c.close), [10, 25]);
    expect(mergeLiveKline(base, _k(3, 30)).map((c) => c.time), [1, 2, 3]);
    expect(mergeLiveKline(base, _k(0, 5)), base);
    expect(base.last.close, 20);
    expect(mergeLiveKline([], _k(1, 1)).length, 1);
  });
}
