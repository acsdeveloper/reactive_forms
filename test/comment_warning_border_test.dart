import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:reactiveform/bottom_navigation_typr.dart';
import 'package:reactiveform/dynamicform.dart';

/// The red "fill this in" border on a question card after Submit must follow
/// the comment rules of the current answer: a comment that is only asked for
/// on "Yes" must not mark a "No" answer red.
Map<String, dynamic> _radio(Map<String, dynamic> comments) => {
      'name': 'question_17',
      'type': 'radio',
      'label': 'Anything unusual? If so, please specify.',
      'options': ['Yes', 'No'],
      'required': true,
      'hasAttachments': false,
      'requireAttachmentsOn': [],
      'disableAttachmentsOn': [],
      'hasComments': true,
      'disableCommentsOn': [],
      'optionalCommentsOn': [],
      ...comments,
    };

Future<bool> _redAfterSubmit(
    WidgetTester tester, Map<String, dynamic> field, String answer) async {
  await tester.binding.setSurfaceSize(const Size(800, 2000));
  await tester.pumpWidget(GetMaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (ctx) => DynamicForm(
          context: ctx,
          fontFamily: const TextStyle(),
          showCollapsedWithToggle: true,
          accordionView: true,
          showOneByOne: true,
          formJson: [field],
          draftbtnClicked: false.obs,
          onSubmit: (a, b, c, d) {},
          isManageToCheckPress: false,
          bottomNavigationType: BottomNavigationType.arrow,
          initialValues: {'question_17': answer, 'question_17_comment': null},
          draftMode: true,
          isDraftVisible: false,
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Submit').last);
  await tester.pumpAndSettle(const Duration(seconds: 5));
  final red = Get.theme.colorScheme.onError;
  return tester.widgetList<Card>(find.byType(Card)).any((card) {
    final shape = card.shape;
    return shape is RoundedRectangleBorder && shape.side.color == red;
  });
}

void main() {
  testWidgets('"No" is not red when the comment is only required on "Yes"',
      (tester) async {
    final field = _radio({'requireCommentsOn': ['Yes']});
    expect(await _redAfterSubmit(tester, field, 'No'), isFalse);
  });

  testWidgets('"Yes" without its required comment is still red',
      (tester) async {
    final field = _radio({'requireCommentsOn': ['Yes']});
    expect(await _redAfterSubmit(tester, field, 'Yes'), isTrue);
  });

  testWidgets('a required comment on "No" is red when empty', (tester) async {
    final field = _radio({'requireCommentsOn': ['No']});
    expect(await _redAfterSubmit(tester, field, 'No'), isTrue);
  });

  // A dropdown shows its (starred) comment box for every answer, so an empty
  // comment is flagged whatever the answer is.
  testWidgets('a dropdown with an empty visible comment is red',
      (tester) async {
    final field = _radio({
      'type': 'dropdown',
      'requireCommentsOn': ['No'],
    });
    expect(await _redAfterSubmit(tester, field, 'Yes'), isTrue);
  });
}
