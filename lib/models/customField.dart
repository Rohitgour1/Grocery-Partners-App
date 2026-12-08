/// Admin-defined custom fields (seller app port of the customer-app model).
///
/// Two halves live here:
///
/// * [CustomField] — a *definition* from
///   `GET {hostUrl}api/custom_fields/list?module=…`. It says what to render
///   (label, input type, options) and whether it is mandatory.
/// * [CustomFieldValues] — the *values* a record carries. Every response that
///   can hold custom data (product, seller, delivery boy) ships a
///   `custom_field_values` object keyed by the definition id, e.g. `{"2": "x"}`.
///
/// Definitions and values are separate calls, so a value is only renderable
/// once the matching definition has loaded — see [CustomFieldValues.resolve].
///
/// [CustomField.fromJson] accepts every spelling the backend plausibly uses
/// (`name`/`title`/`label`, `is_required`/`required`, options as a list, a
/// JSON string or a comma list), matching the customer-app reference model.
library;

import 'dart:convert';

enum CustomFieldType {
  text,
  number,
  textarea,
  dropdown,
  radio,
  checkbox,
  date,
  file;

  /// Values needing a `custom_field_file_<id>` multipart part rather than an
  /// entry in the `custom_field_values` JSON.
  bool get isFile => this == CustomFieldType.file;

  /// Values the user picks from [CustomField.options] instead of typing.
  bool get isChoice =>
      this == CustomFieldType.dropdown ||
      this == CustomFieldType.radio ||
      this == CustomFieldType.checkbox;

  /// The value the save/list API uses for this type.
  String get apiValue {
    switch (this) {
      case CustomFieldType.text:
        return "text";
      case CustomFieldType.number:
        return "number";
      case CustomFieldType.textarea:
        return "textarea";
      case CustomFieldType.dropdown:
        return "dropdown";
      case CustomFieldType.radio:
        return "radio";
      case CustomFieldType.checkbox:
        return "checkbox";
      case CustomFieldType.date:
        return "date";
      case CustomFieldType.file:
        return "file";
    }
  }

  /// en.json key for the human label of this type (management dropdown + chip).
  String get labelKey {
    switch (this) {
      case CustomFieldType.text:
        return "cf_type_text";
      case CustomFieldType.number:
        return "cf_type_number";
      case CustomFieldType.textarea:
        return "cf_type_textarea";
      case CustomFieldType.dropdown:
        return "cf_type_dropdown";
      case CustomFieldType.radio:
        return "cf_type_radio";
      case CustomFieldType.checkbox:
        return "cf_type_checkbox";
      case CustomFieldType.date:
        return "cf_type_date";
      case CustomFieldType.file:
        return "cf_type_file";
    }
  }

  static CustomFieldType parse(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case "number":
      case "numeric":
        return CustomFieldType.number;
      case "textarea":
      case "text_area":
        return CustomFieldType.textarea;
      case "dropdown":
      case "select":
        return CustomFieldType.dropdown;
      case "radio":
        return CustomFieldType.radio;
      case "checkbox":
      case "multi_select":
        return CustomFieldType.checkbox;
      case "date":
      case "datetime":
        return CustomFieldType.date;
      case "file":
      case "image":
        return CustomFieldType.file;
      default:
        return CustomFieldType.text;
    }
  }
}

class CustomFieldList {
  final List<CustomField> fields;

  const CustomFieldList({required this.fields});

  CustomFieldList.fromJson(Map<String, dynamic> json)
      : fields = (json['data'] is List
            ? (json['data'] as List)
                .whereType<Map>()
                .map((e) => CustomField.fromJson(Map.from(e)))
                .toList()
            : <CustomField>[])
          ..sort((a, b) => a.sequence.compareTo(b.sequence));
}

class CustomField {
  final String id;
  final String name;
  final CustomFieldType type;
  final bool isRequired;
  final String defaultValue;

  /// Choices for dropdown / radio / checkbox fields. Empty for every other
  /// type, so a definition that claims to be a dropdown but carries no options
  /// falls back to a plain text input — see `CustomFieldsForm`.
  final List<String> options;

  final int sequence;

