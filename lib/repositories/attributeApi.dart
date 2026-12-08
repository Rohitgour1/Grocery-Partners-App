import 'package:flutter/material.dart';
import 'package:project/helper/utils/generalImports.dart';

/// Fetches the attributes (and their values) assigned to a category, the
/// source for the attribute-based variant picker on the add/edit screen.
///
/// This endpoint lives under `api/` directly — NOT `api/seller/` (confirmed
/// with the backend). Passing the full URL bypasses sendApiRequest's seller
/// base so it resolves to `api/products/attributes/get`.
Future getAttributesApi({
  required BuildContext context,
  required String categoryId,
}) async {
  try {
    var response = await sendApiRequest(
      apiName: "${Constant.hostUrl}api/${ApiAndParams.apiGetAttributes}",
      params: {ApiAndParams.categoryId: categoryId},
      isPost: false,
    );

    return json.decode(response);
  } catch (e) {
    rethrow;
  }
}

// ---------------------------------------------------------------------------
// Seller-owned attribute management (paginated list, create/edit multipart,
// delete). Endpoints sit under `…/api/products/…`, not the seller scope, so
// they are called by full url. Writes are multipart: image-type values carry
// files; every other field rides as a form field (Dio serialises the nested
// `values` / `translations` collections into bracket keys).
// ---------------------------------------------------------------------------

/// One page of the seller's attributes (their own + global admin ones). Returns
/// the decoded body ({status, data[], total}); the provider parses it.
Future<Map<String, dynamic>> getAttributesManageListRepository({
  required int page,
  int perPage = 15,
}) async {
  final dynamic response = await sendApiRequest(
    apiName: "${Constant.hostUrl}${ApiAndParams.apiAttributesList}",
    params: {
      ApiAndParams.page: page.toString(),
      ApiAndParams.perPage: perPage.toString(),
    },
    isPost: false,
    // Management screen: it needs the translations[] array, not the single
    // resolved row the header returns, or a save blanks every other language.
    skipContentLanguage: true,
  );
  if (response == null || response is! String || !response.trim().startsWith("{")) {
    throw Exception("Failed to load attributes");
  }
  return json.decode(response);
}

/// One attribute's full detail (`products/attributes?id=X`) — unlike the list,
/// it carries the assigned `categories[]`, needed to pre-tick the editor. Also
/// returns the authoritative translations[] + values[]. Returns the decoded
/// body; the caller reads `data`.
Future<Map<String, dynamic>> getAttributeDetailRepository({
  required String id,
}) async {
  final dynamic response = await sendApiRequest(
    apiName: "${Constant.hostUrl}${ApiAndParams.apiAttributesList}",
    params: {ApiAndParams.id: id},
    isPost: false,
    skipContentLanguage: true,
  );
  if (response == null || response is! String || !response.trim().startsWith("{")) {
    throw Exception("Failed to load attribute");
  }
  return json.decode(response);
}

/// Create (isEdit false) or edit (isEdit true) an attribute. [params] holds the
/// non-file fields (status, type, translations, values, category_ids…); [files]
/// maps each image value's multipart key (`values[i][image]`) to its file.
Future<Map<String, dynamic>> saveAttributeRepository({
  required Map<String, dynamic> params,
  required Map<String, File> files,
  required bool isEdit,
}) async {
  final dynamic response = await sendApiMultiPartRequest(
    apiName:
        "${Constant.hostUrl}${isEdit ? ApiAndParams.apiAttributesUpdate : ApiAndParams.apiAttributesSave}",
    params: params,
    filesMap: files,
  );
  return _decodeAttributeResponse(response);
}

/// Delete a seller-owned attribute. The server refuses (`status:0` + message)
/// when it is assigned to a category or used by a variant — surfaced to the user.
Future<Map<String, dynamic>> deleteAttributeRepository({
  required String id,
}) async {
  final dynamic response = await sendApiJsonRequest(
    apiName: "${Constant.hostUrl}${ApiAndParams.apiAttributesDelete}",
    jsonBody: {ApiAndParams.id: id},
  );
  return _decodeAttributeResponse(response);
}

/// [sendApiMultiPartRequest] returns an already-decoded Map (Dio) on success;
/// [sendApiJsonRequest] returns a String. Normalise both, and turn a
/// null/failed response into a failure map so callers show one message path.
Map<String, dynamic> _decodeAttributeResponse(dynamic response) {
  if (response is Map) return Map<String, dynamic>.from(response);
  if (response is String && response.trim().startsWith("{")) {
    try {
      final dynamic decoded = json.decode(response);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
  }
  return {"status": 0, "message": "Something went wrong"};
}
