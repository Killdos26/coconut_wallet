import 'package:coconut_design_system/coconut_design_system.dart'
    show CoconutLayout, CoconutSwitch, CoconutTypography, Sizes;
import 'package:coconut_wallet/config/number_format_config.dart';
import 'package:coconut_wallet/design_system/context/coconut_theme_context_extension.dart';
import 'package:coconut_wallet/extensions/int_extensions.dart';
import 'package:coconut_wallet/localization/strings.g.dart';
import 'package:coconut_wallet/model/home/home_item.dart';
import 'package:coconut_wallet/model/home/home_item_definition.dart';
import 'package:coconut_wallet/model/home/home_widget_settings.dart';
import 'package:coconut_wallet/model/wallet/wallet_item_base.dart';
import 'package:coconut_wallet/providers/preferences/preference_provider.dart';
import 'package:coconut_wallet/providers/view_model/home/widget_configure_view_model.dart';
import 'package:coconut_wallet/repository/shared_preference/shared_prefs_repository.dart';
import 'package:coconut_wallet/ui/coconut/coconut_text_field.dart';
import 'package:coconut_wallet/utils/balance_format_util.dart';
import 'package:coconut_wallet/services/chart/kline.dart';
import 'package:coconut_wallet/services/home/trade_ledger.dart';
import 'package:coconut_wallet/utils/binance_trade_import.dart';
import 'package:coconut_wallet/utils/numeric_input_formatters.dart';
import 'package:coconut_wallet/widgets/common/buttons/single_button.dart';
import 'package:coconut_wallet/widgets/common/overlays/common_bottom_sheets.dart';
import 'package:coconut_wallet/widgets/features/home/configure/home_configure_parts.dart';
import 'package:coconut_wallet/widgets/features/home/widgets/home_widget_parts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// 위젯 설정 시트.
/// 저장하면 [HomeWidgetSettings]를 돌려주고, [initial]이 null이면 새로 추가하는 위젯이다.
/// 호들 인사이트처럼 위젯이 아닌 화면의 설정에도 쓴다([title], [description]).
class WidgetConfigureSheet extends StatefulWidget {
  final String heading;
  final HomeWidgetSettingsSpec spec;
  final List<WalletItemBase> wallets;
  final HomeWidgetSettings? initial;
  final String? title;
  final String? description;
  final TextStyle? headingStyle;
  final TextStyle? descriptionStyle;

  /// 지금 크기(이미 홈에 있는 위젯).
  /// 새로 추가하면 null이고 [HomeWidgetSettingsSpec.sizes]의 첫 크기가 기본이다.
  final HomeSpan? initialSpan;

  /// 크기를 고르는 위젯의 미리보기.
  /// 시트는 홈 위젯 데이터에 닿지 않으므로 여는 쪽이 만든다.
  final Widget Function(HomeSpan span)? previewBuilder;
  final bool compactFakeBalance;

  /// 지갑 목록 위 '지갑' 제목. 시트 제목이 이미 지갑 선택이면 숨긴다.
  final bool showWalletsTitle;

  const WidgetConfigureSheet({
    super.key,
    required this.heading,
    required this.spec,
    required this.wallets,
    this.initial,
    this.title,
    this.description,
    this.headingStyle,
    this.descriptionStyle,
    this.initialSpan,
    this.previewBuilder,
    this.compactFakeBalance = false,
    this.showWalletsTitle = true,
  });

  static Future<HomeWidgetSettings?> open(
    BuildContext context, {
    required HomeItemDefinition definition,
    required List<WalletItemBase> wallets,
    HomeWidgetSettings? initial,
    HomeSpan? initialSpan,
    Widget Function(HomeSpan span)? previewBuilder,
    bool compactFakeBalance = false,
  }) => openSettings(
    context,
    heading: definition.displayName(),
    spec: definition.settings,
    wallets: wallets,
    initial: initial,
    initialSpan: initialSpan,
    previewBuilder: previewBuilder,
    compactFakeBalance: compactFakeBalance,
  );

