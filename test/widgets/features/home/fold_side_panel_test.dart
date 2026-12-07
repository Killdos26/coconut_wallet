import 'package:coconut_wallet/services/home/home_grid_geometry.dart';
import 'package:coconut_wallet/widgets/features/home/fold_side_panel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('펼침 패널이 붙은 홈 폭은 폰과 같은 4열이다', () {
    expect(HomeGridGeometry.columnsForWidth(FoldSidePanel.homeWidth - 32), 4);
  });

  test('폴드 펼침 폭은 패널 기준보다 넓다', () {
    expect(840 >= FoldSidePanel.minWidth, isTrue);
    expect(400 >= FoldSidePanel.minWidth, isFalse);
  });
}