  /// Ownership + management state, only meaningful on the management list.
  ///
  /// [isMine] is the server's own flag: true when this seller owns the field
  /// (editable + deletable), false for a global/admin field ("Managed by
  /// admin", read-only). [sellerId] is the owning seller (empty for global),
  /// [status] the active toggle, [module] the record type it applies to
  /// (product / seller / delivery_boy). Rendering forms ignore all four.
  final bool isMine;
  final String sellerId;
  final bool status;
  final String module;

  /// language id → translated name, from the `translations[]` array. Empty on
  /// the render path (only management edit needs it, to seed the per-language
  /// name tabs). Keyed by string id to match the save body's `translations`.
  final Map<String, String> nameByLang;

  const CustomField({
    required this.id,
    required this.name,
    required this.type,
    required this.isRequired,
    required this.defaultValue,
    required this.options,
    required this.sequence,
    this.isMine = false,
    this.sellerId = "",
    this.status = true,
    this.module = "",
    this.nameByLang = const {},
  });

  CustomField.fromJson(Map<String, dynamic> json)
      : id = json['id'].toString(),
        name = _readName(json),
        type = CustomFieldType.parse(json['type']?.toString()),
        isRequired = _readBool(json['is_required'] ?? json['required']),
        isMine = _readBool(json['is_mine']),
        sellerId = _readString(json['seller_id']),
        status = _readBool(json['status']),
        module = _readString(json['module']),
        nameByLang = _readNameByLang(json['translations']),
        defaultValue = _readString(json['default_value'] ?? json['default']),
        // The top-level `options` is null on every definition the live endpoint
        // returns; the choices sit on the translation row beside the translated
        // name. Both are read, top level first.
        options = _readOptions(
          json['options'] ??
              json['values'] ??
              json['field_values'] ??
              _firstTranslation(json)?['options'],
        ),
        // `sort_order` is what the live endpoint sends.
        sequence = int.tryParse(
              (json['sort_order'] ?? json['sequence'] ?? json['row_order'] ?? 0)
                  .toString(),
            ) ??
            0;

  /// Whether this definition can be rendered at all. A field with no label is
  /// unusable — the user would be asked to fill in a blank.
  bool get isRenderable => name.isNotEmpty;

  /// Multipart part name for a file field's upload.
  String get fileParamName => "custom_field_file_$id";

  static String _readName(Map<String, dynamic> json) {
    final String name =
        _readString(json['name'] ?? json['title'] ?? json['label']);
    if (name.isNotEmpty) return name;

    // Fallback only. `translations` is a list — one row per language_id — and
    // the server already resolves the top-level `name` for the requested
    // language, so the first row is a last resort.
    return _readString(_firstTranslation(json)?['name']);
  }

  /// language id → name from the `translations[]` array. Rows without a
  /// language id or name are skipped. Used to seed the per-language name tabs
  /// on the management edit screen.
  static Map<String, String> _readNameByLang(Object? raw) {
    if (raw is! List) return const {};
    final Map<String, String> out = {};
    for (final Object? row in raw) {
      if (row is! Map) continue;
      final String langId = _readString(row['language_id']);
      final String name = _readString(row['name']);
      if (langId.isEmpty || name.isEmpty) continue;
      out[langId] = name;
    }
    return out;
  }

  /// The first translation row, whatever shape `translations` arrives in.
  static Map<String, dynamic>? _firstTranslation(Map<String, dynamic> json) {
    final Object? translations = json['translations'];
    if (translations is List) {
      final Iterable<Map> rows = translations.whereType<Map>();
      if (rows.isEmpty) return null;
      return Map<String, dynamic>.from(rows.first);
    }
    if (translations is Map) return Map<String, dynamic>.from(translations);
    return null;
  }

  static String _readString(Object? raw) {
    if (raw == null) return "";
    final String value = raw.toString().trim();
    return value == "null" ? "" : value;
  }

  static bool _readBool(Object? raw) {
    final String value = raw.toString().trim().toLowerCase();
    return value == "1" || value == "true" || value == "yes";
  }

