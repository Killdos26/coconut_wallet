import 'dart:convert';
import 'dart:io' show ZLibCodec;
import 'dart:typed_data';

import 'package:coconut_wallet/model/home/home_widget_settings.dart' show TradeRecord;

/// 바이낸스 거래내역 파일을 읽지 못했을 때. [message]는 사용자에게 보여 줄 수 있는 문장이 아니라 원인 구분용이다.
enum BinanceTradeImportError { unsupportedFile, missingColumns, noBtcBuys }

class BinanceTradeImportException implements Exception {
  final BinanceTradeImportError error;

  const BinanceTradeImportException(this.error);

  @override
  String toString() => 'BinanceTradeImportException($error)';
}

/// 현물 체결 내역(Spot Trade History)으로 계산한 BTC 평단
class BinanceTradeImportResult {
  /// 평단(견적 자산 1단위 기준). USDT 마켓이면 USDT/BTC
  final double avgPrice;

  /// 수수료를 뺀 보유 수량(BTC)
  final double quantity;

  /// 보유 수량에 해당하는 매수 원가
  final double costBasis;
  final int buyCount;
  final int sellCount;

  /// 견적 자산. 여러 개면 '/'로 잇는다. (예: USDT, USDT/USDC)
  final String quoteAsset;

  /// 거래 내역(오래된 것부터). 차트가 날짜별 수량·원금·평단을 다시 계산하는 데 쓴다.
  final List<TradeRecord> trades;

  const BinanceTradeImportResult({
    required this.avgPrice,
    required this.quantity,
    required this.costBasis,
    required this.buyCount,
    required this.sellCount,
    required this.quoteAsset,
    this.trades = const [],
  });
}

/// 바이낸스 현물 체결 내역(CSV 또는 그 CSV가 든 zip)에서 BTC 평단을 계산한다.
///
/// - BTC/달러 스테이블 마켓(BTCUSDT 등)의 체결만 쓴다. 다른 코인은 무시한다.
/// - 매수: 수량(Executed)에서 BTC로 낸 수수료를 빼고, 지불액(Amount)을 원가에 더한다.
///   견적 자산으로 낸 수수료는 원가에 더하고, BNB 등 다른 자산 수수료는 무시한다.
/// - 매도: 이동평균 원가로 보유 수량과 원가를 함께 줄인다.
class BinanceTradeImport {
  static const _quoteAssets = {'USDT', 'USDC', 'FDUSD', 'BUSD', 'TUSD', 'USD'};

  /// 파일 바이트(zip이면 안의 첫 CSV)를 읽어 평단을 계산한다.
  static BinanceTradeImportResult parseFile(Uint8List bytes) => parseCsv(extractCsvText(bytes));

  static String extractCsvText(Uint8List bytes) {
    var data = bytes;
    if (data.length > 4 && data[0] == 0x50 && data[1] == 0x4B) {
      final csv = _firstCsvFromZip(data);
      if (csv == null) throw const BinanceTradeImportException(BinanceTradeImportError.unsupportedFile);
      data = csv;
    }
    // xlsx도 zip(PK)으로 시작하지만 CSV 엔트리가 없어 위에서 걸러진다.
    var text = utf8.decode(data, allowMalformed: true);
    if (text.startsWith('﻿')) text = text.substring(1);
    return text;
  }

  static BinanceTradeImportResult parseCsv(String csv) {
    final lines = const LineSplitter().convert(csv).where((line) => line.trim().isNotEmpty).toList();
    if (lines.isEmpty) throw const BinanceTradeImportException(BinanceTradeImportError.unsupportedFile);

    final header = _splitCsvLine(lines.first).map((e) => e.trim().toLowerCase()).toList();
    int col(String name) => header.indexOf(name);
    final orderCol = col('order no');
    final timeCol = col('time');
    final pairCol = col('pair');
    final sideCol = col('side');
    final executedCol = col('executed');
    final amountCol = col('amount');
    final feeCol = col('fee');
    if ([timeCol, pairCol, sideCol, executedCol, amountCol].any((index) => index < 0)) {
      throw const BinanceTradeImportException(BinanceTradeImportError.missingColumns);
    }

    final trades = <_Trade>[];
    for (var i = 1; i < lines.length; i++) {
      final cells = _splitCsvLine(lines[i]);
      String cell(int index) => index >= 0 && index < cells.length ? cells[index].trim() : '';
      final pair = cell(pairCol).toUpperCase();
      if (!pair.startsWith('BTC')) continue;
      final quote = pair.substring(3);
      if (!_quoteAssets.contains(quote)) continue;
      final side = cell(sideCol).toUpperCase();
      if (side != 'BUY' && side != 'SELL') continue;
      final executed = _parseAmount(cell(executedCol));
      final amount = _parseAmount(cell(amountCol));
      if (executed == null || amount == null || executed.value <= 0) continue;
      final fee = feeCol >= 0 ? _parseAmount(cell(feeCol)) : null;
      trades.add(
        _Trade(
          order: i,
          orderNo: cell(orderCol),
          time: cell(timeCol),
          isBuy: side == 'BUY',
          quote: quote,
          executed: executed.value,
          amount: amount.value,
          feeValue: fee?.value ?? 0,
          feeAsset: fee?.asset ?? '',
        ),
      );
    }

    // 파일은 최신순이라 오래된 것부터 처리한다. 같은 시각이면 파일 순서의 반대(= 실제 체결 순서).
    trades.sort((a, b) {
      final byTime = a.time.compareTo(b.time);
      return byTime != 0 ? byTime : b.order.compareTo(a.order);
    });

    var quantity = 0.0;
    var cost = 0.0;
    var buyCount = 0;
    var sellCount = 0;
    final quotes = <String>{};
    final records = <TradeRecord>[];
    for (final trade in trades) {
      quotes.add(trade.quote);
      if (trade.isBuy) {
        buyCount++;
        quantity += trade.executed - (trade.feeAsset == 'BTC' ? trade.feeValue : 0);
        cost += trade.amount + (trade.feeAsset == trade.quote ? trade.feeValue : 0);
      } else {
        sellCount++;
        final sold = trade.executed + (trade.feeAsset == 'BTC' ? trade.feeValue : 0);
        if (quantity > 0) {
          final average = cost / quantity;
          cost -= average * sold;
        }
        quantity -= sold;
        if (quantity <= 1e-12) {
          quantity = 0;
          cost = 0;
        }
      }
      final day = _dayKey(trade.time);
      if (day != null) {
        records.add(
          trade.isBuy
              ? TradeRecord(
                day: day,
                isBuy: true,
                qty: trade.executed - (trade.feeAsset == 'BTC' ? trade.feeValue : 0),
                amount: trade.amount + (trade.feeAsset == trade.quote ? trade.feeValue : 0),
                orderNo: trade.orderNo,
                time: trade.time,
              )
              : TradeRecord(
                day: day,
                isBuy: false,
                qty: trade.executed + (trade.feeAsset == 'BTC' ? trade.feeValue : 0),
                amount: trade.amount,
                orderNo: trade.orderNo,
                time: trade.time,
              ),
        );
      }
    }

    if (buyCount == 0 || quantity <= 0) {
      throw const BinanceTradeImportException(BinanceTradeImportError.noBtcBuys);
    }
    return BinanceTradeImportResult(
      avgPrice: cost / quantity,
      quantity: quantity,
      costBasis: cost,
      buyCount: buyCount,
      sellCount: sellCount,
      quoteAsset: (quotes.toList()..sort()).join('/'),
      trades: records,
    );
  }

