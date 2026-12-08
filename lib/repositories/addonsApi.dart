import 'package:project/helper/utils/generalImports.dart';

/// Seller-owned add-on group management (food module only). Every op sits
/// under `…/api/seller/addons…` and takes/returns plain JSON — no files, so
/// these are `sendApiJsonRequest` calls rather than multipart like attributes.

/// One page of the seller's add-on groups (their own + global admin ones,
/// including inactive — the management list, not the render path). Returns
/// the decoded body ({status, data[], total}); the provider parses it.
///
/// Sent WITHOUT `Content-Language` deliberately. With that header the backend
/// resolves each name to the caller's language and answers
/// `translations: {lang: "en", name: "…"}` with a null top-level `name`; the
/// save/update bodies key translations by numeric `language_id` (46/106), so a
/// screen fed the resolved shape has no ids to send back and would blank every
/// other language on save. Omitting it returns the full `translations[]` array
/// *and* the resolved `name`, which is what this screen needs.
Future<Map<String, dynamic>> getAddonsManageListRepository({
  required int page,
  int perPage = 10,
  String filter = "",
}) async {
  final dynamic response = await sendApiRequest(
    apiName: "${Constant.hostUrl}${ApiAndParams.apiAddonsList}",
    params: {
      ApiAndParams.page: page.toString(),
      ApiAndParams.perPage: perPage.toString(),
      ApiAndParams.filter: filter,
    },
    isPost: false,
    skipContentLanguage: true,
  );
  if (response == null ||
      response is! String ||
      !response.trim().startsWith("{")) {
    throw Exception("Failed to load add-ons");
  }
  return json.decode(response);
}

/// Create (isEdit false) or edit (isEdit true, [body] carries `id`) one
/// add-on group. [body] is assembled by the provider — see
/// [AddonManageCubit.saveAddon].
Future<Map<String, dynamic>> saveAddonRepository({
  required Map<String, dynamic> body,
  required bool isEdit,
}) async {
  final dynamic response = await sendApiJsonRequest(
    apiName: "${Constant.hostUrl}${isEdit ? ApiAndParams.apiAddonsUpdate : ApiAndParams.apiAddonsSave}",
    jsonBody: body,
  );
  return _decodeAddonResponse(response);
}

/// Delete a seller-owned add-on group. The server refuses (`status:0` +
/// message) when it is attached to a live product, same as attributes and
/// custom fields — the caller surfaces that.
Future<Map<String, dynamic>> deleteAddonRepository({required String id}) async {
  final dynamic response = await sendApiJsonRequest(
    apiName: "${Constant.hostUrl}${ApiAndParams.apiAddonsDelete}",
    jsonBody: {ApiAndParams.id: id},
  );
  return _decodeAddonResponse(response);
}

/// Add-on group ids already attached to one product, for pre-ticking the
/// picker on edit. `products/product_by_id` — the route the rest of the
/// product-edit screen reads — never returns `addon_groups`; confirmed by
/// diffing it against `products/edit/{id}`, the route the seller panel's own
/// edit screen calls, which does. Rather than move the whole screen onto that
/// route (its `translations` shape is keyed differently and would break the
/// multi-language editor), this hits it separately for the one field the
/// other route is missing.
Future<List<String>> getProductAddonGroupIdsRepository({
  required String productId,
}) async {
  final dynamic response = await sendApiRequest(
    apiName: "${ApiAndParams.apiProductEdit}/$productId",
    params: const {},
    isPost: false,
    skipContentLanguage: true,
  );
  if (response == null ||
      response is! String ||
      !response.trim().startsWith("{")) {
    return const [];
  }
  final Map<String, dynamic> decoded = json.decode(response);
  final dynamic data = decoded[ApiAndParams.data];
  if (data is! Map) return const [];
  return parseAddonGroupList(data[ApiAndParams.addonGroups])
      .map((AddonGroup g) => g.id)
      .where((String id) => id.isNotEmpty)
      .toList();
}

Map<String, dynamic> _decodeAddonResponse(dynamic response) {
  if (response is Map) return Map<String, dynamic>.from(response);
  if (response is String && response.trim().startsWith("{")) {
    try {
      final dynamic decoded = json.decode(response);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
  }
  return {"status": 0, "message": "Something went wrong"};
}
