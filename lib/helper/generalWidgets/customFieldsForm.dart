import 'package:flutter/material.dart';
import 'package:project/helper/utils/generalImports.dart';
import 'package:project/repositories/customFieldsApi.dart';

/// Inputs for one module's admin-defined custom fields (seller-app port).
///
/// Drop it into an existing form; it fetches its own definitions and renders
/// nothing at all when the module has none — the common case, so the widget
/// stays invisible rather than leaving a heading or gap behind.
///
/// Reading the result is imperative, matching how the screens around it submit:
/// hold a `GlobalKey<CustomFieldsFormState>`, call [CustomFieldsFormState.validate]
/// on tap, then read [CustomFieldsFormState.valuesJson] and
/// [CustomFieldsFormState.fileParams].
///
/// ```dart
/// final key = GlobalKey<CustomFieldsFormState>();
/// ...
/// CustomFieldsForm(key: key, module: ApiAndParams.customFieldModuleProduct),
/// ...
/// if (!key.currentState!.validate()) return;
/// final String cfJson = key.currentState!.valuesJson;
/// if (cfJson.isNotEmpty) params[ApiAndParams.customFieldValues] = cfJson;
/// fileParamsFilesPath.addAll(key.currentState!.fileParams);
/// ```
class CustomFieldsForm extends StatefulWidget {
  /// Which definitions to render — see [ApiAndParams.customFieldModuleProduct].
  final String module;

  /// Multi-module id the record belongs to, for the definitions the backend
  /// scopes by it (`seller`, `product`). Only registration needs to pass it: a
  /// signed-in seller's requests already carry the header off the session,
  /// while a registering seller has no session and the backend would otherwise
  /// answer with module 1's fields. Changing it refetches.
  final String moduleId;

  /// Values already stored against the record, for edit flows. Keyed by field
  /// id, as they arrive from the API.
  final CustomFieldValues initialValues;

  /// Optional heading above the inputs, hidden along with everything else when
  /// the module has no fields.
  ///
  /// Off by default. These fields sit at the end of a form the user is already
  /// filling in, and an admin can mark any of them required — so a heading
  /// calling them "Additional Information" would both break the flow and
  /// misdescribe a mandatory field.
  final String? headingJsonKey;

  const CustomFieldsForm({
    super.key,
    required this.module,
    this.moduleId = "",
    this.initialValues = CustomFieldValues.empty,
    this.headingJsonKey,
  });

  @override
  State<CustomFieldsForm> createState() => CustomFieldsFormState();
}

