import 'package:flutter_test/flutter_test.dart';
import 'package:reactive_forms/reactive_forms.dart';
import 'package:reactiveform/dynamicformcontroller.dart';
import 'package:reactiveform/models/form_field_model.dart';

/// Regression tests for the PR 47 review findings:
/// - a comment typed into a comment box that is on screen is never dropped
///   from the submitted / draft data (only hidden radio comment boxes are);
/// - optional-comment validity keeps following the answer after the answer
///   control is replaced (as DynamicForm does after duplicating a set);
/// - a multiselect saved as "" still gets its defaultValue.
Map<String, dynamic> question(
        String name, String type, Map<String, dynamic> extra) =>
    {
      'name': name,
      'type': type,
      'label': name,
      'options': ['Yes', 'No', 'Maybe'],
      'required': true,
      'hasAttachments': false,
      'requireAttachmentsOn': [],
      'disableAttachmentsOn': [],
      'hasComments': true,
      ...extra,
    };

DynamicFormController build(List<Map<String, dynamic>> json,
        {Map<String, dynamic>? initialValues}) =>
    DynamicFormController(
      formJson: json,
      initialValues: initialValues,
      onSubmit: (a, b, c, d) {},
      isManageToCheckPress: false,
    );

Future<void> answer(DynamicFormController c, String name, dynamic v) async {
  c.form.control(name).value = v;
  await Future<void>.delayed(Duration.zero); // let valueChanges listeners run
}

String? commentInOutput(DynamicFormController c, String name) {
  final out = c.createNestedStructure(Map<String, dynamic>.from(c.form.value));
  return (out[name] as Map<String, dynamic>?)?['comment'] as String?;
}

/// Replaces an answer control the way
/// DynamicForm._ensureFormControlsHaveCorrectValidation does.
void replaceAnswerControl(DynamicFormController c, String name) {
  final old = c.form.control(name);
  final replacement = FormControl<String>(
    value: old.value?.toString() ?? '',
    validators: [Validators.required],
  );
  c.form.removeControl(name);
  c.form.addAll({name: replacement});
}

