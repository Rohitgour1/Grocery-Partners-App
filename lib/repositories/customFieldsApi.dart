import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:project/helper/utils/generalImports.dart';

/// `GET {hostUrl}api/custom_fields/list?module=…` — the admin-defined field
/// definitions for one module (product / seller / delivery_boy). Values live on
/// the record itself; this only describes how to render and validate them.
///
/// Definitions change only when an admin edits them, so they are fetched once
/// per app run and reused by every screen. Only settled answers are cached — a
/// transport failure is left out so the next screen retries rather than
/// inheriting an empty list for the whole run.
///
/// Keyed by module name *and* multi-module id: `seller` and `product`
/// definitions are scoped to the module the record belongs to, and during
/// registration the seller can change that pick before submitting.
final Map<String, List<CustomField>> _customFieldsCache = {};

/// Keys with a request already in flight, so two widgets mounting in the same
/// frame await one call instead of racing.
final Map<String, Future<List<CustomField>>> _customFieldsInFlight = {};

/// Definitions the server scopes by the `X-Module-Id` header. `delivery_boy` is
/// not one of them — verified against the live API, which returns the same rows
/// whatever the header says.
const Set<String> _moduleScopedCustomFields = <String>{"seller", "product"};

String _customFieldsCacheKey(String module, String moduleId) =>
    _moduleScopedCustomFields.contains(module) && moduleId.isNotEmpty
        ? "$module|$moduleId"
        : module;

/// Definitions for [module], from cache when they were already fetched.
///
/// [moduleId] scopes the request for the module-scoped definitions. It matters
/// only before login: `sendApiRequest` derives the header from the session for
/// a signed-in seller, but a seller who is still registering has no session, so
/// the backend would otherwise fall back to module 1's fields. Pass the module
/// picked on the first registration step.
///
/// Never throws: a transport, 404 or decode failure resolves to an empty list.
/// Custom fields are optional decoration on screens that already work without
/// them, so a failed fetch simply renders nothing.
Future<List<CustomField>> getCustomFieldsList({
  required String module,
  String moduleId = "",
  bool forceRefresh = false,
}) {
  final String key = _customFieldsCacheKey(module, moduleId);

  if (!forceRefresh) {
    final List<CustomField>? cached = _customFieldsCache[key];
    if (cached != null) return Future<List<CustomField>>.value(cached);

    final Future<List<CustomField>>? pending = _customFieldsInFlight[key];
    if (pending != null) return pending;
  }

  final Future<List<CustomField>> request =
      _fetchCustomFields(module, moduleId, key);
  _customFieldsInFlight[key] = request;
  return request.whenComplete(() => _customFieldsInFlight.remove(key));
}

/// Drops every cached module. Call after an admin-side change; nothing in the
/// app does today, since definitions cannot change mid-session.
void invalidateCustomFieldsCache() => _customFieldsCache.clear();

Future<List<CustomField>> _fetchCustomFields(
  String module,
  String moduleId,
  String cacheKey,
) async {
  try {
    // Absolute url: `sendApiRequest` prefixes the seller/delivery-boy base to a
    // bare name, and this endpoint sits under `…/api/`, not under either scope.
    final dynamic response = await sendApiRequest(
      apiName: "${Constant.hostUrl}${ApiAndParams.apiCustomFields}",
      params: {
        ApiAndParams.module: module,
        // Definitions the admin switched off must never be asked for.
        ApiAndParams.activeOnly: "1",
      },
      isPost: false,
      // Only set during registration; a signed-in seller's header already comes
      // off the session and this stays empty.
      moduleIdOverride: moduleId,
    );

    // A non-200 (older servers 404 this newer endpoint) comes back as null; a
    // generic transport error comes back as a non-JSON string. Both are logged
    // and cached as "no fields configured" so the screen still works.
    if (response == null || response is! String || !response.trim().startsWith("{")) {
      if (kDebugMode) {
        print("CUSTOM FIELDS ($module): empty/failed response -> $response");
      }
      _customFieldsCache[cacheKey] = const <CustomField>[];
      return const <CustomField>[];
    }

    final Map<String, dynamic> data = json.decode(response);

    final List<CustomField> fields = data[ApiAndParams.status].toString() == "1"
        ? CustomFieldList.fromJson(data)
            .fields
            .where((CustomField field) => field.isRenderable)
            .toList(growable: false)
        : const <CustomField>[];

    _customFieldsCache[cacheKey] = fields;
    return fields;
  } catch (e) {
    if (kDebugMode) print("CUSTOM FIELDS ($module) error: $e");
    return const <CustomField>[];
  }
}

