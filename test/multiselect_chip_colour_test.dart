import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:reactiveform/bottom_navigation_typr.dart';
import 'package:reactiveform/dynamicform.dart';

/// A selected multiselect chip uses the app's primaryColor (the booking app
/// passes its secondary theme colour) unless chipSelectedColor is given; it
/// used to fall back to black.
Future<ChoiceChip> _selectedChip(WidgetTester tester, {Color? chipSelectedColor}) async {
  await tester.binding.setSurfaceSize(const Size(800, 2000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(GetMaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (ctx) => DynamicForm(
          context: ctx,
          fontFamily: const TextStyle(),
          formJson: const [
            {
              'name': 'question_1',
              'type': 'multiselect',
              'label': 'Which treats?',
              'options': ['Biscuit', 'Chew'],
              'required': false,
              'hasComments': false,
            },
          ],
          draftbtnClicked: false.obs,
          onSubmit: (a, b, c, d) {},
          isManageToCheckPress: false,
          bottomNavigationType: BottomNavigationType.arrow,
          initialValues: const {
            'question_1': ['Biscuit'],
          },
          draftMode: true,
          isDraftVisible: false,
          primaryColor: Colors.orange,
          buttonTextColor: Colors.white,
          chipSelectedColor: chipSelectedColor,
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return tester
      .widgetList<ChoiceChip>(find.byType(ChoiceChip))
      .firstWhere((chip) => chip.selected);
}

void main() {
  testWidgets('a selected chip uses primaryColor, not black, by default', (tester) async {
    final chip = await _selectedChip(tester);
    expect(chip.selectedColor, Colors.orange);
    expect((chip.label as Text).style?.color, Colors.white);
  });

  testWidgets('chipSelectedColor still wins when given', (tester) async {
    final chip = await _selectedChip(tester, chipSelectedColor: Colors.green);
    expect(chip.selectedColor, Colors.green);
  });
}