  static Future<HomeWidgetSettings?> openSettings(
    BuildContext context, {
    required String heading,
    required HomeWidgetSettingsSpec spec,
    required List<WalletItemBase> wallets,
    HomeWidgetSettings? initial,
    String? title,
    String? description,
    TextStyle? headingStyle,
    TextStyle? descriptionStyle,
    HomeSpan? initialSpan,
    Widget Function(HomeSpan span)? previewBuilder,
    bool compactFakeBalance = false,
    bool showWalletsTitle = true,
  }) {
    return CommonBottomSheets.showBottomSheet_100<HomeWidgetSettings>(
      context: context,
      screenName: '/widget-configure-sheet',
      isDismissible: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      child: WidgetConfigureSheet(
        heading: heading,
        spec: spec,
        wallets: wallets,
        initial: initial,
        title: title,
        description: description,
        headingStyle: headingStyle,
        descriptionStyle: descriptionStyle,
        initialSpan: initialSpan,
        previewBuilder: previewBuilder,
        compactFakeBalance: compactFakeBalance,
        showWalletsTitle: showWalletsTitle,
      ),
    );
  }

  @override
  State<WidgetConfigureSheet> createState() => _WidgetConfigureSheetState();
}

class _WidgetConfigureSheetState extends State<WidgetConfigureSheet> {
  late final WidgetConfigureViewModel _viewModel = WidgetConfigureViewModel(
    spec: widget.spec,
    wallets: widget.wallets,
    preferenceProvider: context.read<PreferenceProvider>(),
    initial: widget.initial,
    initialSpan: widget.initialSpan,
    targetOf: widget.spec.goals ? SharedPrefsRepository().getWalletTargetSats : null,
    saveTarget: widget.spec.goals ? SharedPrefsRepository().updateWalletTarget : null,
  );
  final TextEditingController _fakeBalanceController = TextEditingController();
  late final TextEditingController _avgPriceController = _createAvgPriceController();
  final FocusNode _avgPriceFocusNode = FocusNode();
  String? _importMessage;
  bool _importFailed = false;
  final Map<int, TextEditingController> _targetControllers = {};
  final Map<int, FocusNode> _targetFocusNodes = {};
  final Map<int, GlobalKey> _targetFieldKeys = {};

  TextEditingController _createAvgPriceController() {
    final saved = _viewModel.avgPrice;
    final controller = TextEditingController(text: saved == null ? '' : saved.toThousandsSeparatedString());
    controller.addListener(() {
      final text = normalizeNumTextForNumParsing(controller.text);
      _viewModel.setAvgPrice(text.isEmpty ? null : int.tryParse(text));
    });
    return controller;
  }

  /// 바이낸스 현물 체결 내역(CSV 또는 zip)을 골라 평단을 계산해 입력란에 채운다.
  Future<void> _importBinanceTrades() async {
    FocusScope.of(context).unfocus();
    String message;
    var failed = false;
    try {
      final picked = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
      if (picked == null || picked.files.isEmpty) return;
      final bytes = picked.files.single.bytes;
      if (bytes == null) throw const BinanceTradeImportException(BinanceTradeImportError.unsupportedFile);
      final result = BinanceTradeImport.parseFile(bytes);
      // 이미 가져온 거래가 있으면 합친다. 평단 입력란을 바꾸면 거래가 지워지므로 먼저 합쳐 둔다.
      final before = _viewModel.trades ?? const <TradeRecord>[];
      final merged = TradeLedger.merge(before, result.trades);
      final summary = TradeLedger.summarize(merged);
      if (summary == null || summary.quantity <= 0) {
        throw const BinanceTradeImportException(BinanceTradeImportError.noBtcBuys);
      }
      _avgPriceController.text = summary.avgPrice.round().toThousandsSeparatedString();
      _viewModel.setTrades(merged);
      message = t.home_edit.avg_price_import_result(
        added: merged.length - (before.isNotEmpty && merged.length >= before.length ? before.length : 0),
        total: merged.length,
        btc: summary.quantity.toStringAsFixed(8),
        price: summary.avgPrice.round().toThousandsSeparatedString(),
        quote: result.quoteAsset,
      );
    } on BinanceTradeImportException catch (e) {
      failed = true;
      message = switch (e.error) {
        BinanceTradeImportError.noBtcBuys => t.home_edit.avg_price_import_no_trades,
        _ => t.home_edit.avg_price_import_unsupported,
      };
    } catch (_) {
      failed = true;
      message = t.home_edit.avg_price_import_unsupported;
    }
    if (!mounted) return;
    setState(() {
      _importMessage = message;
      _importFailed = failed;
    });
  }

  TextEditingController _targetController(int walletId) => _targetControllers.putIfAbsent(walletId, () {
    final saved = _viewModel.targetOf(walletId);
    final controller = TextEditingController(
      text: saved == null ? '' : BalanceFormatUtil.formatSatoshiToBtcInputText(saved),
    );
    controller.addListener(() {
      final text = normalizeNumTextForNumParsing(controller.text);
      _viewModel.setTarget(walletId, text.isEmpty ? null : UnitUtil.convertBitcoinStringToSatoshi(text));
    });
    return controller;
  });

