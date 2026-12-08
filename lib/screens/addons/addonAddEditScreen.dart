import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocBuilder;
import 'package:project/helper/utils/generalImports.dart';

/// One option row on the editor. Unlike the group name (and unlike custom
/// fields' shared options), each option's name is independently translated —
/// switching the language tab swaps the visible controller for every option
/// row, same as it does for the group name field. Price is shared across
/// languages (it is not part of `translations` on the wire).
///
/// Whether this row costs anything is not its own decision — the group's Type
/// picker settles it for every option at once, same as the panel. These
/// controllers keep whatever was typed while Paid was selected, so switching to
/// Free and back returns the amounts rather than clearing them; what actually
/// ships is decided at save time.
class _OptionRow {
  String? id;
  final Map<String, TextEditingController> nameControllers = {};
  final TextEditingController priceController;

  /// Optional and paid-only — a discount on a free option has nothing to
  /// discount from. Left blank for "no discount", not defaulted to 0, since 0
  /// would print as a real (and wrong) struck-through price on the customer
  /// side.
  final TextEditingController discountedPriceController;

  _OptionRow({this.id, double price = 0, double? discountedPrice})
      : priceController = TextEditingController(
          text: price <= 0 ? "" : _formatPrice(price),
        ),
        discountedPriceController = TextEditingController(
          text: discountedPrice == null ? "" : _formatPrice(discountedPrice),
        );

  /// What is in the price box, before the group's Type is applied — a free
  /// group sends 0 regardless.
  double get typedPrice => double.tryParse(priceController.text.trim()) ?? 0;

  /// Null when the field was left blank, which is "no discount" rather than a
  /// discount of 0.
  double? get typedDiscountedPrice {
    final String text = discountedPriceController.text.trim();
    return text.isEmpty ? null : double.tryParse(text);
  }

  void dispose() {
    for (final c in nameControllers.values) {
      c.dispose();
    }
    priceController.dispose();
    discountedPriceController.dispose();
  }
}

