/// Attribute-based variant system (partner app).
///
/// Replaces the old measurement + stock-unit pair. Admin defines attributes
/// (e.g. Color, Size, Litters) and their values, then assigns attributes to a
/// category. Variants are built from combinations of attribute values.
///
/// Two shapes live here:
///   * [AttributeValue] — one value carried by a variant, parsed from the
///     nested `attribute_values[]` array on product responses (product_by_id,
///     get_products). Authoritative field set, confirmed against the API.
///   * [Attribute] — the category-driven picker source from
///     `products/attributes/get`: an attribute with its selectable [values].
library;

/// One attribute value (e.g. Color=Black, Size=M, "50 KG").
///
/// Field-presence decides the label, not `attribute.type` — so it also works
/// on payloads that omit the nested `attribute` object (color/image → the
/// value name; numeric text → "value shortCode"; descriptive text → value).
class AttributeValue {
  final String id;
  final String attributeId;
  final String value;
  final String? shortCode;
  final String? colorCode;

  /// Raw storage path (`image`) kept for edit round-trips; [imageUrl] is the
  /// absolute URL for display. Either may be null.
  final String? image;
  final String? imageUrl;
  final int sequence;
  final String? attributeName;
  final String? attributeType;

  AttributeValue({
    required this.id,
    required this.attributeId,
    required this.value,
    this.shortCode,
    this.colorCode,
    this.image,
    this.imageUrl,
    this.sequence = 0,
    this.attributeName,
    this.attributeType,
  });

  factory AttributeValue.fromJson(Map<String, dynamic> json) {
    final dynamic attr = json['attribute'];
    final Map<String, dynamic>? attrMap = (attr is Map<String, dynamic>)
        ? attr
        : null;
    final dynamic attrTrans = attrMap?['translations'];
    return AttributeValue(
      id: json['id'].toString(),
      attributeId: json['attribute_id'].toString(),
      value: _clean(json['value']) ?? "",
      shortCode: _clean(json['short_code']),
      colorCode: _clean(json['color_code']),
      image: _clean(json['image']),
      imageUrl: _clean(json['image_url']),
      sequence: int.tryParse(json['sequence'].toString()) ?? 0,
      attributeName:
          _clean(attrMap?['name']) ??
          _clean(
            (attrTrans is Map<String, dynamic>) ? attrTrans['name'] : null,
          ),
      attributeType: _clean(attrMap?['type']),
    );
  }

  /// null-safe string: turns null / "" / "null" into null.
  static String? _clean(dynamic v) {
    if (v == null) return null;
    final s = v.toString();
    return (s.isEmpty || s == "null") ? null : s;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'attribute_id': attributeId,
    'value': value,
    'short_code': shortCode,
    'color_code': colorCode,
    'image': image,
    'image_url': imageUrl,
    'sequence': sequence,
  };

  /// Label for this single value:
  ///   color/image      → the value name ("Black")
  ///   numeric text     → "value shortCode" ("50 KG") — unit-style
  ///   descriptive text → the value alone ("M", "small")
  ///
  /// The short code is only appended to numeric values: for a unit-style
  /// attribute ("50" + "KG") it is the unit and must show; for a descriptive
  /// one ("M" + "M") it would just duplicate the value.
  String get label {
    if (colorCode != null || imageUrl != null) return value;
    final sc = shortCode ?? "";
    if (sc.isNotEmpty && double.tryParse(value) != null) return "$value $sc";
    return value;
  }
}

/// Joins a variant's attribute values into one label, ordered by sequence
/// ("50 KG", "Black • 500"). Empty list → [fallback] (no unit lookup).
String attributeValuesLabel(List<AttributeValue>? values, {String? fallback}) {
  if (values != null && values.isNotEmpty) {
    final sorted = [...values]
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    return sorted.map((e) => e.label).where((e) => e.isNotEmpty).join(" • ");
  }
  final f = fallback;
  return (f != null && f.isNotEmpty && f != "null") ? f : "";
}

/// Parses a raw `attribute_values` json array into a typed list.
List<AttributeValue> parseAttributeValues(dynamic raw) {
  if (raw is List) {
    return raw
        .whereType<Map<String, dynamic>>()
        .map((e) => AttributeValue.fromJson(e))
        .toList();
  }
  return [];
}

/// One attribute from the category-driven picker (`products/attributes/get`),
/// carrying the values the seller can pick from. Also parses the seller-owned
/// management list (`products/attributes`): the same core plus ownership +
/// counts + per-language names, all ignored on the picker path.
class Attribute {
  final String id;