  FocusNode _targetFocusNode(int walletId) => _targetFocusNodes.putIfAbsent(walletId, () {
    final focusNode = FocusNode();
    focusNode.addListener(() {
      if (focusNode.hasFocus) _scrollTargetIntoView(walletId);
    });
    return focusNode;
  });

  GlobalKey _targetFieldKey(int walletId) => _targetFieldKeys.putIfAbsent(walletId, GlobalKey.new);

  final FocusNode _fakeBalanceFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  double? _lastKeyboardInset;

  @override
  void initState() {
    super.initState();
    final saved = _viewModel.fakeBalance;
    if (saved != null) _fakeBalanceController.text = BalanceFormatUtil.formatSatoshiToBtcInputText(saved);
    _fakeBalanceController.addListener(() {
      final text = normalizeNumTextForNumParsing(_fakeBalanceController.text);
      _viewModel.setFakeBalance(text.isEmpty ? null : UnitUtil.convertBitcoinStringToSatoshi(text));
    });
    _fakeBalanceFocusNode.addListener(_scrollToFakeBalanceOnFocus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    if (_lastKeyboardInset != keyboardInset) {
      _lastKeyboardInset = keyboardInset;
      if (keyboardInset > 0) _scrollFocusedInputIntoView();
    }
  }

  void _scrollFocusedInputIntoView() {
    for (final entry in _targetFocusNodes.entries) {
      if (entry.value.hasFocus) {
        _scrollTargetIntoView(entry.key);
        return;
      }
    }
    _scrollToFakeBalanceOnFocus();
  }

  void _scrollTargetIntoView(int walletId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !(_targetFocusNodes[walletId]?.hasFocus ?? false)) return;
      final fieldContext = _targetFieldKeys[walletId]?.currentContext;
      if (fieldContext == null) return;
      Scrollable.ensureVisible(
        fieldContext,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        alignment: 0.35,
      );
    });
  }

  void _scrollToFakeBalanceOnFocus() {
    if (!_fakeBalanceFocusNode.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_fakeBalanceFocusNode.hasFocus || !_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  @override
  void dispose() {
    _fakeBalanceController.dispose();
    _avgPriceController.dispose();
    _avgPriceFocusNode.dispose();
    _fakeBalanceFocusNode.dispose();
    _scrollController.dispose();
    for (final controller in _targetControllers.values) {
      controller.dispose();
    }
    for (final focusNode in _targetFocusNodes.values) {
      focusNode.dispose();
    }
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    await _viewModel.commitFakeBalance();
    await _viewModel.commitTargets();
    if (!mounted) return;
    Navigator.pop(context, _viewModel.settings);
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<WidgetConfigureViewModel>.value(
      value: _viewModel,
      child: Consumer<WidgetConfigureViewModel>(
        builder: (context, viewModel, _) {
          final spec = viewModel.spec;
          return HomeConfigureSheetLayout(
            scrollController: _scrollController,
            showIntro: !widget.compactFakeBalance,
            title: widget.title ?? t.home_edit.configure_widget,
            heading: widget.heading,
            description:
                widget.description ??
                (viewModel.isNew
                    ? t.home_edit.configure_widget_description_add
                    : t.home_edit.configure_widget_description_edit),
            introHeadingStyle: widget.headingStyle,
            introDescriptionStyle: widget.descriptionStyle,
            buttonText: viewModel.isNew ? t.home_edit.add_to_home : t.home_edit.save_changes,
            buttonKey: const Key('widget-configure-submit'),
            isButtonActive: viewModel.canSubmit,
            onSubmit: _submit,
            children: [
              if (spec.sizes.isNotEmpty) ..._buildSizes(viewModel),
              if (spec.wallets) ..._buildWallets(viewModel),
              if (spec.currencies != HomeWidgetCurrencyMode.none) ..._buildCurrencies(viewModel),
              if (spec.period) ..._buildPeriods(viewModel),
              if (spec.goals) ..._buildGoals(viewModel),
              if (spec.chart) ..._buildChartOptions(viewModel),
              if (spec.avgPrice) ..._buildAvgPrice(viewModel),
              if (spec.fakeBalance) ..._buildFakeBalance(viewModel),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildSizes(WidgetConfigureViewModel viewModel) {
    final sizes = viewModel.spec.sizes;
    final selected = viewModel.span ?? sizes.first;
    final preview = widget.previewBuilder;
    return [
      HomeConfigureSectionTitle(t.home_edit.size),
      for (final (index, span) in sizes.indexed)
        HomeConfigureCheckRow(
          key: ValueKey('widget-configure-size-${span.toJson()}'),
          label: '${span.width}×${span.height}',
          checked: span == selected,
          showDivider: index < sizes.length - 1,
          onTap: () => viewModel.selectSpan(span),
        ),
      if (preview != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: LayoutBuilder(
            builder: (context, constraints) {
              const gap = 12.0;
              final cell = (constraints.maxWidth - gap * 3) / 4;
              final height = cell * 2 + gap;
              final width = selected.width >= 4 ? constraints.maxWidth : height;
              return Center(
                child: SizedBox(
                  key: ValueKey('widget-configure-preview-${selected.toJson()}'),
                  width: width,
                  height: height,
                  child: IgnorePointer(child: preview(selected)),
                ),
              );
            },
          ),
        ),
    ];
  }

  List<Widget> _buildWallets(WidgetConfigureViewModel viewModel) => [
    if (widget.showWalletsTitle) HomeConfigureSectionTitle(t.home_edit.wallets),
    HomeConfigureCheckRow(
      key: const Key('widget-configure-all-wallets'),
      label: t.home_edit.all_wallets,
      checked: viewModel.allWallets,
      showDivider: viewModel.wallets.isNotEmpty,
      onTap: viewModel.selectAllWallets,
    ),
    for (final (index, wallet) in viewModel.wallets.indexed)
      HomeConfigureCheckRow(
        key: ValueKey('widget-configure-wallet-${wallet.id}'),
        label: wallet.name,
        checked: viewModel.isWalletSelected(wallet.id),
        showDivider: index < viewModel.wallets.length - 1,
        onTap: () => viewModel.toggleWallet(wallet.id),
      ),
  ];

  List<Widget> _buildCurrencies(WidgetConfigureViewModel viewModel) => [
    HomeConfigureSectionTitle(t.home_edit.currencies),
    if (viewModel.spec.currencies == HomeWidgetCurrencyMode.multiple &&
        viewModel.spec.maxCurrencies < viewModel.fiatOptions.length)
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
        child: Text(
          t.home_edit.currencies_limit(count: viewModel.spec.maxCurrencies),
          style: CoconutTypography.body3_12.copyWith(color: context.coconutColors.secondaryText),
        ),
      ),
    for (final (index, fiat) in viewModel.fiatOptions.indexed)
      HomeConfigureCheckRow(
        key: ValueKey('widget-configure-fiat-${fiat.code}'),
        label: fiat.code,
        note: fiat == viewModel.widgetDefaultFiat ? t.home_edit.currency_default : null,
        checked: viewModel.isFiatSelected(fiat),
        enabled: viewModel.canSelectFiat(fiat),
        showDivider: index < viewModel.fiatOptions.length - 1,
        onTap: () => viewModel.toggleFiat(fiat),
      ),
  ];

  List<Widget> _buildPeriods(WidgetConfigureViewModel viewModel) => [
    HomeConfigureSectionTitle(t.home_edit.period),
    for (final (index, period) in viewModel.spec.periods.indexed)
      HomeConfigureCheckRow(
        key: ValueKey('widget-configure-period-${period.name}'),
        label: homePeriodLabel(period),
        checked: viewModel.period == period,
        showDivider: index < viewModel.spec.periods.length - 1,
        onTap: () => viewModel.selectPeriod(period),
      ),
  ];

  List<Widget> _buildChartOptions(WidgetConfigureViewModel viewModel) => [
    HomeConfigureSectionTitle(t.home_edit.chart_interval),
    for (final (index, interval) in ChartInterval.values.indexed)
      HomeConfigureCheckRow(
        key: ValueKey('widget-configure-chart-interval-${interval.code}'),
        label: t.home_edit.chart_interval_label(code: interval.code),
        checked: viewModel.chartInterval == interval,
        showDivider: index < ChartInterval.values.length - 1,
        onTap: () => viewModel.selectChartInterval(interval),
      ),
    HomeConfigureSectionTitle(t.home_edit.chart_indicators),
    for (final (index, indicator) in ChartIndicator.values.indexed)
      HomeConfigureCheckRow(
        key: ValueKey('widget-configure-chart-indicator-${indicator.code}'),
        label: switch (indicator) {
          ChartIndicator.ma => t.home_edit.chart_indicator_ma,
          ChartIndicator.ichimoku => t.home_edit.chart_indicator_ichimoku,
          ChartIndicator.bollinger => t.home_edit.chart_indicator_bollinger,
        },
        checked: viewModel.isChartIndicatorOn(indicator),
        showDivider: index < ChartIndicator.values.length - 1,
        onTap: () => viewModel.toggleChartIndicator(indicator),
      ),
  ];

  List<Widget> _buildGoals(WidgetConfigureViewModel viewModel) {
    final colors = context.coconutColors;
    return [
      HomeConfigureSectionTitle(t.home_edit.wallet_goals, bottomPadding: Sizes.size4),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Text(
          t.home_edit.wallet_goals_description,
          style: CoconutTypography.body3_12.copyWith(color: colors.secondaryText),
        ),
      ),
      for (final wallet in viewModel.wallets)
        Padding(
          key: ValueKey('widget-configure-goal-${wallet.id}'),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(wallet.name, style: CoconutTypography.body2_14_Bold.copyWith(color: colors.primaryText)),
              CoconutLayout.spacing_200h,
              KeyedSubtree(
                key: _targetFieldKey(wallet.id),
                child: CoconutTextField(
                  key: ValueKey('widget-configure-goal-input-${wallet.id}'),
                  textInputType: const TextInputType.numberWithOptions(decimal: true),
                  textInputFormatter: const [BtcAmountInputFormatter()],
                  placeholderText: t.home_edit.wallet_goal_placeholder,
                  isLengthVisible: false,
                  controller: _targetController(wallet.id),
                  focusNode: _targetFocusNode(wallet.id),
                  onChanged: (text) {},
                  backgroundColor: colors.inputSurface,
                  maxLength: 19,
                  suffix: Text(t.btc, style: CoconutTypography.body2_14_Bold.copyWith(color: colors.primaryText)),
                  errorText:
                      viewModel.targetExceedsSupply(wallet.id)
                          ? '  ${t.wallet_home_screen.edit.fake_balance.fake_balance_input_exceeds_error}'
                          : '',
                  isError: viewModel.targetExceedsSupply(wallet.id),
                  maxLines: 1,
                  clearButtonVisibility: CoconutTextFieldClearButtonVisibility.whenNotEmpty,
                  onClear: _targetController(wallet.id).clear,
                ),
              ),
            ],
          ),
        ),
    ];
  }

  List<Widget> _buildAvgPrice(WidgetConfigureViewModel viewModel) {
    final colors = context.coconutColors;
    final fiat = viewModel.avgPriceFiat;
    return [
      HomeConfigureSectionTitle(t.home_edit.avg_price, bottomPadding: Sizes.size4),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Text(
          t.home_edit.avg_price_description(fiat: fiat.code),
          style: CoconutTypography.body3_12.copyWith(color: colors.secondaryText),
        ),
      ),
      Padding(
        key: const ValueKey('widget-configure-avg-price'),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        child: CoconutTextField(
          key: const ValueKey('widget-configure-avg-price-input'),
          textInputType: const TextInputType.numberWithOptions(decimal: false),
          textInputFormatter: const [FiatAmountInputFormatter(decimalPlaces: 0)],
          placeholderText: t.home_edit.avg_price_placeholder,
          isLengthVisible: false,
          controller: _avgPriceController,
          focusNode: _avgPriceFocusNode,
          onChanged: (text) {},
          backgroundColor: colors.inputSurface,
          maxLength: 15,
          suffix: Text(fiat.code, style: CoconutTypography.body2_14_Bold.copyWith(color: colors.primaryText)),
          maxLines: 1,
          clearButtonVisibility: CoconutTextFieldClearButtonVisibility.whenNotEmpty,
          onClear: _avgPriceController.clear,
        ),
      ),
      SingleButton(
        key: const Key('widget-configure-avg-price-import'),
        title: t.home_edit.avg_price_import,
        customPadding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
        backgroundColor: Colors.transparent,
        onPressed: _importBinanceTrades,
      ),
      // 버튼 안의 부제는 글자가 너무 작아져서 설명은 따로 보여 준다.
      Padding(
        key: const Key('widget-configure-avg-price-import-description'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Text(
          t.home_edit.avg_price_import_description,
          style: CoconutTypography.body3_12.copyWith(color: colors.secondaryText),
        ),
      ),
      if (viewModel.trades case final trades? when trades.isNotEmpty) ..._buildTradeStatus(viewModel, trades),
      if (_importMessage != null)
        Padding(
          key: const Key('widget-configure-avg-price-import-message'),
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            _importMessage!,
            style: CoconutTypography.body3_12.copyWith(
              color: _importFailed ? colors.priceDownText : colors.secondaryText,
            ),
          ),
        ),
    ];
  }

  /// 저장된 거래 현황과 지우기 버튼
  List<Widget> _buildTradeStatus(WidgetConfigureViewModel viewModel, List<TradeRecord> trades) {
    final colors = context.coconutColors;
    String date(int day) =>
        '${day ~/ 10000}-${((day ~/ 100) % 100).toString().padLeft(2, '0')}-${(day % 100).toString().padLeft(2, '0')}';
    return [
      Padding(
        key: const Key('widget-configure-avg-price-trade-status'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
        child: Text(
          t.home_edit.avg_price_trades_status(count: trades.length, from: date(trades.first.day), to: date(trades.last.day)),
          style: CoconutTypography.body3_12.copyWith(color: colors.secondaryText),
        ),
      ),
      SingleButton(
        key: const Key('widget-configure-avg-price-trades-clear'),
        title: t.home_edit.avg_price_trades_clear,
        customPadding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
        backgroundColor: Colors.transparent,
        onPressed: () {
          FocusScope.of(context).unfocus();
          // 입력란을 비우면 평단과 거래 내역이 함께 지워진다.
          _avgPriceController.clear();
          viewModel.setTrades(null);
          setState(() {
            _importMessage = t.home_edit.avg_price_trades_cleared;
            _importFailed = false;
          });
        },
      ),
    ];
  }

  List<Widget> _buildFakeBalance(WidgetConfigureViewModel viewModel) {
    final colors = context.coconutColors;
    return [
      if (!widget.compactFakeBalance) HomeConfigureSectionTitle(t.home_edit.balance_display),
      SingleButton(
        key: const Key('widget-configure-fake-balance'),
        isVerticalSubtitle: true,
        title: t.wallet_home_screen.edit.fake_balance.fake_balance_display,
        subtitle: t.home_edit.fake_balance_description,
        subtitleStyle: CoconutTypography.body3_12.copyWith(color: colors.secondaryText),
        customPadding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
        onPressed: () {
          if (_fakeBalanceFocusNode.hasFocus) {
            FocusScope.of(context).unfocus();
            return;
          }
          viewModel.setFakeBalanceActive(!viewModel.fakeBalanceActive);
        },
        backgroundColor: Colors.transparent,
        rightElement: CoconutSwitch(
          isOn: viewModel.fakeBalanceActive,
          scale: 0.7,
          activeTrackColor: colors.switchActiveTrack,
          activeThumbColor: colors.switchActiveThumb,
          inactiveTrackColor: colors.switchInactiveTrack,
          inactiveThumbColor: colors.switchInactiveThumb,
          onChanged: viewModel.setFakeBalanceActive,
        ),
      ),
      AnimatedCrossFade(
        duration: const Duration(milliseconds: 300),
        firstChild: const SizedBox(height: 0),
        secondChild: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: CoconutTextField(
                key: const Key('widget-configure-fake-balance-input'),
                textInputType: const TextInputType.numberWithOptions(decimal: true),
                textInputFormatter: const [BtcAmountInputFormatter()],
                placeholderText: t.wallet_home_screen.edit.fake_balance.fake_balance_input_placeholder,
                isLengthVisible: false,
                controller: _fakeBalanceController,
                focusNode: _fakeBalanceFocusNode,
                onChanged: (text) {},
                backgroundColor: colors.inputSurface,
                maxLength: 19,
                suffix: Text(t.btc, style: CoconutTypography.body2_14_Bold.copyWith(color: colors.primaryText)),
                errorText:
                    viewModel.fakeBalanceExceedsSupply
                        ? '  ${t.wallet_home_screen.edit.fake_balance.fake_balance_input_exceeds_error}'
                        : '',
                isError: viewModel.fakeBalanceExceedsSupply,
                maxLines: 1,
                clearButtonVisibility: CoconutTextFieldClearButtonVisibility.whenNotEmpty,
                onClear: _fakeBalanceController.clear,
              ),
            ),
            CoconutLayout.spacing_400h,
          ],
        ),
        crossFadeState: viewModel.fakeBalanceActive ? CrossFadeState.showSecond : CrossFadeState.showFirst,
      ),
    ];
  }
}
