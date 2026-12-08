import 'package:project/helper/utils/generalImports.dart';

/// Multi-module store type (Grocery, Pharmacy, ...) from the `modules` API.
///
/// Used by seller registration so a new seller can pick which module their
/// store belongs to. The choice is permanent once registration completes
/// (backend scopes all of that seller's data by this module thereafter).
///
/// Defensive on `translations`: the modules API returns it as an ARRAY
/// `[{language_id, name}]`, but other APIs use an OBJECT `{lang, name}`. This
/// parses either shape so the model survives backend changes.
class ModulesResponse {
  final String status;
  final String message;
  final List<ModuleModel> data;

  ModulesResponse({
    required this.status,
    required this.message,
    required this.data,
  });

  factory ModulesResponse.fromJson(Map<String, dynamic> json) {
    final rawList = json[ApiAndParams.data];
    return ModulesResponse(
      status: json[ApiAndParams.status]?.toString() ?? "0",
      message: json[ApiAndParams.message]?.toString() ?? "",
      data: rawList is List
          ? rawList
              .map((e) => ModuleModel.fromJson(e as Map<String, dynamic>))
              .toList()
          : <ModuleModel>[],
    );
  }
}

class ModuleModel {
  final int id;
  final String name;
  final String description;
  final String imageUrl;
  final int status;
  final int sort;

  ModuleModel({
    required this.id,
    required this.name,
    required this.description,
    required this.imageUrl,
    required this.status,
    required this.sort,
  });

  bool get isActive => status == 1;

  factory ModuleModel.fromJson(Map<String, dynamic> json) {
    final translation = _parseTranslation(json["translations"]);

    return ModuleModel(
      id: int.tryParse(json[ApiAndParams.id]?.toString() ?? "") ?? 0,
      // prefer localized translation; fall back to the top-level name field
      name: (translation["name"] ?? "").isNotEmpty
          ? translation["name"]!
          : (json[ApiAndParams.name]?.toString() ?? ""),
      description: translation["description"] ?? "",
      imageUrl: json[ApiAndParams.imageUrl]?.toString() ?? "",
      status: int.tryParse(json[ApiAndParams.status]?.toString() ?? "") ?? 0,
      // `sort`/`row_order` ordering; default 0 falls back to id ordering
      sort: int.tryParse(
              (json["sort"] ?? json["row_order"])?.toString() ?? "") ??
          0,
    );
  }

  /// Returns {name, description} regardless of whether `translations` is an
  /// array (modules API) or an object (other APIs).
  static Map<String, String> _parseTranslation(dynamic translations) {
    if (translations is Map) {
      return {
        "name": translations[ApiAndParams.name]?.toString() ?? "",
        "description": translations[ApiAndParams.description]?.toString() ?? "",
      };
    }

    if (translations is List && translations.isNotEmpty) {
      final currentLangId =
          Constant.session.getData(SessionManager.keySelectedLanguageId);

      Map<String, dynamic>? picked;
      // prefer the translation matching the seller's selected language
      for (final t in translations) {
        if (t is Map &&
            t[ApiAndParams.languageId]?.toString() == currentLangId &&
            currentLangId.trim().isNotEmpty) {
          picked = t.cast<String, dynamic>();
          break;
        }
      }
      // fall back to the first available translation
      picked ??= (translations.first is Map)
          ? (translations.first as Map).cast<String, dynamic>()
          : null;

      if (picked != null) {
        return {
          "name": picked[ApiAndParams.name]?.toString() ?? "",
          "description": picked[ApiAndParams.description]?.toString() ?? "",
        };
      }
    }

    return {"name": "", "description": ""};
  }
}
