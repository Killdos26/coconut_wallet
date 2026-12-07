import 'dart:convert';
import 'dart:typed_data';

import 'package:coconut_wallet/utils/binance_trade_import.dart';
import 'package:flutter_test/flutter_test.dart';

const _header = 'Order No,Time,Pair,Side,Price,Executed,Amount,Fee,AOR Conversion Pair,AOR Conversion Rate';

String _csv(List<String> rows) => [_header, ...rows].join('\n');

void main() {
  test('BTC 수수료는 수량에서 빼고 BNB 수수료는 무시한다', () {
    final result = BinanceTradeImport.parseCsv(
      _csv([
        '2,2026-12-05 08:00:00,BTCUSDT,BUY,60000,0.5BTC,30000USDT,0.00025BNB,,',
        '1,2026-12-03 08:00:00,BTCUSDT,BUY,50000,0.5BTC,25000USDT,0.0005BTC,,',
        '0,2026-06-20 16:50:45,ETHUSDT,SELL,1726.53,0.0095ETH,16.402035USDT,0.00002094BNB,,',
      ]),
    );
    expect(result.buyCount, 2);
    expect(result.sellCount, 0);
    expect(result.quantity, closeTo(0.9995, 1e-12));
    expect(result.costBasis, closeTo(55000, 1e-9));
    expect(result.avgPrice, closeTo(55000 / 0.9995, 1e-6));
    expect(result.quoteAsset, 'USDT');
    // 오래된 거래부터: 수수료를 뺀 수량과 낸 금액
    expect(result.trades.length, 2);
    expect(result.trades.first.day, 20261203);
    expect(result.trades.first.isBuy, isTrue);
    expect(result.trades.first.qty, closeTo(0.4995, 1e-12));
    expect(result.trades.first.amount, closeTo(25000, 1e-9));
    expect(result.trades.first.orderNo, '1');
    expect(result.trades.first.time, '2026-12-03 08:00:00');
    expect(result.trades.last.day, 20261205);
    expect(result.trades.last.qty, closeTo(0.5, 1e-12));
  });

  test('매도하면 이동평균 원가로 줄인다', () {
    final result = BinanceTradeImport.parseCsv(
      _csv([
        '3,2026-12-06 08:00:00,BTCUSDT,SELL,70000,0.25BTC,17500USDT,0.0000BNB,,',
        '2,2026-12-05 08:00:00,BTCUSDT,BUY,60000,0.5BTC,30000USDT,0.00025BNB,,',
        '1,2026-12-03 08:00:00,BTCUSDT,BUY,50000,0.5BTC,25000USDT,0.00025BNB,,',
      ]),
    );
    // 매도 전 평단 55,000 → 매도해도 평단은 그대로
    expect(result.avgPrice, closeTo(55000, 1e-6));
    expect(result.quantity, closeTo(0.75, 1e-12));
    expect(result.sellCount, 1);
  });

  test('BTC 매수가 없으면 예외', () {
    expect(
      () => BinanceTradeImport.parseCsv(_csv(['0,2026-06-20 16:50:45,ETHUSDT,SELL,1726.53,0.0095ETH,16.4USDT,0BNB,,'])),
      throwsA(isA<BinanceTradeImportException>()),
    );
  });

  test('필수 컬럼이 없으면 예외', () {
    expect(() => BinanceTradeImport.parseCsv('a,b,c\n1,2,3'), throwsA(isA<BinanceTradeImportException>()));
  });

  test('BOM과 따옴표가 있어도 읽는다', () {
    final text = '\uFEFF"Order No","Time","Pair","Side","Price","Executed","Amount","Fee"\n'
        '"1","2026-12-03 08:00:00","BTCUSDT","BUY","50000","0.5BTC","25000USDT","0.0005BTC"';
    final result = BinanceTradeImport.parseFile(Uint8List.fromList(utf8.encode(text)));
    expect(result.quantity, closeTo(0.4995, 1e-12));
  });
  test('zip 안의 CSV를 푼다', () {
    const zipBase64 =
        'UEsDBBQAAAAIAMN0h13OYMACfQAAALkAAAAjAAAAQmluYW5jZS1TcG90LVRyYWRlLUhpc3RvcnktdGVzdC5jc3ZtzDEKg0AUhOF+T+EBRhmfrAS7rElKI7gWKYP7ii2MsCjk+ME0SSDl/APfNQVNWbfAx1nR32PCEIOiT3FSnJ86basGHOdle6y4qBqBUOq8lJw246EhGxLOt+Nw8nDjDTVJgoV1vkW1j/fFgqRY1zlTfozqv2G/DbE/xt7MC1BLAQIUAxQAAAAIAMN0h13OYMACfQAAALkAAAAjAAAAAAAAAAAAAACAAQAAAABCaW5hbmNlLVNwb3QtVHJhZGUtSGlzdG9yeS10ZXN0LmNzdlBLBQYAAAAAAQABAFEAAAC+AAAAAAA=';
    final result = BinanceTradeImport.parseFile(base64Decode(zipBase64));
    expect(result.buyCount, 2);
    expect(result.quantity, closeTo(0.9995, 1e-12));
  });
}
