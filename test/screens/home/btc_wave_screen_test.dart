import 'dart:io';

import 'package:coconut_wallet/screens/home/btc_wave_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('숨김 스타일을 </head> 앞에 덧붙인다', () {
    final html = BtcWaveScreen.prepareHtml('<html><head><title>x</title></head><body></body></html>');
    expect(html, contains('<style id="kd-hide">'));
    expect(html.indexOf('kd-hide') < html.indexOf('</head>'), isTrue);
    expect(BtcWaveScreen.prepareHtml('<p>no head</p>'), '<p>no head</p>');
  });

  test('번들한 HTML에 숨길 카드와 남길 카드가 모두 있다', () {
    final html = File(BtcWaveScreen.assetPath).readAsStringSync();
    for (final id in ['btCard', 'labCard', 'tbtCard']) {
      expect(html, contains('id="$id"'), reason: id);
    }
    for (final id in ['timingCard', 'posCard', 'strCard', 'waveCard', 'patCard', 'accCard', 'chatCard', 'setCard']) {
      expect(html, contains('id="$id"'), reason: id);
    }
    // 남길 카드를 숨기는 규칙이 들어 있으면 안 된다.
    for (final id in ['timingCard', 'posCard', 'strCard', 'waveCard', 'patCard', 'accCard', 'chatCard', 'setCard']) {
      expect(BtcWaveScreen.hideStyle, isNot(contains(id)));
    }
    expect(BtcWaveScreen.hideStyle, isNot(contains('.grid')));
  });
}