class CustomFieldsFormState extends State<CustomFieldsForm>
    with AutomaticKeepAliveClientMixin {
  // Kept alive so that a paged host (the add-product wizard renders this on an
  // early page but submits from a later one) does not dispose the form: its
  // typed values and this state's GlobalKey must survive off-screen pages.
  @override
  bool get wantKeepAlive => true;

  /// Field id → entered value. Checkbox fields hold a `List<String>`, every
  /// other type a `String`.
  final Map<String, dynamic> _values = {};

  /// Field id → picked file path, for file-type fields. Kept apart from
  /// [_values] because files post as their own multipart parts.
  final Map<String, String> _files = {};

  /// Field id → validation message, shown under the offending input. Cleared
  /// as soon as the user edits that field.
  final Map<String, String> _errors = {};

  final Map<String, TextEditingController> _controllers = {};

  List<CustomField> _definitions = const [];
  bool _loaded = false;

  /// True once the inputs have been seeded from a *non-empty* [initialValues].
  /// Until then a later, populated [initialValues] (edit records arrive async)
  /// is allowed to re-seed; afterwards seeding freezes so user edits survive.
  bool _seededFromValues = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    getCustomFieldsList(module: widget.module, moduleId: widget.moduleId).then((
      fields,
    ) {
      if (!mounted) return;
      _definitions = fields;
      _loaded = true;
      _seedInitialValues(fields);
    });
  }

  @override
  void didUpdateWidget(covariant CustomFieldsForm oldWidget) {
    super.didUpdateWidget(oldWidget);

    // The module is picked on an earlier registration step and can be changed
    // before this one is submitted. Field ids are per module, so everything
    // entered against the old set is dropped rather than posted under ids the
    // new module does not have.
    if (widget.moduleId != oldWidget.moduleId ||
        widget.module != oldWidget.module) {
      for (final TextEditingController controller in _controllers.values) {
        controller.dispose();
      }
      _controllers.clear();
      _values.clear();
      _files.clear();
      _errors.clear();
      _definitions = const [];
      _loaded = false;
      _seededFromValues = false;
      setState(() {});
      _load();
      return;
    }

    // Edit-load can populate initialValues after the first build. Seed once
    // from the real values if only the empty placeholder was seeded before.
    if (_loaded && !_seededFromValues && widget.initialValues.isNotEmpty) {
      _seedInitialValues(_definitions);
    }
  }

  @override
  void dispose() {
    for (final TextEditingController controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Prime the inputs from [CustomFieldsForm.initialValues], falling back to
  /// each definition's default. Runs once: re-seeding after a rebuild would
  /// throw away what the user has typed.
  void _seedInitialValues(List<CustomField> fields) {
    // Freeze once real values are in, so the user's edits are never clobbered.
    if (_seededFromValues) {
      if (mounted) setState(() {});
      return;
    }

    for (final CustomField field in fields) {
      final dynamic stored = widget.initialValues[field.id];

      if (field.type == CustomFieldType.checkbox) {
        _values[field.id] = stored is List
            ? stored.map((e) => e.toString()).toList()
            : <String>[
                if (CustomFieldValues.displayValue(stored).isNotEmpty)
                  CustomFieldValues.displayValue(stored),
              ];
        continue;
      }

      final String value = CustomFieldValues.displayValue(stored);
      final String seeded = value.isNotEmpty ? value : field.defaultValue;
      _values[field.id] = seeded;
      // A controller may already exist holding the empty string it was created
      // with before definitions arrived.
      _controllers[field.id]?.text = seeded;
    }

    _seededFromValues = widget.initialValues.isNotEmpty;
    if (mounted) setState(() {});
  }

  // ── Submission ──────────────────────────────────────────────────────────

  /// The `custom_field_values` request param: a JSON object of field id →
  /// value. Empty string when there is nothing to send, so callers can skip
  /// the param entirely rather than post `{}` (which clears everything).
  ///
  /// File fields are excluded — they travel as [fileParams].
  String get valuesJson {
    final Map<String, dynamic> payload = {};

    for (final CustomField field in _definitions) {
      if (field.type.isFile) continue;

      final dynamic value = _valueOf(field);
      if (value is List) {
        if (value.isEmpty) continue;
        payload[field.id] = value;
      } else {
        final String text = (value ?? "").toString().trim();
        if (text.isEmpty) continue;
        payload[field.id] = text;
      }
    }

    return payload.isEmpty ? "" : jsonEncode(payload);
  }

  /// Multipart part name → file path for every file field the user picked.
  /// Untouched file fields are absent, so an edit that does not re-upload
  /// leaves the stored file alone.
  Map<String, String> get fileParams => {
        for (final MapEntry<String, String> entry in _files.entries)
          "custom_field_file_${entry.key}": entry.value,
      };

  /// Check every required field, marking the ones left blank. Returns false
  /// and shows inline errors — the caller decides how else to react.
  bool validate() {
    final Map<String, String> errors = {};
    final String message = getTranslatedValue(context, fieldIsRequiredLabel);

    for (final CustomField field in _definitions) {
      if (!field.isRequired) continue;

      if (field.type.isFile) {
        final bool hasNew = _files.containsKey(field.id);
        final bool hasStored = CustomFieldValues.displayValue(
          widget.initialValues[field.id],
        ).isNotEmpty;
        if (!hasNew && !hasStored) errors[field.id] = message;
        continue;
      }

      final dynamic value = _valueOf(field);
      final bool empty = value is List
          ? value.isEmpty
          : (value ?? "").toString().trim().isEmpty;
      if (empty) errors[field.id] = message;
    }

    setState(() {
      _errors
        ..clear()
        ..addAll(errors);
    });

    return errors.isEmpty;
  }

  /// Where a field's current value lives. Typed fields keep theirs in their
  /// [TextEditingController]; [_values] only holds the seeded default until one
  /// exists.
  dynamic _valueOf(CustomField field) {
    if (_isTextInput(field)) {
      return _controllers[field.id]?.text ?? (_values[field.id] ?? "");
    }
    return _values[field.id];
  }

  /// True when [_buildInput] renders this field as a text box. Choice fields
  /// with no options land here too, via the fallback in [_buildInput].
  bool _isTextInput(CustomField field) {
    switch (field.type) {
      case CustomFieldType.text:
      case CustomFieldType.number:
      case CustomFieldType.textarea:
        return true;
      case CustomFieldType.dropdown:
      case CustomFieldType.radio:
      case CustomFieldType.checkbox:
        return field.options.isEmpty;
      case CustomFieldType.date:
      case CustomFieldType.file:
        return false;
    }
  }

  // ── Rendering ───────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    super.build(context); // AutomaticKeepAliveClientMixin
    // No heading, no spacer, no spinner: a module without custom fields must
    // look exactly like it did before this widget existed.
    if (!_loaded || _definitions.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.headingJsonKey != null) ...[
          getSizedBox(height: 10),
          CustomTextLabel(
            jsonKey: widget.headingJsonKey,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: ColorsRes.mainTextColor,
            ),
          ),
          getSizedBox(height: 10),
        ],
        for (final CustomField field in _definitions) ...[
          _buildField(context, field),
          getSizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildField(BuildContext context, CustomField field) {
    final String? error = _errors[field.id];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Text inputs carry their name as the hint, like every other field on
        // these screens. The rest need a label above them.
        if (!_isTextInput(field)) ...[
          _buildLabel(context, field),
          getSizedBox(height: 6),
        ],
        _buildInput(context, field),
        if (error != null) ...[
          getSizedBox(height: 4),
          CustomTextLabel(
            text: error,
            style: TextStyle(
              color: ColorsRes.appColorRed,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLabel(BuildContext context, CustomField field) {
    return RichText(
      text: TextSpan(
        text: field.name,
        style: TextStyle(color: ColorsRes.mainTextColor),
        children: [
          if (field.isRequired)
            TextSpan(
              text: " *",
              style: TextStyle(color: ColorsRes.appColorRed),
            ),
        ],
      ),
    );
  }

  Widget _buildInput(BuildContext context, CustomField field) {
    // A choice field the admin left without options cannot be picked from, so
    // it degrades to free text rather than rendering an empty menu.
    final bool hasOptions = field.options.isNotEmpty;

    switch (field.type) {
      case CustomFieldType.dropdown:
        return hasOptions ? _buildDropdown(context, field) : _buildText(field);
      case CustomFieldType.radio:
        return hasOptions ? _buildRadio(context, field) : _buildText(field);
      case CustomFieldType.checkbox:
        return hasOptions ? _buildCheckbox(context, field) : _buildText(field);
      case CustomFieldType.date:
        return _buildDate(context, field);
      case CustomFieldType.file:
        return _buildFile(context, field);
      case CustomFieldType.number:
        return _buildText(
          field,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        );
      case CustomFieldType.textarea:
        return _buildText(field, maxLines: 4);
      case CustomFieldType.text:
        return _buildText(field);
    }
  }

  Widget _buildText(
    CustomField field, {
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    final TextEditingController controller = _controllers.putIfAbsent(
      field.id,
      () => TextEditingController(text: (_values[field.id] ?? "").toString()),
    );

    return editBoxWidget(
      context: context,
      edtController: controller,
      // A no-op validator: required-field checking is done imperatively in
      // [validate] and shown via [_errors], not through the parent Form.
      validationFunction: (String _) => null,
      label: field.isRequired ? "${field.name} *" : field.name,
      inputType: keyboardType,
      maxlines: maxLines,
    );
  }

  Widget _buildDropdown(BuildContext context, CustomField field) {
    final String? selected = field.options.contains(_values[field.id])
        ? _values[field.id] as String
        : null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border.all(color: ColorsRes.grey.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selected,
          isExpanded: true,
          dropdownColor: Theme.of(context).cardColor,
          icon: Icon(Icons.keyboard_arrow_down_rounded,
              color: ColorsRes.mainTextColor),
          hint: CustomTextLabel(
            jsonKey: selectOptionLabel,
            style: TextStyle(color: ColorsRes.subTitleTextColor),
          ),
          style: TextStyle(color: ColorsRes.mainTextColor),
          items: field.options
              .map(
                (option) => DropdownMenuItem<String>(
                  value: option,
                  child: CustomTextLabel(
                    text: option,
                    maxLines: 1,
                    style: TextStyle(color: ColorsRes.mainTextColor),
                  ),
                ),
              )
              .toList(),
          onChanged: (value) => _setValue(field.id, value ?? ""),
        ),
      ),
    );
  }

  Widget _buildRadio(BuildContext context, CustomField field) {
    final String? selected = _values[field.id] as String?;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: field.options
          .map(
            (option) => InkWell(
              onTap: () => _setValue(field.id, option),
              child: Row(
                children: [
                  Radio<String>(
                    value: option,
                    groupValue: selected,
                    activeColor: ColorsRes.appColor,
                    onChanged: (value) => _setValue(field.id, value ?? ""),
                  ),
                  Expanded(
                    child: CustomTextLabel(
                      text: option,
                      style: TextStyle(color: ColorsRes.mainTextColor),
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildCheckbox(BuildContext context, CustomField field) {
    final List<String> selected = List<String>.from(
      (_values[field.id] as List?) ?? const <String>[],
    );

    void toggle(String option) {
      final List<String> next = List<String>.from(selected);
      next.contains(option) ? next.remove(option) : next.add(option);
      _setValue(field.id, next);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: field.options
          .map(
            (option) => InkWell(
              onTap: () => toggle(option),
              child: Row(
                children: [
                  Checkbox(
                    value: selected.contains(option),
                    activeColor: ColorsRes.appColor,
                    onChanged: (_) => toggle(option),
                  ),
                  Expanded(
                    child: CustomTextLabel(
                      text: option,
                      style: TextStyle(color: ColorsRes.mainTextColor),
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildDate(BuildContext context, CustomField field) {
    final String value = (_values[field.id] ?? "").toString();

    return _buildTapBox(
      context,
      filled: value.isNotEmpty,
      text: value.isNotEmpty
          ? value
          : getTranslatedValue(context, selectDateLabel),
      icon: Icons.calendar_today_outlined,
      onTap: () async {
        final DateTime now = DateTime.now();
        final DateTime? picked = await showDatePicker(
          context: context,
          initialDate: DateTime.tryParse(value) ?? now,
          firstDate: DateTime(now.year - 100),
          lastDate: DateTime(now.year + 100),
        );
        if (picked == null) return;
        // ISO: what the backend stores and sorts on, and locale-independent.
        _setValue(field.id, DateFormat("yyyy-MM-dd").format(picked));
      },
    );
  }

  Widget _buildFile(BuildContext context, CustomField field) {
    final String? picked = _files[field.id];
    final String stored = CustomFieldValues.displayValue(
      widget.initialValues[field.id],
    );

    // A picked file shows its name; an already-uploaded one shows the stored
    // file's name so the user can see the field is satisfied.
    final String? current = picked ?? (stored.isNotEmpty ? stored : null);

    return _buildTapBox(
      context,
      filled: current != null,
      text: current != null
          ? current.split("/").last
          : getTranslatedValue(context, chooseFileLabel),
      icon: Icons.attach_file_rounded,
      onTap: () async {
        final FilePickerResult? result = await FilePicker.platform.pickFiles();
        final String? path = result?.files.single.path;
        if (path == null) return;
        setState(() {
          _files[field.id] = path;
          _errors.remove(field.id);
        });
      },
    );
  }

  /// Field-shaped box that opens a picker rather than a keyboard, so date and
  /// file inputs line up with the text ones around them.
  Widget _buildTapBox(
    BuildContext context, {
    required bool filled,
    required String text,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          border: Border.all(color: ColorsRes.grey.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: ColorsRes.subTitleTextColor),
            getSizedBox(width: 12),
            Expanded(
              child: CustomTextLabel(
                text: text,
                maxLines: 1,
                style: TextStyle(
                  color: filled
                      ? ColorsRes.mainTextColor
                      : ColorsRes.subTitleTextColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _setValue(String fieldId, Object value) {
    setState(() {
      _values[fieldId] = value;
      _errors.remove(fieldId);
    });
  }
}