  /// '2026-12-05 08:08:58' → 20261205
  static int? _dayKey(String time) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(time.trim());
    if (match == null) return null;
    return int.parse(match.group(1)!) * 10000 + int.parse(match.group(2)!) * 100 + int.parse(match.group(3)!);
  }

  /// '0.30174BTC' → (0.30174, 'BTC')
  static ({double value, String asset})? _parseAmount(String text) {
    final match = RegExp(r'^([0-9]+(?:\.[0-9]+)?)\s*([A-Za-z]*)$').firstMatch(text.replaceAll(',', '').trim());
    if (match == null) return null;
    return (value: double.parse(match.group(1)!), asset: match.group(2)!.toUpperCase());
  }

  static List<String> _splitCsvLine(String line) {
    final cells = <String>[];
    final buffer = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final char = line[i];
      if (inQuotes) {
        if (char == '"') {
          if (i + 1 < line.length && line[i + 1] == '"') {
            buffer.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          buffer.write(char);
        }
      } else if (char == '"') {
        inQuotes = true;
      } else if (char == ',') {
        cells.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    cells.add(buffer.toString());
    return cells;
  }

  /// zip의 중앙 디렉터리를 읽어 첫 번째 .csv 항목을 푼다. (zip64, 암호화 zip은 지원하지 않는다)
  static Uint8List? _firstCsvFromZip(Uint8List data) {
    if (data.length < 22) return null;
    final view = ByteData.sublistView(data);
    var eocd = -1;
    for (var i = data.length - 22; i >= 0 && i >= data.length - 22 - 0xFFFF; i--) {
      if (view.getUint32(i, Endian.little) == 0x06054b50) {
        eocd = i;
        break;
      }
    }
    if (eocd < 0) return null;
    final entryCount = view.getUint16(eocd + 10, Endian.little);
    var offset = view.getUint32(eocd + 16, Endian.little);
    for (var n = 0; n < entryCount; n++) {
      if (offset + 46 > data.length || view.getUint32(offset, Endian.little) != 0x02014b50) return null;
      final method = view.getUint16(offset + 10, Endian.little);
      final compressedSize = view.getUint32(offset + 20, Endian.little);
      final nameLength = view.getUint16(offset + 28, Endian.little);
      final extraLength = view.getUint16(offset + 30, Endian.little);
      final commentLength = view.getUint16(offset + 32, Endian.little);
      final localOffset = view.getUint32(offset + 42, Endian.little);
      final name = utf8.decode(data.sublist(offset + 46, offset + 46 + nameLength), allowMalformed: true);
      offset += 46 + nameLength + extraLength + commentLength;
      if (!name.toLowerCase().endsWith('.csv')) continue;

      if (localOffset + 30 > data.length) return null;
      final localNameLength = view.getUint16(localOffset + 26, Endian.little);
      final localExtraLength = view.getUint16(localOffset + 28, Endian.little);
      final start = localOffset + 30 + localNameLength + localExtraLength;
      if (start + compressedSize > data.length) return null;
      final compressed = data.sublist(start, start + compressedSize);
      if (method == 0) return Uint8List.fromList(compressed);
      if (method == 8) return Uint8List.fromList(ZLibCodec(raw: true).decode(compressed));
      return null;
    }
    return null;
  }
}

class _Trade {
  final int order;
  final String orderNo;
  final String time;
  final bool isBuy;
  final String quote;
  final double executed;
  final double amount;
  final double feeValue;
  final String feeAsset;

  const _Trade({
    required this.order,
    required this.orderNo,
    required this.time,
    required this.isBuy,
    required this.quote,
    required this.executed,
    required this.amount,
    required this.feeValue,
    required this.feeAsset,
  });
}