void main() {
  group('Comments in a visible comment box are kept in the output', () {
    test('dropdown: answer outside requireCommentsOn keeps its comment',
        () async {
      final dropdown =
          question('qdrop', 'dropdown', {'requireCommentsOn': ['No']});
      final c = build([dropdown]);
      await answer(c, 'qdrop', 'Yes');
      c.form.control('qdrop_comment').value = 'typed by staff';

      expect(c.commentVisibleFor(dropdown, 'Yes'), isTrue);
      expect(commentInOutput(c, 'qdrop'), 'typed by staff');
      c.dispose();
    });

    test('text: answer outside requireCommentsOn keeps its comment', () async {
      final text = question('qtext', 'text', {'requireCommentsOn': ['No']});
      final c = build([text]);
      await answer(c, 'qtext', 'all fine');
      c.form.control('qtext_comment').value = 'typed by staff';

      expect(c.commentVisibleFor(text, 'all fine'), isTrue);
      expect(commentInOutput(c, 'qtext'), 'typed by staff');
      c.dispose();
    });

    test('dropdown with optionalCommentsOn: other answers keep the comment',
        () async {
      final dropdown = question('qdropopt', 'dropdown', {
        'requireCommentsOn': ['No'],
        'optionalCommentsOn': ['Yes'],
      });
      final c = build([dropdown]);
      await answer(c, 'qdropopt', 'Maybe');
      c.form.control('qdropopt_comment').value = 'typed by staff';

      expect(commentInOutput(c, 'qdropopt'), 'typed by staff');
      c.dispose();
    });

    test('radio whose comment box is hidden still drops its comment',
        () async {
      final radio = question('qradio', 'radio', {'requireCommentsOn': ['No']});
      final c = build([radio]);
      c.form.control('qradio_comment').value = 'typed for No';
      await answer(c, 'qradio', 'Yes'); // box hidden for Yes

      expect(c.commentVisibleFor(radio, 'Yes'), isFalse);
      expect(commentInOutput(c, 'qradio'), '');

      await answer(c, 'qradio', 'No'); // box shown again
      expect(commentInOutput(c, 'qradio'), 'typed for No');
      c.dispose();
    });

    test('commentVisibleFor matches what each widget shows', () {
      final c = build([]);
      final require = {'requireCommentsOn': ['No']};
      expect(c.commentVisibleFor(question('a', 'radio', require), 'Yes'),
          isFalse);
      expect(c.commentVisibleFor(question('a', 'option', require), 'Yes'),
          isFalse);
      expect(c.commentVisibleFor(question('a', 'radio', require), 'No'),
          isTrue);
      for (final type in ['dropdown', 'text', 'number', 'temp', 'file']) {
        expect(c.commentVisibleFor(question('a', type, require), 'Yes'),
            isTrue,
            reason: type);
      }
      // A composite type with a non-radio part always shows a box.
      expect(c.commentVisibleFor(question('a', 'radio, file', require), 'Yes'),
          isTrue);
      expect(
          c.commentVisibleFor(
              question('a', 'dropdown', {'hasComments': false}), 'Yes'),
          isFalse);
    });

    test('multiselect and date comment boxes follow the answer', () async {
      final c = build([]);
      final require = {'requireCommentsOn': ['No']};
      for (final type in ['multiselect', 'date']) {
        expect(c.commentVisibleFor(question('a', type, require), 'Yes'),
            isFalse,
            reason: type);
      }
      expect(
          c.commentVisibleFor(question('a', 'multiselect', require), ['No']),
          isTrue);
      // No lists: the box is shown for any answer.
      expect(c.commentVisibleFor(question('a', 'date', {}), '2026-01-01'),
          isTrue);

      // A visible multiselect comment is kept in the output; a hidden one
      // does not block Submit.
      final multi = question('qmulti', 'multiselect', require);
      final m = build([multi]);
      await answer(m, 'qmulti', ['No']);
      m.form.control('qmulti_comment').value = 'typed by staff';
      expect(commentInOutput(m, 'qmulti'), 'typed by staff');
      await answer(m, 'qmulti', ['Yes']);
      m.form.control('qmulti_comment').value = '';
      expect(m.validateFieldCommentsIfRequired(multi), isTrue);
      m.dispose();
    });

    test('composite types: only parts that render a comment box count', () {
      final c = build([]);
      final require = {'requireCommentsOn': ['No']};
      // The file part always shows a box.
      expect(c.commentVisibleFor(question('a', 'text, file', require), 'Yes'),
          isTrue);
      // The radio part's box follows the answer.
      expect(c.commentVisibleFor(question('a', 'radio, text', require), 'Yes'),
          isFalse);
      expect(c.commentVisibleFor(question('a', 'radio, text', require), 'No'),
          isTrue);
      // The text part of a composite type has no comment box.
      expect(
          c.commentVisibleFor(question('a', 'text, multiselect', {}), 'x'),
          isFalse);
    });

    test('a visible empty mandatory comment on a dropdown blocks Submit',
        () async {
      final dropdown =
          question('qdropreq', 'dropdown', {'requireCommentsOn': ['No']});
      final c = build([dropdown]);
      await answer(c, 'qdropreq', 'Yes');
      expect(c.validateFieldCommentsIfRequired(dropdown), isFalse);
      c.form.control('qdropreq_comment').value = 'reason';
      expect(c.validateFieldCommentsIfRequired(dropdown), isTrue);
      c.dispose();
    });
  });

  group('Optional-comment validity after the answer control is replaced', () {
    Map<String, dynamic> mixed(String name) => question(name, 'radio', {
          'options': ['Yes', 'No'],
          'requireCommentsOn': ['No'],
          'optionalCommentsOn': ['Yes'],
        });

    test('validation re-checks the comment even without a listener',
        () async {
      final field = mixed('qmixed');
      final c = build([field]);
      await answer(c, 'qmixed', 'No');
      expect(c.form.control('qmixed_comment').valid, isFalse);

      replaceAnswerControl(c, 'qmixed');
      await answer(c, 'qmixed', 'Yes'); // optional now
      expect(c.validateFieldCommentsIfRequired(field), isTrue);

      await answer(c, 'qmixed', 'No'); // mandatory again
      expect(c.validateFieldCommentsIfRequired(field), isFalse);
      c.dispose();
    });

    test('refreshOptionalCommentWiring re-attaches the answer listener',
        () async {
      final c = build([mixed('qmixed')]);
      await answer(c, 'qmixed', 'No');

      replaceAnswerControl(c, 'qmixed');
      c.refreshOptionalCommentWiring();

      await answer(c, 'qmixed', 'Yes');
      expect(c.form.control('qmixed_comment').valid, isTrue);
      await answer(c, 'qmixed', 'No');
      expect(c.form.control('qmixed_comment').valid, isFalse);
      c.dispose();
    });

    test('duplicated set (addFormControls) then replaced control', () async {
      final c = build([mixed('qmixed')]);
      final copy = mixed('qmixed_copy1');
      c.addFormControls([copy]);
      await answer(c, 'qmixed_copy1', 'No');
      expect(c.form.control('qmixed_copy1_comment').valid, isFalse);

      replaceAnswerControl(c, 'qmixed_copy1');
      c.refreshOptionalCommentWiring();

      await answer(c, 'qmixed_copy1', 'Yes');
      expect(c.form.control('qmixed_copy1_comment').valid, isTrue);
      expect(c.validateFieldCommentsIfRequired(copy), isTrue);
      await answer(c, 'qmixed_copy1', 'No');
      expect(c.form.control('qmixed_copy1_comment').valid, isFalse);
      expect(c.validateFieldCommentsIfRequired(copy), isFalse);
      c.dispose();
    });
  });

  group('Multiselect added later falls back to defaultValue', () {
    Map<String, dynamic> chips(String name) => {
          'name': name,
          'type': 'multiselect',
          'label': name,
          'options': ['Sit', 'Down', 'Stay'],
          'required': true,
          'defaultValue': ['Sit'],
        };

    List<dynamic>? added(Map<String, dynamic> initialValues) {
      final c = build([], initialValues: initialValues);
      c.addFormControls([chips('q2')]);
      return c.form.control('q2').value as List?;
    }

    test('saved "" uses defaultValue', () {
      expect(added({'q2': ''}), ['Sit']);
    });

    test('saved "[]" uses defaultValue', () {
      expect(added({'q2': '[]'}), ['Sit']);
    });

    test('a saved answer still wins over defaultValue', () {
      expect(added({'q2': '[Down, Stay]'}), ['Down', 'Stay']);
    });
  });

  test('FormFieldModel.requireCommentsOn is a list of answers', () {
    expect(
        FormFieldModel.fromJson({
          'name': 'q',
          'type': 'radio',
          'requireCommentsOn': ['No', ''],
        }).requireCommentsOn,
        ['No']);
    expect(
        FormFieldModel.fromJson({
          'name': 'q',
          'type': 'radio',
          'requireCommentsOn': 'No, Maybe',
        }).requireCommentsOn,
        ['No', 'Maybe']);
    expect(FormFieldModel.fromJson({'name': 'q', 'type': 'radio'})
        .requireCommentsOn, isNull);
  });
}
