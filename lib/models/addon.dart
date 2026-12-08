/// Seller-owned add-on groups (food module only) — "Extra cheese", "Choose
/// your crust". Mirrors [Attribute] / [CustomField]: [AddonGroup.isMine] gates
/// whether the seller can edit/delete a row, a null [AddonGroup.seller]
/// meaning a global (admin-created) group.
///
/// One divergence from both siblings: an option's name is translated
/// per-language same as the group's, but its `price` is not — the live
/// `/seller/addons/update` capture carries `price` once per option, outside
/// `translations`, confirmed 2026-09-05.
library;

/// The seller who owns a group, or the value backing [AddonGroup.isMine] when
/// non-null. Null on the wire (and here) for a global admin-created group.
class AddonSeller {
  final String id;
  final String name;
  final String storeName;
  final String email;

  const AddonSeller({
    required this.id,
    required this.name,
    required this.storeName,
    required this.email,
  });

  factory AddonSeller.fromJson(Map<String, dynamic> json) => AddonSeller(
    id: _readString(json['id']),
    name: _readString(json['name']),
    storeName: _readString(json['store_name']),
    email: _readString(json['email']),
  );
}

/// One selectable choice inside a group ("Extra Cheese", +10).
class AddonOption {
  final String id;
  final String addonGroupId;
  final String name;
  final double price;

  /// Optional, and only meaningful `<= price` — the server rejects (422) a
  /// higher value on save. Null means the seller set no discount, which reads
  /// as "no strike-through", not as zero.
  final double? discountedPrice;
  final bool status;
  final int rowOrder;

  /// language id (`adminLangIdForFcm`) → translated name.
  final Map<String, String> nameByLang;

  const AddonOption({
    required this.id,
    required this.addonGroupId,
    required this.name,
    required this.price,
    this.discountedPrice,
    required this.status,
    required this.rowOrder,
    this.nameByLang = const {},
  });

  factory AddonOption.fromJson(Map<String, dynamic> json) => AddonOption(
    id: _readString(json['id']),
    addonGroupId: _readString(json['addon_group_id']),
    name: _readString(json['name']).isNotEmpty
        ? _readString(json['name'])
        : _readResolved(json['translations'], 'name'),
    price: double.tryParse(json['price'].toString()) ?? 0,
    discountedPrice: double.tryParse(json['discounted_price'].toString()),
    status: _readBool(json['status']),
    rowOrder: int.tryParse(json['row_order'].toString()) ?? 0,
    nameByLang: _readByLang(json['translations'], 'name'),
  );
}

/// One add-on group ("Extra Toppings": pick up to 4).
class AddonGroup {
  final String id;
  final String moduleId;
  final String name;

  /// The group's secondary line ("newdeal" under "Jalepino Dip"). Translated
  /// per-language same as [name], and carried in the same `translations[]`
  /// rows — see [subTitleByLang].
  final String subTitle;

  /// `"free"` or `"paid"`. Whether the group costs anything — the seller picks
  /// it directly on the editor, same as the panel's `Type *` radio, and it
  /// governs whether the options carry prices at all. Stored as its own column
  /// rather than derived, so it is sent as chosen; [derivedType] only fills in
  /// for a row that predates the field.
  final String type;
  final String selectionType; // "single" | "multiple"

  /// Neither a minimum nor a required flag exists any more — `min_select` and
  /// `is_required` were both dropped from the wire, so neither is parsed nor
  /// sent. `max_select: 0` now means unlimited rather than "not set".
  final int maxSelect;
  final bool status;
  final int optionsCount;
  final List<AddonOption> options;

  /// Read straight off `is_mine` — the addon list gained its own flag rather
  /// than continuing to derive ownership from [seller] being present, same
  /// convention as [Attribute.isMine].
  final bool isMine;

  /// The owning seller, or null for a global (admin-created) group. Only
  /// meaningful to show — [isMine] is the field that gates editing.
  final AddonSeller? seller;

  /// language id → translated name, from the `translations[]` array. Seeds the
  /// per-language name tabs on the management edit screen.
  final Map<String, String> nameByLang;

  /// language id → translated sub-title, from the same `translations[]` rows
  /// as [nameByLang]. Kept separately because a save body writes both keys per
  /// language and dropping either one blanks it server-side.
  final Map<String, String> subTitleByLang;

