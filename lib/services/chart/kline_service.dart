import 'package:coconut_wallet/services/chart/kline.dart';
import 'package:dio/dio.dart';

/// 바이낸스 현물 BTCUSDT 캔들 조회
class KlineService {
  // 바이낸스 시세 전용 주소(Market Data Only URLs). api.binance.com은 미국에서 HTTP 451로 막힌다.
  static const _hosts = ['https://data-api.binance.vision', 'https://api.binance.com'];

  final Dio _dio;

  KlineService({Dio? dio})
    : _dio =
          dio ??
          Dio(BaseOptions(connectTimeout: const Duration(seconds: 6), receiveTimeout: const Duration(seconds: 8)));

  /// 최근 [limit]개 캔들(오래된 것부터, 마지막은 아직 진행 중인 캔들). 모든 주소가 실패하면 예외.
  Future<List<Kline>> fetch(ChartInterval interval, {int limit = 300, String symbol = 'BTCUSDT'}) async {
    Object? lastError;
    for (final host in _hosts) {
      try {
        final response = await _dio.get<List<dynamic>>(
          '$host/api/v3/klines',
          queryParameters: {'symbol': symbol, 'interval': interval.code, 'limit': limit},
        );
        final candles = [for (final row in response.data ?? const []) Kline.fromBinance(row)].nonNulls.toList();
        if (candles.isEmpty) throw const FormatException('empty klines');
        return candles;
      } catch (error) {
        lastError = error;
      }
    }
    throw lastError ?? StateError('kline fetch failed');
  }

  /// 바이낸스 24시간 변동률(%). 지금 시각부터 24시간 전까지 움직이는 구간 기준이다.
  Future<double> fetchChange24h({String symbol = 'BTCUSDT'}) async {
    Object? lastError;
    for (final host in _hosts) {
      try {
        final response = await _dio.get<Map<String, dynamic>>(
          '$host/api/v3/ticker/24hr',
          queryParameters: {'symbol': symbol},
        );
        final percent = double.tryParse('${response.data?['priceChangePercent']}');
        if (percent == null) throw const FormatException('no priceChangePercent');
        return percent;
      } catch (error) {
        lastError = error;
      }
    }
    throw lastError ?? StateError('ticker fetch failed');
  }
}
