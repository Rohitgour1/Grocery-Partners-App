import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocBuilder;
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:project/helper/utils/generalImports.dart';

/// One editable value row: its own controllers plus the type-specific extras
/// (colour hex / picked image path). Maps to [AttributeValueInput] on save.
class _ValueRow {
  final String? id;
  final TextEditingController value;
  final TextEditingController shortCode;
  String colorCode;
  String? imagePath;
  final String? imageUrl;

  _ValueRow({
    this.id,
    String value = "",
    String shortCode = "",
    this.colorCode = "#000000",
    this.imageUrl,
  })  : value = TextEditingController(text: value),
        shortCode = TextEditingController(text: shortCode);

  void dispose() {
    value.dispose();
    shortCode.dispose();
  }
}

/// Create or edit one seller-owned attribute: name per language, a type
/// (text / colour / image), its value rows, and the seller categories it is
/// assigned to.
class AttributeAddEditScreen extends StatefulWidget {
  final Attribute? attribute;

  const AttributeAddEditScreen({super.key, this.attribute});

  @override
  State<AttributeAddEditScreen> createState() => _AttributeAddEditScreenState();
}

class _AttributeAddEditScreenState extends State<AttributeAddEditScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  bool _ready = false;
  bool get _isEdit => widget.attribute != null;

  String _type = "text"; // text | color | image
  bool _active = true;

  List<LanguageListData> _languages = [];
  String _defaultLangId = "";
  int _selectedLangIndex = 0;
  final Map<String, TextEditingController> _nameControllers = {};

  final List<_ValueRow> _valueRows = [];

  List<CategoryData> _categories = [];
  final Set<String> _selectedCategoryIds = {};

  /// Whether the seller changed the category selection. On edit the current
  /// assignment cannot be pre-ticked (the list API omits the ids), so the
  /// selection is only sent when this is true — otherwise the existing
  /// assignment is left untouched instead of being wiped. See the provider.
  bool _categoriesTouched = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero).then((_) => _load());
  }

  /// On edit, the full attribute from the detail endpoint (carries assigned
  /// `categories[]`, translations[] and values[], which the list omits). Falls
  /// back to the list item passed in if the detail fetch fails.
  Attribute? _prefill;

  Future<void> _load() async {
    final LanguageProvider langProvider = context.read<LanguageProvider>();
    if (langProvider.languages.isEmpty) {
      await langProvider.getAvailableLanguageList(
        params: {ApiAndParams.system_type: "2"},
        context: context,
      );
    }
    await _loadCategories();
    if (_isEdit) await _loadDetail();
    if (!mounted) return;
    // Content translations key on `adminLangIdForFcm` (e.g. 46/106), NOT the
    // system-language `id` (e.g. 53/104) — the backend validates against the
    // former. Drop languages without one.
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

  Future<void> _loadCategories() async {
    try {
      final Map<String, dynamic> data = await getCategoryListRepository(
        params: {ApiAndParams.categoryId: "0", ApiAndParams.search: ""},
      );
      if (data[ApiAndParams.status].toString() == "1") {
        _categories = Category.fromJson(data).data ?? [];
      }
    } catch (_) {
      _categories = [];
    }
  }

  Future<void> _loadDetail() async {
    try {
      final Map<String, dynamic> data =
          await getAttributeDetailRepository(id: widget.attribute!.id);
      if (data[ApiAndParams.status].toString() == "1" &&
          data[ApiAndParams.data] is Map) {
        _prefill = Attribute.fromJson(
            Map<String, dynamic>.from(data[ApiAndParams.data]));
      }
    } catch (_) {
      // Fall back to the list item; categories just won't pre-tick.
    }
  }

  void _prepare() {
    LanguageListData? def;
    for (final LanguageListData l in _languages) {
      if (l.isDefault == 1 || l.isDefault == true || l.isDefault == "1") {
        def = l;
        break;
      }
    }
    def ??= _languages.isNotEmpty ? _languages.first : null;
    _defaultLangId = def != null ? _langIdOf(def) : "";

    // Prefer the detail (has categories/translations/values); fall back to the
    // list item passed in.
    final Attribute? a = _prefill ?? widget.attribute;
    if (a != null) {
      _type = a.type ?? "text";
      _active = a.status;
      // Pre-tick the currently assigned categories (detail only).
      _selectedCategoryIds.addAll(a.categoryIds);
    }

    for (final LanguageListData lang in _languages) {
      final String id = _langIdOf(lang);
      String initial = "";
      if (a != null) {
        initial = a.nameByLang[id] ?? (id == _defaultLangId ? (a.name ?? "") : "");
      }
      _nameControllers[id] = TextEditingController(text: initial);
    }

    if (a != null && a.values.isNotEmpty) {
      for (final AttributeValue v in a.values) {
        _valueRows.add(_ValueRow(
          id: v.id,
          value: v.value,
          shortCode: v.shortCode ?? "",
          colorCode: v.colorCode ?? "#000000",
          imageUrl: v.imageUrl,
        ));
      }
    } else {
      _valueRows.add(_ValueRow());
    }
  }

  @override
  void dispose() {
    for (final c in _nameControllers.values) {
      c.dispose();
    }
    for (final r in _valueRows) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: getAppBar(
        context: context,
        title: CustomTextLabel(
          jsonKey: _isEdit ? editAttributeLabel : addAttributeLabel,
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
                  getSizedBox(height: 16),
                  _valuesSection(),
                  getSizedBox(height: 16),
                  _categoriesSection(),
                  getSizedBox(height: 8),
                  _switchRow(),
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
      validationFunction: (String v) => isDefault
          ? emptyValidation(v, getTranslatedValue(context, fieldIsRequiredLabel))
          : null,
      label:
          getTranslatedValue(context, attributeNameLabel) + (isDefault ? " *" : ""),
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
            child: DropdownButton<String>(
              value: _type,
              isExpanded: true,
              dropdownColor: Theme.of(context).cardColor,
              icon: Icon(Icons.keyboard_arrow_down_rounded,
                  color: ColorsRes.mainTextColor),
              style: TextStyle(color: ColorsRes.mainTextColor),
              items: const [
                DropdownMenuItem(value: "text", child: Text("Text")),
                DropdownMenuItem(value: "color", child: Text("Color")),
                DropdownMenuItem(value: "image", child: Text("Image")),
              ],
              onChanged: (t) => setState(() => _type = t ?? "text"),
            ),
          ),
        ),
      ],
    );
  }

  Widget _valuesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextLabel(
          jsonKey: attributeValuesLabelKey,
          style: TextStyle(
              color: ColorsRes.mainTextColor, fontWeight: FontWeight.w600),
        ),
        getSizedBox(height: 8),
        ...List.generate(_valueRows.length, (i) => _valueRowWidget(i)),
        InkWell(
          onTap: () => setState(() => _valueRows.add(_ValueRow())),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add, size: 18, color: ColorsRes.appColor),
                getSizedBox(width: 4),
                CustomTextLabel(
                  jsonKey: addValueLabel,
                  style: TextStyle(color: ColorsRes.appColor),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _valueRowWidget(int i) {
    final _ValueRow row = _valueRows[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: DesignConfig.boxDecoration(
          Theme.of(context).scaffoldBackgroundColor, 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: editBoxWidget(
                  context: context,
                  edtController: row.value,
                  validationFunction: (String _) => null,
                  label: getTranslatedValue(context, attributeValuesLabelKey),
                  inputType: TextInputType.text,
                  maxlines: 1,
                ),
              ),
              getSizedBox(width: 8),
              Expanded(
                child: editBoxWidget(
                  context: context,
                  edtController: row.shortCode,
                  validationFunction: (String _) => null,
                  label: "${getTranslatedValue(context, shortCodeLabel)} *",
                  inputType: TextInputType.text,
                  maxlines: 1,
                ),
              ),
              if (_valueRows.length > 1)
                IconButton(
                  onPressed: () => setState(() {
                    _valueRows.removeAt(i).dispose();
                  }),
                  icon: Icon(Icons.remove_circle_outline,
                      color: ColorsRes.appColorRed),
                ),
            ],
          ),
          if (_type == "color") _colorPicker(row),
          if (_type == "image") _imagePicker(row),
        ],
      ),
    );
  }

  Widget _colorPicker(_ValueRow row) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: InkWell(
        onTap: () => _openColorDialog(row),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            border: Border.all(color: ColorsRes.grey.withValues(alpha: 0.4)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: _parseColor(row.colorCode),
                  shape: BoxShape.circle,
                  border: Border.all(color: ColorsRes.grey.withValues(alpha: 0.5)),
                ),
              ),
              getSizedBox(width: 10),
              Expanded(
                child: CustomTextLabel(
                  text: row.colorCode.toUpperCase(),
                  style: TextStyle(color: ColorsRes.mainTextColor),
                ),
              ),
              Icon(Icons.colorize_rounded,
                  size: 20, color: ColorsRes.subTitleTextColor),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openColorDialog(_ValueRow row) async {
    Color picked = _parseColor(row.colorCode);
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        surfaceTintColor: ColorsRes.appColorTransparent,
        contentPadding: const EdgeInsets.all(12),
        content: SingleChildScrollView(
          child: ColorPicker(
            pickerColor: picked,
            onColorChanged: (c) => picked = c,
            enableAlpha: false,
            hexInputBar: true,
            portraitOnly: true,
            labelTypes: const [],
            pickerAreaBorderRadius: BorderRadius.circular(8),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: CustomTextLabel(jsonKey: cancelLabel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: CustomTextLabel(jsonKey: saveLabel),
          ),
        ],
      ),
    );
    if (ok == true) setState(() => row.colorCode = _hexOf(picked));
  }

  /// `#rrggbb` for a picked colour (alpha dropped).
  String _hexOf(Color c) {
    final int rgb = c.toARGB32() & 0xFFFFFF;
    return "#${rgb.toRadixString(16).padLeft(6, '0')}";
  }

  Widget _imagePicker(_ValueRow row) {
    final String? current = row.imagePath ?? row.imageUrl;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          if (current != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: 44,
                height: 44,
                child: row.imagePath != null
                    ? Image.file(File(row.imagePath!), fit: BoxFit.cover)
                    : setNetworkImg(image: row.imageUrl!, boxFit: BoxFit.cover),
              ),
            ),
          getSizedBox(width: 10),
          TextButton.icon(
            onPressed: () => _pickImage(row),
            icon: Icon(Icons.attach_file_rounded,
                size: 18, color: ColorsRes.appColor),
            label: CustomTextLabel(
              jsonKey: chooseFileLabel,
              style: TextStyle(color: ColorsRes.appColor),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickImage(_ValueRow row) async {
    final FilePickerResult? result =
        await FilePicker.platform.pickFiles(type: FileType.image);
    final String? path = result?.files.single.path;
    if (path == null) return;
    setState(() => row.imagePath = path);
  }

  Widget _categoriesSection() {
    if (_categories.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextLabel(
          jsonKey: categoriesLabelKey,
          style: TextStyle(
              color: ColorsRes.mainTextColor, fontWeight: FontWeight.w600),
        ),
        getSizedBox(height: 4),
        CustomTextLabel(
          jsonKey: assignCategoriesHintLabel,
          style: TextStyle(color: ColorsRes.subTitleTextColor, fontSize: 12),
        ),
        getSizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _categories.map((c) {
            final String id = c.id.toString();
            final bool selected = _selectedCategoryIds.contains(id);
            return FilterChip(
              label: Text(c.translations?.name ?? c.name ?? ""),
              selected: selected,
              selectedColor: ColorsRes.appColor.withValues(alpha: 0.2),
              checkmarkColor: ColorsRes.appColor,
              backgroundColor: Theme.of(context).cardColor,
              labelStyle: TextStyle(color: ColorsRes.mainTextColor),
              onSelected: (v) => setState(() {
                _categoriesTouched = true;
                v ? _selectedCategoryIds.add(id) : _selectedCategoryIds.remove(id);
              }),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _switchRow() {
    return Row(
      children: [
        Expanded(
          child: CustomTextLabel(
            jsonKey: fieldActiveLabel,
            style: TextStyle(color: ColorsRes.mainTextColor),
          ),
        ),
        Switch(
          value: _active,
          activeColor: ColorsRes.appColor,
          onChanged: (v) => setState(() => _active = v),
        ),
      ],
    );
  }

  Widget _saveButton() {
    return BlocBuilder<AttributeManageCubit, AttributeManageState>(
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
                        strokeWidth: 2, color: Colors.white),
                  )
                : CustomTextLabel(
                    jsonKey: saveLabel,
                    style: TextStyle(
                        color: ColorsRes.appColorWhite,
                        fontWeight: FontWeight.bold),
                  ),
          ),
        );
      },
    );
  }

  Color _parseColor(String hex) {
    final String h = hex.replaceAll("#", "").trim();
    if (h.length == 6) return Color(int.parse("FF$h", radix: 16));
    if (h.length == 8) return Color(int.parse(h, radix: 16));
    return ColorsRes.grey;
  }

  Future<void> _save() async {
    if (_formKey.currentState?.validate() != true) return;

    final List<AttributeValueInput> values = [];
    bool missingShortCode = false;
    for (final _ValueRow row in _valueRows) {
      final String v = row.value.text.trim();
      final String sc = row.shortCode.text.trim();
      if (v.isEmpty) continue; // blank rows dropped
      if (sc.isEmpty) {
        missingShortCode = true; // a filled value must carry a short code
        continue;
      }
      values.add(AttributeValueInput(
        id: row.id,
        value: v,
        shortCode: sc,
        colorCode: row.colorCode,
        imagePath: row.imagePath,
        imageUrl: row.imageUrl,
      ));
    }

    if (missingShortCode) {
      showMessage(context, getTranslatedValue(context, shortCodeRequiredLabel),
          MessageType.warning);
      return;
    }
    if (values.isEmpty) {
      showMessage(context, getTranslatedValue(context, valueRequiredLabel),
          MessageType.warning);
      return;
    }

    final Map<String, String> translations = {};
    for (final entry in _nameControllers.entries) {
      translations[entry.key] = entry.value.text.trim();
    }

    final res = await context.read<AttributeManageCubit>().saveAttribute(
          isEdit: _isEdit,
          id: widget.attribute?.id,
          type: _type,
          status: _active,
          translations: translations,
          values: values,
          categoryIds: _selectedCategoryIds.toList(),
          // Create always syncs; edit only when the seller changed categories,
          // since the current assignment can't be pre-ticked (list omits ids).
          syncCategories: !_isEdit || _categoriesTouched,
        );

    if (!mounted) return;
    showMessage(context, res.message,
        res.ok ? MessageType.success : MessageType.warning);
    if (res.ok) Navigator.pop(context, true);
  }
}