  /// `text` | `color` | `image` — drives how a value renders in the picker.
  final String? type;
  final String? name;
  final List<AttributeValue> values;

  /// Management-only ownership + management state. [isMine] = the seller owns
  /// it (editable/deletable); global (admin) attributes are read-only.
  /// [categoriesCount] / [variantsCount] gate deletion (in-use → blocked).
  final bool isMine;
  final String sellerId;
  final bool status;
  final int categoriesCount;
  final int variantsCount;

  /// language id → translated name, from the `translations[]` array (edit tabs).
  final Map<String, String> nameByLang;

  /// Assigned category ids, present only on the detail response
  /// (`products/attributes?id=X`, from `categories[]`) — empty on the list.
  /// Used to pre-tick the category chips on edit.
  final List<String> categoryIds;

  Attribute({
    required this.id,
    this.type,
    this.name,
    this.values = const [],
    this.isMine = false,
    this.sellerId = "",
    this.status = true,
    this.categoriesCount = 0,
    this.variantsCount = 0,
    this.nameByLang = const {},
    this.categoryIds = const [],
  });

  /// Admin-owned ("global") rather than this seller's. The picker endpoint
  /// (`products/attributes/get`) carries no `is_mine`, but it does carry
  /// `seller_id` — an id on the seller's own rows, `null` on admin ones
  /// (confirmed against the live response 2026-09-08). Global attributes are
  /// being deprecated; sellers create their own.
  bool get isGlobal => sellerId.isEmpty;

  factory Attribute.fromJson(Map<String, dynamic> json) {
    final dynamic trans = json['translations'];
    // Value list arrives under `values`; accept `attribute_values` as a
    // fallback so a shape tweak on the picker endpoint does not blank it out.
    final dynamic rawValues = json['values'] ?? json['attribute_values'];
    return Attribute(
      id: json['id'].toString(),
      type: AttributeValue._clean(json['type']),
      name:
          AttributeValue._clean(json['name']) ??
          AttributeValue._clean(
            (trans is Map) ? trans['name'] : null,
          ),
      values: _parsePickerValues(rawValues, json['id'], json['type'], trans),
      isMine: _readBool(json['is_mine']),
      sellerId: AttributeValue._clean(json['seller_id']) ?? "",
      status: _readBool(json['status']),
      categoriesCount:
          int.tryParse(json['categories_count'].toString()) ?? 0,
      variantsCount: int.tryParse(json['variants_count'].toString()) ?? 0,
      nameByLang: _readNameByLang(trans),
      categoryIds: _readCategoryIds(json['categories']),
    );
  }

  /// Assigned category ids from the detail response's `categories[]`.
  static List<String> _readCategoryIds(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => AttributeValue._clean(e['id']) ?? "")
        .where((e) => e.isNotEmpty)
        .toList();
  }

  /// True for a value that blocks deletion: assigned to a category or already
  /// used by a variant.
  bool get isInUse => categoriesCount > 0 || variantsCount > 0;

  static bool _readBool(dynamic raw) {
    final String v = raw.toString().trim().toLowerCase();
    return v == "1" || v == "true" || v == "yes";
  }

  /// language id → name from the `translations[]` array (management edit tabs).
  static Map<String, String> _readNameByLang(dynamic raw) {
    if (raw is! List) return const {};
    final Map<String, String> out = {};
    for (final dynamic row in raw) {
      if (row is! Map) continue;
      final String langId = AttributeValue._clean(row['language_id']) ?? "";
      final String name = AttributeValue._clean(row['name']) ?? "";
      if (langId.isEmpty || name.isEmpty) continue;
      out[langId] = name;
    }
    return out;
  }

  /// Picker values omit the nested `attribute` object (it is the parent), so
  /// synthesize one from the parent's id/type/name onto each map before
  /// parsing — [AttributeValue.fromJson] then fills attributeName/type as usual.
  static List<AttributeValue> _parsePickerValues(
    dynamic raw,
    dynamic attrId,
    dynamic attrType,
    dynamic attrTrans,
  ) {
    if (raw is! List) return const [];
    final Map<String, dynamic> parent = {
      'id': attrId,
      'type': attrType,
      if (attrTrans is Map<String, dynamic>) 'translations': attrTrans,
    };
    return raw.whereType<Map<String, dynamic>>().map((e) {
      final merged = Map<String, dynamic>.from(e);
      merged.putIfAbsent('attribute_id', () => attrId);
      merged.putIfAbsent('attribute', () => parent);
      return AttributeValue.fromJson(merged);
    }).toList();
  }
}
