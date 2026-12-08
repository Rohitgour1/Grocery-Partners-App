import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocBuilder;
import 'package:project/helper/utils/generalImports.dart';

/// Create or edit one seller-owned custom field. Name is captured per system
/// language (chip selector swaps the visible field); type / required / active /
/// options are shared across languages — options are sent identically under
/// each language's translation (per-language option text is a later refinement).
class CustomFieldAddEditScreen extends StatefulWidget {
  /// null = create; non-null = edit that field.
  final CustomField? field;

  const CustomFieldAddEditScreen({super.key, this.field});

  @override
  State<CustomFieldAddEditScreen> createState() =>
      _CustomFieldAddEditScreenState();
}

class _CustomFieldAddEditScreenState extends State<CustomFieldAddEditScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  bool _ready = false;
  bool get _isEdit => widget.field != null;

  CustomFieldType _type = CustomFieldType.text;
  bool _required = false;
  bool _active = true;

  List<LanguageListData> _languages = [];
  String _defaultLangId = "";
  int _selectedLangIndex = 0;

  /// language id → name controller.
  final Map<String, TextEditingController> _nameControllers = {};

  /// shared option value controllers (choice types only).
  final List<TextEditingController> _optionControllers = [];

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero).then((_) => _loadLanguages());
  }

  Future<void> _loadLanguages() async {
    final LanguageProvider langProvider = context.read<LanguageProvider>();
    if (langProvider.languages.isEmpty) {
      await langProvider.getAvailableLanguageList(
        params: {ApiAndParams.system_type: "2"},
        context: context,
      );
    }
    if (!mounted) return;
    // Content translations key on `adminLangIdForFcm` (e.g. 46/106), NOT the
    // system-language `id` (e.g. 53/104) — the backend validates against the
    // former. Drop languages without one; they can't be sent.
    _languages = context
        .read<LanguageProvider>()
        .languages
        .where((l) => (l.adminLangIdForFcm ?? "").isNotEmpty)
        .toList();
    _prepare();
    setState(() => _ready = true);
  }

  /// The content-translation language id (`adminLangIdForFcm`).
  String _langIdOf(LanguageListData l) => l.adminLangIdForFcm ?? "";

  void _prepare() {
    // Default language: the flagged one, else the first.
    LanguageListData? def;
    for (final LanguageListData l in _languages) {
      if (l.isDefault == 1 || l.isDefault == true || l.isDefault == "1") {
        def = l;
        break;
      }
    }
    def ??= _languages.isNotEmpty ? _languages.first : null;
    _defaultLangId = def != null ? _langIdOf(def) : "";

    final CustomField? f = widget.field;
    if (f != null) {
      _type = f.type;
      _required = f.isRequired;
      _active = f.status;
    }

    for (final LanguageListData lang in _languages) {
      final String id = _langIdOf(lang);
      String initial = "";
      if (f != null) {
        initial = f.nameByLang[id] ?? (id == _defaultLangId ? f.name : "");
      }
      _nameControllers[id] = TextEditingController(text: initial);
    }

    if (f != null && f.options.isNotEmpty) {
      for (final String opt in f.options) {
        _optionControllers.add(TextEditingController(text: opt));
      }
    }
  }

  @override
  void dispose() {
    for (final c in _nameControllers.values) {
      c.dispose();
    }
    for (final c in _optionControllers) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _isChoiceType =>
      _type == CustomFieldType.dropdown ||
      _type == CustomFieldType.radio ||
      _type == CustomFieldType.checkbox;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: getAppBar(
        context: context,
        title: CustomTextLabel(
          jsonKey: _isEdit ? editFieldLabel : addFieldLabel,
          style: TextStyle(color: ColorsRes.mainTextColor),
        ),
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: EdgeInsets.all(Constant.paddingOrMargin15),
                children: [
                  _langChips(),
                  getSizedBox(height: 12),
                  _nameField(),
                  getSizedBox(height: 16),
                  _typeDropdown(),
                  if (_isChoiceType) ...[
                    getSizedBox(height: 16),
                    _optionsEditor(),
                  ],
                  getSizedBox(height: 8),
                  _switchRow(
                    fieldRequiredLabel,
                    _required,
                    (v) => setState(() => _required = v),
                  ),
                  _switchRow(
                    fieldActiveLabel,
                    _active,
                    (v) => setState(() => _active = v),
                  ),
                  getSizedBox(height: 24),
                  _saveButton(),
                ],
              ),
            ),
    );
  }

  Widget _langChips() {
    if (_languages.length <= 1) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: List.generate(_languages.length, (i) {
        final bool selected = i == _selectedLangIndex;
        return ChoiceChip(
          label: Text(_languages[i].name ?? _languages[i].code ?? ""),
          selected: selected,
          selectedColor: ColorsRes.appColor,
          labelStyle: TextStyle(
            color: selected ? ColorsRes.appColorWhite : ColorsRes.mainTextColor,
          ),
          backgroundColor: Theme.of(context).cardColor,
          onSelected: (_) => setState(() => _selectedLangIndex = i),
        );
      }),
    );
  }

  Widget _nameField() {
    final String langId = _languages.isNotEmpty
        ? _langIdOf(_languages[_selectedLangIndex])
        : _defaultLangId;
    final bool isDefault = langId == _defaultLangId;
    return editBoxWidget(
      context: context,
      edtController: _nameControllers[langId]!,
      // Only the default language name is required; others may be left blank.
      validationFunction: (String v) => isDefault
          ? emptyValidation(
              v,
              getTranslatedValue(context, fieldIsRequiredLabel),
            )
          : null,
      label:
          getTranslatedValue(context, fieldNameLabel) + (isDefault ? " *" : ""),
      inputType: TextInputType.text,
      maxlines: 1,
    );
  }

  Widget _typeDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextLabel(
          jsonKey: fieldTypeLabel,
          style: TextStyle(color: ColorsRes.mainTextColor),
        ),
        getSizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            border: Border.all(color: ColorsRes.grey.withValues(alpha: 0.5)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<CustomFieldType>(
              value: _type,
              isExpanded: true,
              dropdownColor: Theme.of(context).cardColor,
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: ColorsRes.mainTextColor,
              ),
              style: TextStyle(color: ColorsRes.mainTextColor),
              items: CustomFieldType.values
                  .map(
                    (t) => DropdownMenuItem<CustomFieldType>(
                      value: t,
                      child: CustomTextLabel(
                        jsonKey: t.labelKey,
                        style: TextStyle(color: ColorsRes.mainTextColor),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (t) =>
                  setState(() => _type = t ?? CustomFieldType.text),
            ),
          ),
        ),
      ],
    );
  }

  Widget _optionsEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextLabel(
          jsonKey: fieldOptionsLabel,
          style: TextStyle(color: ColorsRes.mainTextColor),
        ),
        getSizedBox(height: 6),
        ...List.generate(_optionControllers.length, (i) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: editBoxWidget(
                    context: context,
                    edtController: _optionControllers[i],
                    validationFunction: (String v) => emptyValidation(
                      v,
                      getTranslatedValue(context, fieldIsRequiredLabel),
                    ),
                    label:
                        "${getTranslatedValue(context, fieldOptionsLabel)} ${i + 1}",
                    inputType: TextInputType.text,
                    maxlines: 1,
                  ),
                ),
                IconButton(
                  onPressed: () => setState(() {
                    _optionControllers.removeAt(i).dispose();
                  }),
                  icon: Icon(
                    Icons.remove_circle_outline,
                    color: ColorsRes.appColorRed,
                  ),
                ),
              ],
            ),
          );
        }),
        InkWell(
          onTap: () =>
              setState(() => _optionControllers.add(TextEditingController())),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add, size: 18, color: ColorsRes.appColor),
              getSizedBox(width: 4),
              CustomTextLabel(
                jsonKey: addOptionLabel,
                style: TextStyle(color: ColorsRes.appColor),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _switchRow(String jsonKey, bool value, ValueChanged<bool> onChanged) {
    return Row(
      children: [
        Expanded(
          child: CustomTextLabel(
            jsonKey: jsonKey,
            style: TextStyle(color: ColorsRes.mainTextColor),
          ),
        ),
        Switch(
          value: value,
          activeColor: ColorsRes.appColor,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _saveButton() {
    return BlocBuilder<CustomFieldManageCubit, CustomFieldManageState>(
      builder: (context, state) {
        return InkWell(
          onTap: state.isSubmitting ? null : _save,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: DesignConfig.boxDecoration(ColorsRes.appColor, 10),
            alignment: Alignment.center,
            child: state.isSubmitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : CustomTextLabel(
                    jsonKey: saveLabel,
                    style: TextStyle(
                      color: ColorsRes.appColorWhite,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        );
      },
    );
  }

  Future<void> _save() async {
    if (_formKey.currentState?.validate() != true) {
      // A blank field on a non-selected language tab still needs surfacing.
      return;
    }

    // Shared option values (choice types). Blank ones dropped.
    final List<String> optionValues = _isChoiceType
        ? _optionControllers
              .map((c) => c.text.trim())
              .where((e) => e.isNotEmpty)
              .toList()
        : const [];

    if (_isChoiceType && optionValues.isEmpty) {
      showMessage(
        context,
        getTranslatedValue(context, valueRequiredLabel),
        MessageType.warning,
      );
      return;
    }

    final Map<String, dynamic> translations = {};
    for (final entry in _nameControllers.entries) {
      translations[entry.key] = {
        ApiAndParams.name: entry.value.text.trim(),
        ApiAndParams.options: optionValues,
      };
    }

    final res = await context.read<CustomFieldManageCubit>().saveField(
      isEdit: _isEdit,
      id: widget.field?.id,
      type: _type.apiValue,
      isRequired: _required,
      status: _active,
      translations: translations,
    );

    if (!mounted) return;
    showMessage(
      context,
      res.message,
      res.ok ? MessageType.success : MessageType.warning,
    );
    if (res.ok) Navigator.pop(context, true);
  }
}