  const AddonGroup({
    required this.id,
    required this.moduleId,
    required this.name,
    this.subTitle = "",
    this.type = typeFree,
    required this.selectionType,
    required this.maxSelect,
    required this.status,
    required this.optionsCount,
    this.options = const [],
    this.isMine = false,
    this.seller,
    this.nameByLang = const {},
    this.subTitleByLang = const {},
  });

  static const String typeFree = "free";
  static const String typePaid = "paid";

  bool get isSingleSelect => selectionType.toLowerCase() == "single";

  /// What [type] would be if read from the prices alone — `paid` when any
  /// option costs something. Only a fallback: the editor seeds its Type picker
  /// with this when a group comes back carrying prices but no (or a stale)
  /// `type`, so an old row opens showing what it actually charges.
  static String derivedTypeFor(Iterable<double> optionPrices) =>
      optionPrices.any((double p) => p > 0) ? typePaid : typeFree;

  /// [derivedTypeFor] over this group's own options.
  String get derivedType =>
      derivedTypeFor(options.map((AddonOption o) => o.price));

  factory AddonGroup.fromJson(Map<String, dynamic> json) {
    final dynamic rawOptions = json['options'];
    return AddonGroup(
      id: _readString(json['id']),
      moduleId: _readString(json['module_id']),
      name: _readString(json['name']).isNotEmpty
          ? _readString(json['name'])
          : _readResolved(json['translations'], 'name'),
      subTitle: _readString(json['sub_title']).isNotEmpty
          ? _readString(json['sub_title'])
          : _readResolved(json['translations'], 'sub_title'),
      type: _readString(json['type']).isNotEmpty
          ? _readString(json['type'])
          : typeFree,
      selectionType: _readString(json['selection_type']).isNotEmpty
          ? _readString(json['selection_type'])
          : "multiple",
      maxSelect: int.tryParse(json['max_select'].toString()) ?? 0,
      status: _readBool(json['status']),
      optionsCount: int.tryParse(json['options_count'].toString()) ?? 0,
      isMine: _readBool(json['is_mine']),
      seller: (json['seller'] is Map<String, dynamic>)
          ? AddonSeller.fromJson(json['seller'] as Map<String, dynamic>)
          : null,
      options: rawOptions is List
          ? rawOptions
                .whereType<Map<String, dynamic>>()
                .map(AddonOption.fromJson)
                .toList()
          : const [],
      nameByLang: _readByLang(json['translations'], 'name'),
      subTitleByLang: _readByLang(json['translations'], 'sub_title'),
    );
  }
}

List<AddonGroup> parseAddonGroupList(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map<String, dynamic>>()
      .map(AddonGroup.fromJson)
      .toList();
}

String _readString(Object? raw) {
  if (raw == null) return "";
  final String value = raw.toString().trim();
  return value == "null" ? "" : value;
}

bool _readBool(Object? raw) {
  final String value = raw.toString().trim().toLowerCase();
  return value == "1" || value == "true" || value == "yes";
}

/// language id → [key] from the `translations[]` array (shared shape between a
/// group's own translations, which carry `name` and `sub_title`, and an
/// option's, which carry only `name`).
///
/// Returns empty for the *resolved* shape (`{lang: "en", name: "…"}`), which is
/// what the backend sends when `Content-Language` is set — it carries a
/// language code, not the numeric `language_id` the save body needs, so there
/// is nothing here that can legitimately be sent back. The management calls
/// avoid that shape (see `getAddonsManageListRepository`); [_readResolved]
/// covers display if one arrives anyway.
///
/// Languages with a blank value are left out rather than mapped to `""`: an
/// absent key means "nothing stored for this language", which is what the
/// editor should show as an empty field either way.
Map<String, String> _readByLang(Object? raw, String key) {
  if (raw is! List) return const {};
  final Map<String, String> out = {};
  for (final Object? row in raw) {
    if (row is! Map) continue;
    final String langId = _readString(row['language_id']);
    final String value = _readString(row[key]);
    if (langId.isEmpty || value.isEmpty) continue;
    out[langId] = value;
  }
  return out;
}

/// Display value for [key] when the top-level column is null — the resolved
/// shape puts it on the translations object instead. Falls back to the first
/// array row carrying one, so a row never renders blank.
String _readResolved(Object? raw, String key) {
  if (raw is Map) return _readString(raw[key]);
  if (raw is List) {
    for (final Object? row in raw) {
      if (row is! Map) continue;
      final String value = _readString(row[key]);
      if (value.isNotEmpty) return value;
    }
  }
  return "";
}