// ---------------------------------------------------------------------------
// Seller-owned custom field management (list incl. inactive, create, edit,
// toggle, delete). Distinct from the render path above: it never caches, keeps
// inactive fields (so the seller can re-enable them), and never swallows the
// server's error — the management screen shows it. Writes take a JSON body.
// ---------------------------------------------------------------------------

/// Every field for [module] the seller may manage — their own plus the global
/// admin ones — *including* inactive ones, unlike [getCustomFieldsList] which
/// asks for `active_only`. Uncached: the list changes as the seller edits it.
Future<List<CustomField>> getCustomFieldsManageList({
  required String module,
}) async {
  final dynamic response = await sendApiRequest(
    apiName: "${Constant.hostUrl}${ApiAndParams.apiCustomFields}",
    params: {ApiAndParams.module: module},
    isPost: false,
    // Editing starts from this list, so it needs the translations[] array. The
    // resolved single row the header returns would blank the other languages
    // on save. The form-facing fetch above deliberately keeps the header.
    skipContentLanguage: true,
  );

  if (response == null || response is! String || !response.trim().startsWith("{")) {
    throw Exception("Failed to load custom fields");
  }

  final Map<String, dynamic> data = json.decode(response);
  if (data[ApiAndParams.status].toString() != "1") {
    throw Exception(data[ApiAndParams.message]?.toString() ?? "Failed to load custom fields");
  }
  return CustomFieldList.fromJson(data)
      .fields
      .where((CustomField field) => field.isRenderable)
      .toList(growable: false);
}

/// Create (no `id`) or edit (with `id`) — the two endpoints share a body shape;
/// the caller assembles [body] ({module, type, is_required, status,
/// translations{langId:{name, options[]}}} plus `id` on edit).
Future<Map<String, dynamic>> saveCustomFieldRepository({
  required Map<String, dynamic> body,
  required bool isEdit,
}) async {
  final dynamic response = await sendApiJsonRequest(
    apiName:
        "${Constant.hostUrl}${isEdit ? ApiAndParams.apiCustomFieldsUpdate : ApiAndParams.apiCustomFieldsSave}",
    jsonBody: body,
  );
  return _decodeCustomFieldResponse(response);
}

/// Flip a field on/off without opening the editor. `{id, status: 1|0}`.
Future<Map<String, dynamic>> updateCustomFieldStatusRepository({
  required String id,
  required bool status,
}) async {
  final dynamic response = await sendApiJsonRequest(
    apiName: "${Constant.hostUrl}${ApiAndParams.apiCustomFieldsUpdateStatus}",
    jsonBody: {ApiAndParams.id: id, ApiAndParams.status: status ? 1 : 0},
  );
  return _decodeCustomFieldResponse(response);
}

/// Delete a seller-owned field. The server refuses (`status:0` + message) when
/// the field is still in use, same as attributes — the caller surfaces that.
Future<Map<String, dynamic>> deleteCustomFieldRepository({
  required String id,
}) async {
  final dynamic response = await sendApiJsonRequest(
    apiName: "${Constant.hostUrl}${ApiAndParams.apiCustomFieldsDelete}",
    jsonBody: {ApiAndParams.id: id},
  );
  return _decodeCustomFieldResponse(response);
}

/// Normalise a write response into a decoded map. A transport failure comes
/// back null / non-JSON from [sendApiJsonRequest]; turn it into a failure map
/// rather than throwing, so callers show one message path.
Map<String, dynamic> _decodeCustomFieldResponse(dynamic response) {
  if (response is String && response.trim().startsWith("{")) {
    try {
      final dynamic decoded = json.decode(response);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
  }
  return {"status": 0, "message": "Something went wrong"};
}