  /// Options arrive as a list of strings, a list of `{id,value}` maps, a
  /// JSON-encoded list, or a comma-separated string depending on how the admin
  /// panel stored them. Normalise all four to a list of display strings.
  static List<String> _readOptions(Object? raw) {
    if (raw == null) return const [];

    if (raw is List) {
      return raw
          .map((e) {
            if (e is Map) {
              return _readString(e['value'] ?? e['name'] ?? e['label']);
            }
            return _readString(e);
          })
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }

    final String value = _readString(raw);
    if (value.isEmpty) return const [];

    // A JSON list that arrived as a string, e.g. `["4GB","8GB"]`.
    if (value.startsWith("[")) {
      try {
        final dynamic decoded = jsonDecode(value);
        if (decoded is List) return _readOptions(decoded);
      } catch (_) {
        // Not JSON after all — fall through to the comma split.
      }
    }

    return value
        .split(",")
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
  }
}

/// The `custom_field_values` object on a product / seller / delivery boy, plus
/// the helpers for turning it back into something displayable or postable.
class CustomFieldValues {
  /// Definition id → stored value. Values stay `dynamic`: a checkbox field
  /// stores a list, everything else a scalar.
  final Map<String, dynamic> values;

  const CustomFieldValues(this.values);

  static const CustomFieldValues empty = CustomFieldValues({});

  bool get isEmpty => values.isEmpty;

  bool get isNotEmpty => values.isNotEmpty;

  /// Read `custom_field_values` off any response body. It is absent on older
  /// builds, `null` or `{}` when unset, and occasionally a JSON string rather
  /// than an object, so all four are accepted.
  factory CustomFieldValues.fromJson(Object? raw) {
    if (raw is Map) {
      return CustomFieldValues(
        raw.map((key, value) => MapEntry(key.toString(), value)),
      );
    }
    if (raw is List) {
      final Map<String, dynamic> values = {};
      for (final Object? row in raw) {
        if (row is! Map) continue;
        final String id = row['id']?.toString() ?? "";
        // A definition the record left blank still ships, with a null value.
        // Storing it would make `isNotEmpty` true for a record with nothing
        // filled in, which is what decides whether a form re-seeds.
        if (id.isEmpty || row['value'] == null) continue;
        values[id] = row['value'];
      }
      return CustomFieldValues(values);
    }
    if (raw is String && raw.trim().startsWith("{")) {
      try {
        final dynamic decoded = jsonDecode(raw);
        if (decoded is Map) return CustomFieldValues.fromJson(decoded);
      } catch (_) {
        // Malformed — treat as unset rather than throwing mid-parse.
      }
    }
    return empty;
  }

  /// Stored values off a record body, whichever key this endpoint uses.
  ///
  /// The seller and delivery-boy endpoints still answer with the flat
  /// `custom_field_values` map, but `customer/user_details` moved to
  /// `custom_fields` — the definitions with each `value` merged in — on
  /// 2026-08-18, so this app is read against both in case the same migration
  /// reaches it.
  factory CustomFieldValues.fromRecord(Map<String, dynamic> json) {
    final Object? flat = json['custom_field_values'];
    if (flat != null) return CustomFieldValues.fromJson(flat);
    return CustomFieldValues.fromJson(json['custom_fields']);
  }

  Map<String, dynamic> toJson() => values;

  dynamic operator [](String fieldId) => values[fieldId];

  /// Pair each stored value with its definition, dropping values whose
  /// definition has not loaded (or was deleted in the admin panel) and
  /// definitions the record left blank. Ordered by [CustomField.sequence].
  List<ResolvedCustomField> resolve(List<CustomField> definitions) {
    final List<ResolvedCustomField> resolved = [];

    for (final CustomField field in definitions) {
      final String display = displayValue(values[field.id]);
      if (display.isEmpty) continue;
      resolved.add(ResolvedCustomField(field: field, value: display));
    }

    return resolved;
  }

  /// Flatten a stored value for display. Checkbox fields hold a list; file
  /// fields hold a storage path, shown as-is by callers that cannot render it.
  static String displayValue(Object? raw) {
    if (raw == null) return "";
    if (raw is List) {
      return raw
          .map((e) => e?.toString().trim() ?? "")
          .where((e) => e.isNotEmpty && e != "null")
          .join(", ");
    }
    final String value = raw.toString().trim();
    return value == "null" ? "" : value;
  }
}

/// A stored value joined to the definition that describes it.
class ResolvedCustomField {
  final CustomField field;
  final String value;

  const ResolvedCustomField({required this.field, required this.value});
}
