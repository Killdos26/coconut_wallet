import 'package:coconut_design_system/coconut_design_system.dart';
import 'package:coconut_wallet/design_system/context/coconut_theme_context_extension.dart';
import 'package:coconut_wallet/localization/strings.g.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// BTC 차트 위젯을 누르면 여는 화면. 번들한 BTC Wave HTML을 웹뷰로 연다.
///
/// 파일 자체는 원본 그대로 두고, 필요한 기능(차트, 백테스트, 신호 연구실, 초단기 타이밍 백테스트,
/// 축적 시나리오, 리포트·대화)만 보이도록 불러올 때 숨김 스타일을 덧붙인다.
class BtcWaveScreen extends StatefulWidget {
  static const routeName = '/btc-wave';
  static const assetPath = 'assets/btc_wave/btc_wave.html';

  /// 웹뷰 안의 저장소(localStorage)가 앱을 다시 열어도 유지되도록 고정한 가상 주소
  static const baseUrl = 'https://btcwave.local/';

  /// 화면에서 숨길 카드: 초단기 타이밍, 포지션·일지, 시장 구조, 파동 후보·패턴·지표 해석
  static const hideStyle =
      '<style id="kd-hide">#timingCard,#posCard,#strCard,.grid{display:none !important}</style>';

  const BtcWaveScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      CupertinoPageRoute<void>(settings: const RouteSettings(name: routeName), builder: (_) => const BtcWaveScreen()),
    );
  }

  /// HTML 원문의 </head> 앞에 숨김 스타일을 덧붙인다. </head>가 없으면 원문 그대로 돌려준다.
  static String prepareHtml(String html) {
    final index = html.indexOf('</head>');
    if (index < 0) return html;
    return '${html.substring(0, index)}$hideStyle${html.substring(index)}';
  }

  @override
  State<BtcWaveScreen> createState() => _BtcWaveScreenState();
}

class _BtcWaveScreenState extends State<BtcWaveScreen> {
  WebViewController? _controller;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final html = BtcWaveScreen.prepareHtml(await rootBundle.loadString(BtcWaveScreen.assetPath));
      final controller =
          WebViewController()
            ..setJavaScriptMode(JavaScriptMode.unrestricted)
            ..setBackgroundColor(Colors.transparent)
            ..setNavigationDelegate(
              NavigationDelegate(
                onPageFinished: (_) {
                  if (mounted) setState(() => _loading = false);
                },
                onWebResourceError: (error) {
                  // 화면 안의 다른 요청(이미지 등) 실패는 무시하고, 문서 자체를 못 불러온 경우만 알린다.
                  if (error.isForMainFrame ?? false) {
                    if (mounted) setState(() => _failed = true);
                  }
                },
                onNavigationRequest: (request) {
                  final uri = Uri.tryParse(request.url);
                  // 같은 문서 안 이동은 허용하고, 바깥 링크는 브라우저로 연다.
                  if (uri == null || !uri.scheme.startsWith('http') || request.url.startsWith(BtcWaveScreen.baseUrl)) {
                    return NavigationDecision.navigate;
                  }
                  launchUrl(uri, mode: LaunchMode.externalApplication);
                  return NavigationDecision.prevent;
                },
              ),
            )
            ..loadHtmlString(html, baseUrl: BtcWaveScreen.baseUrl);
      if (!mounted) return;
      setState(() => _controller = controller);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.coconutColors;
    final controller = _controller;
    return Scaffold(
      backgroundColor: colors.homeBackground,
      appBar: CoconutAppBar.build(context: context, backgroundColor: colors.homeBackground, title: 'BTC Wave'),
      body: SafeArea(
        child:
            _failed
                ? Center(
                  child: Text(
                    t.home_widgets.btc_chart_error,
                    style: CoconutTypography.body3_12.copyWith(color: colors.tertiaryText),
                  ),
                )
                : Stack(
                  children: [
                    if (controller != null) WebViewWidget(key: const Key('btc-wave-webview'), controller: controller),
                    if (_loading) const Center(child: CircularProgressIndicator()),
                  ],
                ),
      ),
    );
  }
}