/// Whole amounts show without a trailing `.0`, which is how the panel renders
/// them.
String _formatPrice(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : value.toString();

/// Create or edit one seller-owned add-on group (food module only): name and
/// each option's name per system language, Free/Paid type, selection type, a
/// max selection count (multi-select only; 0 = unlimited), and — for a paid
/// group — a price per option plus an optional discounted price.
/// Mirrors [CustomFieldAddEditScreen]'s language-tab structure; options
/// additionally carry a price and their own per-language name rather than one
/// shared text.
class AddonAddEditScreen extends StatefulWidget {
  /// null = create; non-null = edit that group.
  final AddonGroup? addon;

  const AddonAddEditScreen({super.key, this.addon});

  @override
  State<AddonAddEditScreen> createState() => _AddonAddEditScreenState();
}

class _AddonAddEditScreenState extends State<AddonAddEditScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  bool _ready = false;
  bool get _isEdit => widget.addon != null;

  String _type = AddonGroup.typeFree;
  String _selectionType = "single";
  bool _active = true;
  int _maxSelect = 1;

  List<LanguageListData> _languages = [];
  String _defaultLangId = "";
  int _selectedLangIndex = 0;

  /// language id → group name controller.
  final Map<String, TextEditingController> _nameControllers = {};

  /// language id → group sub-title controller. Optional in every language,
  /// including the default one, but always sent: the save body writes `name`
  /// and `sub_title` together per language, and omitting the key blanks what
  /// is stored.
  final Map<String, TextEditingController> _subTitleControllers = {};

  final List<_OptionRow> _options = [];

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
    LanguageListData? def;
    for (final LanguageListData l in _languages) {
      if (l.isDefault == 1 || l.isDefault == true || l.isDefault == "1") {
        def = l;
        break;
      }
    }
    def ??= _languages.isNotEmpty ? _languages.first : null;
    _defaultLangId = def != null ? _langIdOf(def) : "";

    final AddonGroup? a = widget.addon;
    if (a != null) {
      // Both pickers compare against lowercase constants, and a value that
      // matches neither segment would draw the row with nothing selected and
      // hide Max Selections on a group that is actually multi-select.
      //
      // A group saved before `type` existed comes back `free` while still
      // carrying prices; reading those keeps the picker honest about what the
      // group charges rather than silently offering to zero it on next save.
      _type = a.type.toLowerCase() == AddonGroup.typePaid
          ? AddonGroup.typePaid
          : a.derivedType;
      _selectionType = a.selectionType.toLowerCase() == "multiple"
          ? "multiple"
          : "single";
      _active = a.status;
      _maxSelect = a.maxSelect;
    }

    for (final LanguageListData lang in _languages) {
      final String id = _langIdOf(lang);
      String initialName = "";
      String initialSubTitle = "";
      if (a != null) {
        initialName = a.nameByLang[id] ?? (id == _defaultLangId ? a.name : "");
        initialSubTitle =
            a.subTitleByLang[id] ?? (id == _defaultLangId ? a.subTitle : "");
      }
      _nameControllers[id] = TextEditingController(text: initialName);
      _subTitleControllers[id] = TextEditingController(text: initialSubTitle);
    }

    if (a != null && a.options.isNotEmpty) {
      for (final AddonOption o in a.options) {
        final _OptionRow row = _OptionRow(
          id: o.id,
          price: o.price,
          discountedPrice: o.discountedPrice,
        );
        for (final LanguageListData lang in _languages) {
          final String id = _langIdOf(lang);
          final String initial =
              o.nameByLang[id] ?? (id == _defaultLangId ? o.name : "");
          row.nameControllers[id] = TextEditingController(text: initial);
        }
        _options.add(row);
      }
    } else {
      _addOptionRow();
    }
  }

  void _addOptionRow() {
    final _OptionRow row = _OptionRow();
    for (final LanguageListData lang in _languages) {
      row.nameControllers[_langIdOf(lang)] = TextEditingController();
    }
    setState(() => _options.add(row));
  }

  @override
  void dispose() {
    for (final c in _nameControllers.values) {
      c.dispose();
    }
    for (final c in _subTitleControllers.values) {
      c.dispose();
    }
    for (final o in _options) {
      o.dispose();
    }
    super.dispose();
  }

  bool get _isSingleSelect => _selectionType == "single";

  bool get _isPaid => _type == AddonGroup.typePaid;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: getAppBar(
        context: context,
        title: CustomTextLabel(
          jsonKey: _isEdit ? editAddonLabel : addAddonLabel,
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
                  getSizedBox(height: 12),
                  _subTitleField(),
                  getSizedBox(height: 16),
                  _typeRow(),
                  getSizedBox(height: 16),
                  _selectionTypeRow(),
                  if (!_isSingleSelect) ...[
                    getSizedBox(height: 8),
                    _maxSelectField(),
                  ],
                  getSizedBox(height: 16),
                  _optionsEditor(),
                  getSizedBox(height: 8),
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

  String get _currentLangId => _languages.isNotEmpty
      ? _langIdOf(_languages[_selectedLangIndex])
      : _defaultLangId;

  Widget _nameField() {
    final String langId = _currentLangId;
    final bool isDefault = langId == _defaultLangId;
    return editBoxWidget(
      context: context,
      edtController: _nameControllers[langId]!,
      // Only the default language name is required; others may be left blank.
      validationFunction: (String v) => isDefault
          ? emptyValidation(v, getTranslatedValue(context, fieldIsRequiredLabel))
          : null,
      label:
          getTranslatedValue(context, addonNameLabel) + (isDefault ? " *" : ""),
      inputType: TextInputType.text,
      maxlines: 1,
    );
  }

  /// Optional in every language — a group with no secondary line is ordinary,
  /// so this is never required, not even on the default language.
  Widget _subTitleField() {
    return editBoxWidget(
      context: context,
      edtController: _subTitleControllers[_currentLangId]!,
      validationFunction: (String v) => null,
      label: getTranslatedValue(context, addonSubTitleLabel),
      inputType: TextInputType.text,
      maxlines: 1,
    );
  }

  /// Free / Paid for the whole group, as on the panel. Paid is what puts a
  /// price box on every option row; switching back to Free hides them and sends
  /// 0, so the two can never disagree.
  Widget _typeRow() {
    return _segmentedRow(
      labelKey: addonTypeLabel,
      required: true,
      segments: <({String value, String jsonKey})>[
        (value: AddonGroup.typeFree, jsonKey: addonOptionFreeLabel),
        (value: AddonGroup.typePaid, jsonKey: addonOptionPaidLabel),
      ],
      selected: _type,
      onSelected: (String value) => setState(() => _type = value),
    );
  }

  Widget _selectionTypeRow() {
    return _segmentedRow(
      labelKey: addonSelectionTypeLabel,
      segments: <({String value, String jsonKey})>[
        (value: "single", jsonKey: addonSelectionSingleLabel),
        (value: "multiple", jsonKey: addonSelectionMultipleLabel),
      ],
      selected: _selectionType,
      onSelected: (String value) => setState(() {
        _selectionType = value;
        if (value == "single") _maxSelect = 1;
      }),
    );
  }

  Widget _segmentedRow({
    required String labelKey,
    required List<({String value, String jsonKey})> segments,
    required String selected,
    required ValueChanged<String> onSelected,
    bool required = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomTextLabel(
              jsonKey: labelKey,
              style: TextStyle(
                color: ColorsRes.mainTextColor,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (required)
              CustomTextLabel(
                text: " *",
                style: TextStyle(color: ColorsRes.appColorRed, fontSize: 14),
              ),
          ],
        ),
        getSizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: ColorsRes.appColor, width: 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: segments
                .map(
                  (({String value, String jsonKey}) s) => Expanded(
                    child: _segment(
                      s.value,
                      s.jsonKey,
                      selected == s.value,
                      onSelected,
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }

  Widget _segment(
    String value,
    String jsonKey,
    bool selected,
    ValueChanged<String> onSelected,
  ) {
    return InkWell(
      onTap: () => onSelected(value),
      child: Ink(
        color: selected ? ColorsRes.appColor : Theme.of(context).cardColor,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? const Color(0xff3B3B3B)
                      : const Color(0xff767676),
                  width: selected ? 3.5 : 1.5,
                ),
                color: selected ? ColorsRes.appColor : Colors.transparent,
              ),
            ),
            getSizedBox(width: 8),
            Flexible(
              child: CustomTextLabel(
                jsonKey: jsonKey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected
                    ? ColorsRes.appColorWhite
                    : ColorsRes.mainTextColor,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The only selection-count field left — `min_select` is gone from the wire
  /// entirely. `0` here now means unlimited rather than "not set".
  Widget _maxSelectField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepperField(maxSelectLabel, _maxSelect, (v) {
          setState(() => _maxSelect = v);
        }),
        CustomTextLabel(
          jsonKey: maxSelectUnlimitedHintLabel,
          style: TextStyle(color: ColorsRes.subTitleTextColor, fontSize: 11),
        ),
      ],
    );
  }

  Widget _stepperField(String jsonKey, int value, ValueChanged<int> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextLabel(
          jsonKey: jsonKey,
          style: TextStyle(color: ColorsRes.subTitleTextColor, fontSize: 12),
        ),
        Row(
          children: [
            IconButton(
              onPressed: value > 0 ? () => onChanged(value - 1) : null,
              icon: const Icon(Icons.remove_circle_outline),
              color: ColorsRes.appColor,
            ),
            CustomTextLabel(
              text: value.toString(),
              style: TextStyle(
                color: ColorsRes.mainTextColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            IconButton(
              onPressed: () => onChanged(value + 1),
              icon: const Icon(Icons.add_circle_outline),
              color: ColorsRes.appColor,
            ),
          ],
        ),
      ],
    );
  }

  Widget _optionsEditor() {
    final String langId = _currentLangId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextLabel(
          jsonKey: fieldOptionsLabel,
          style: TextStyle(color: ColorsRes.mainTextColor),
        ),
        getSizedBox(height: 6),
        ...List.generate(_options.length, (i) {
          final _OptionRow row = _options[i];
          final bool isDefault = langId == _defaultLangId;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: editBoxWidget(
                        context: context,
                        edtController: row.nameControllers[langId]!,
                        validationFunction: (String v) => isDefault
                            ? emptyValidation(
                                v,
                                getTranslatedValue(
                                    context, fieldIsRequiredLabel),
                              )
                            : null,
                        label:
                            getTranslatedValue(context, addonOptionNameLabel) +
                                (isDefault ? " *" : ""),
                        inputType: TextInputType.text,
                        maxlines: 1,
                      ),
                    ),
                    IconButton(
                      onPressed: _options.length > 1
                          ? () => setState(() {
                                _options.removeAt(i).dispose();
                              })
                          : null,
                      icon: Icon(
                        Icons.remove_circle_outline,
                        color: _options.length > 1
                            ? ColorsRes.appColorRed
                            : ColorsRes.grey,
                      ),
                    ),
                  ],
                ),
                // Paid groups only. A free group has nothing to price, and a
                // discount would have nothing to discount from — matching the
                // panel, which shows the option name alone under Free.
                if (_isPaid) ...[
                  getSizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(child: _priceField(row)),
                      getSizedBox(width: 8),
                      Expanded(child: _discountedPriceField(row)),
                      // Keeps these fields aligned with the name field above,
                      // whose trailing delete button takes the same width.
                      SizedBox(width: kMinInteractiveDimension),
                    ],
                  ),
                ],
              ],
            ),
          );
        }),
        InkWell(
          onTap: _addOptionRow,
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

  /// Required once the group is Paid — a paid group whose option costs nothing
  /// is the Free case, and the picker above is where that is said.
  Widget _priceField(_OptionRow row) {
    return editBoxWidget(
      context: context,
      edtController: row.priceController,
      validationFunction: (String v) {
        final double? parsed = double.tryParse(v.trim());
        if (parsed == null || parsed <= 0) {
          return getTranslatedValue(context, addonPriceRequiredLabel);
        }
        return null;
      },
      label: getTranslatedValue(context, addonOptionPriceLabel),
      inputType: const TextInputType.numberWithOptions(decimal: true),
      maxlines: 1,
    );
  }

  /// Optional. Blank is valid (no discount); typed and over the price is
  /// rejected client-side rather than left to the server's 422, since the
  /// seller is looking straight at both fields when it happens.
  Widget _discountedPriceField(_OptionRow row) {
    return editBoxWidget(
      context: context,
      edtController: row.discountedPriceController,
      validationFunction: (String v) {
        if (v.trim().isEmpty) return null;
        final double? parsed = double.tryParse(v.trim());
        if (parsed == null) {
          return getTranslatedValue(context, addonPriceRequiredLabel);
        }
        if (parsed > row.typedPrice) {
          return getTranslatedValue(context, addonDiscountedPriceInvalidLabel);
        }
        return null;
      },
      label: getTranslatedValue(context, addonOptionDiscountedPriceLabel),
      inputType: const TextInputType.numberWithOptions(decimal: true),
      maxlines: 1,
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
          activeThumbColor: ColorsRes.appColor,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _saveButton() {
    return BlocBuilder<AddonManageCubit, AddonManageState>(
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
      // A blank required field on a non-selected language tab still needs
      // surfacing.
      return;
    }

    final Map<String, String> nameByLang = {
      for (final entry in _nameControllers.entries)
        entry.key: entry.value.text.trim(),
    };

    final Map<String, String> subTitleByLang = {
      for (final entry in _subTitleControllers.entries)
        entry.key: entry.value.text.trim(),
    };

    final List<AddonOptionInput> options = _options.map((row) {
      return AddonOptionInput(
        id: row.id,
        nameByLang: {
          for (final entry in row.nameControllers.entries)
            entry.key: entry.value.text.trim(),
        },
        // A free group zeroes every option here rather than relying on the
        // hidden price boxes being empty — they still hold whatever was typed
        // before the seller switched the group to Free.
        price: _isPaid ? row.typedPrice : 0,
        discountedPrice: _isPaid ? row.typedDiscountedPrice : null,
      );
    }).toList();

    final res = await context.read<AddonManageCubit>().saveAddon(
          isEdit: _isEdit,
          id: widget.addon?.id,
          nameByLang: nameByLang,
          subTitleByLang: subTitleByLang,
          type: _type,
          selectionType: _selectionType,
          maxSelect: _isSingleSelect ? 1 : _maxSelect,
          status: _active,
          options: options,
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
