import 'package:project/helper/utils/constant.dart';

class ApiAndParams {
  //============== api ===========
  static String apiLogin = "${Constant.hostUrl}api/login";
  static String apiDashboard = "dashboard";
  static String apiCategories = "categories";
  static String apiModules = "modules";

  static String apiMainCategories = "main_categories";
  static String apiDeliveryBoys = "delivery_boys";
  static String apiManageDeliveryBoysLatLong = "manage_live_tracking";
  static String apiAppSettings = "settings";
  static String apiOrdersHistory = "orders";
  static String apiOrderStatuses = "order_statuses";
  static String apiUpdateOrderStatus = "update_status";
  static String apiUpdateOrderDeliveryBoy = "assign_delivery_boy";
  static String apiOrderById = "order_by_id";
  static String apiReturnRequestById = "return_request_by_id";
  static String apiLiveOrderById = "live_order_by_id";
  static String apiNotificationSettings = "mail_settings";
  static String apiNotificationSettingsUpdate = "$apiNotificationSettings/save";
  static String apiRegisterUser = "register";
  static String apiUpdateUser = "update";
  static String apiCity = "city";
  static String apiTaxes = "taxes";
  static String apiBrands = "brands";
  static String apiEditProfile = "edit";
  static String apiCities = "cities";
  static String apiUnits = "units";
  static String apiCountries = "countries";
  static String apiProducts = "get_products";
  static String apiProductsRatings = "products/ratings_list";
  static String apiTransaction = "seller_wallet_transactions";
  static String apiWithdrawalRequests = "withdrawal_requests/get";
  static String apiSendWithdrawalRequests = "withdrawal_requests/add";
  static String apiAddProduct = "products/save";
  static String apiUpdateProduct = "products/update";
  static String apiDeleteProduct = "products/delete";
  static String apiFilterByProduct = "products/product_info";
  static String apiGetProductVariants = "products/get_product_variants";
  static String apiUpdateVariantStock = "products/update_variant_stock";
  static String apiGetProductProductById = "products/product_by_id";
  // Same product record as `apiGetProductProductById`, different route — this
  // one is what the seller panel's own edit screen calls, and it is the only
  // one of the two that returns `addon_groups`. `product_by_id`'s
  // `translations` shape (keyed by language code, full per-language object) is
  // what the multi-language editor depends on; this route's `translations`
  // shape is different and unsuitable for that, so it is used only to read the
  // one field the other route omits — see getProductAddonGroupIdsRepository.
  static String apiProductEdit = "products/edit";
  // Category-driven attribute picker source for the attribute-based variant
  // system (admin defines attributes + values, assigns them to categories).
  static String apiGetAttributes = "products/attributes/get";
  static String apiGetTags = "products/tags";
  static String apiProductBulkUpload = "products/bulk_upload";
  static String apiProductBulkUpdate = "products/bulk_update";
  static String apiDownloadProductDataExcel =
      "products/download_product_data_excel";
  static String apiDownloadSampleProductFile =
      "${Constant.hostUrl}sample-file/products.csv";
  static String apiSystemLanguages = "${Constant.hostUrl}api/system_languages";
  static String apiActiveLanguages = "active_languages";
  static String apiSellerDeleteAccount = "delete_seller_account";
  static String apiDeliveryBoyDeleteAccount = "delete_delivery_boy_account";
  static String apiUpdateSellerStatus = "update_seller_status";
  static String apiGetSellerStatus = "get_seller_status";
  static String apiGetDeliveryBoyStatus = "get_delivery_boy_status";
  static String cashCollection = "cash_collection";
  static String fundTransfers = "fund_transfers";
  static String apiSellerCategoriesList = "seller_categories_list";
  static String apiGoogleGemini = "google_gemini";
  static String returnRequests = "return_requests";
  static String apiSelfPickupOrders = "self_pickup_orders";
  static String apiUpdateSelfPickupStatus = "update_self_pickup_status";
  static String apiSelfPickupOrderStatuses = "self_pickup_order_statuses";
  static String returnRequestStatusUpdateApi = "return_request_status_update";
  static String returnRequestId = "return_request_id";

  static String apiForgotPassword = "forgot_password";

  // Without login in login screen access terms and condition for seller and delivery boy
  static String apiPolicies = "policies";

  //parameter values for policy and terms
  static String apiDeliveryBoyPrivacyPolicy = "privacy_policy_delivery_boy";
  static String apiDeliveryBoyTermsConditions = "terms_conditions_delivery_boy";
  

  static String apiSellerPrivacyPolicy = "privacy_policy_seller";
  static String apiSellerTermsConditions = "terms_conditions_seller";

  //product Multilangaueg data auto translation
  static String apiProductAutoTranslation = "languages/translate-empty";


  static String apiUpdateFcmToken = "update_fcm_token";
  static String apiAddFcmToken = "add_fcm_token";
  static String apiLogout = "logout";
  static String apiMySalary = "my_salary";

  //============ api params ============

  //General params
  static String status = "status";
  static String message = "message";
  static String limit = "limit";
  static String offset = "offset";
  static String total = "total";
  static String accessToken = "access_token";
  static String data = "data";
  static String user = "user";
  static String seller = "seller";
  static String deliveryBoy = "delivery_boy";
  static String cityName = "city_name";
  static String productId = "product_id";

  //Login api params
  static String email = "email";
  static String password = "password";
  static String fcmToken = "fcm_token";
  static String platform = "platform";
  static String type = "type";
  static String typeId = "type_id";
  static String isCompleted = "is_completed";
  static String amount = "amount";

  //Register api params
  static String mobile = "mobile";
  static String confirm_password = "confirm_password";

  //Edit Profile api params
  //Seller profile data
  static String id = "id";
  static String moduleId = "module_id";
  static String imageUrl = "image_url";
  static String stock = "stock";
  static String admin_id = "admin_id";
  static String name = "name";
  static String userName = "username";
  static String storeName = "store_name";
  static String slug = "slug";
  static String balance = "balance";
  static String store_url = "store_url";
  static String logo = "logo";
  static String store_description = "store_description";
  static String street = "street";
  static String pincode_id = "pincode_id";
  static String city_id = "city_id";
  static String state = "state";
  static String categories_ids = "categories_ids";
  static String categories = "categories";
  static String categoriesName = "categories_array";
  static String account_number = "account_number";
  static String ifsc_code = "ifsc_code";
  static String account_name = "account_name";
  static String bank_name = "bank_name";
  static String commission = "commission";
  static String bonusPercentage = "bonus_percentage";
  static String require_products_approval = "require_products_approval";
  static String fcm_id = "fcm_id";
  static String pan_number = "pan_number";
  static String tax_name = "tax_name";
  static String tax_number = "tax_number";
  static String customer_privacy = "customer_privacy";
  static String latitude = "latitude";
  static String longitude = "longitude";
  static String place_name = "place_name";
  static String formatted_address = "formatted_address";
  static String forgot_password_code = "forgot_password_code";
  static String view_order_otp = "view_order_otp";
  static String assign_delivery_boy = "assign_delivery_boy";
  static String created_at = "created_at";
  static String updated_at = "updated_at";
  static String deleted_at = "deleted_at";
  static String remark = "remark";
  static String logo_url = "logo_url";
  static String store_logo = "store_logo";
  static String national_identity_card_url = "national_identity_card_url";
  static String address_proof_url = "address_proof_url";
  static String address_proof = "address_proof";
  static String order_note = "order_note";
  static String address = "address";
  static String bonus = "bonus";
  static String bonusType = "bonus_type";
  static String driving_license = "driving_license";
  static String national_identity_card = "national_identity_card";
  static String national_id_card = "national_id_card";
  static String dob = "dob";
  static String bank_account_number = "bank_account_number";
  static String other_payment_information = "other_payment_information";
  static String is_available = "is_available";
  static String cash_received = "cash_received";
  static String pending_order_count = "pending_order_count";
  static String description = "description";
  static String manufacturer = "manufacturer";
  static String meta_title = "meta_title";
  static String meta_keywords = "meta_keywords";
  static String schema_markup = "schema_markup";
  static String meta_description = "meta_description";
  static String tags = "tags";
  static String cities = "cities";

  //Category api params
  static String categoryId = "category_id";

  //Order update api params
  static String orderId = "order_id";
  static String orderStatus = "order_status";
  static String statusId = "status_id";
  static String deliveryBoyId = "delivery_boy_id";

  //App Settings api params
  static String currency = "currency";
  static String currencyCode = "currency_code";
  static String currencyDecimalPoint = "decimal_point";
  static String appMode = "app_mode_seller";
  static String privacyPolicy = "privacy_policy_seller";
  static String termsCondition = "terms_conditions_seller";
  static String allPermissions = "allPermissions";

  //Notification setting api params
  static String statusIds = "status_ids";
  static String mailStatuses = "mail_statuses";
  static String mobileStatuses = "mobile_statuses";

  //Language api params
  static String system_type = "system_type";
  static String is_default = "is_default";
  static String language_id = "language_id";
  static String languageId = "language_id";

  //Orders params
  static String startDeliveryDate = "startDeliveryDate";
  static String endDeliveryDate = "endDeliveryDate";
  static String search = "search";
  static String filter = "filter";
  static String file = "file";

  static String groupId = "group_id";
  static String startDate = "startDate";
  static String endDate = "endDate";
  static String sellerId = "seller_id";
  static String prompt = "prompt";
  static String source = "source";
  static String targetLanguage = "target_language";
  
  //selfpickup
  static String selfPickupMode = "self_pickup_mode";
  static String pickupStoreAddress = "pickup_store_address";
  static String pickupLatitude = "pickup_latitude";
  static String pickupLongitude = "pickup_longitude";
  static String openingTime = "opening_time";
  static String closingTime = "closing_time";
  static String pickupStoreTimings = "pickup_store_timings";

  //forgot password
  static String otp = "otp";
  static String passwordConfirmation = "password_confirmation";

  //doorstep
  static String doorStepMode = "door_step_mode";

  //policy and terms
  static String isSeller = "is_seller";


  static String isTillCancelable = "is_till_cancelable";
  static String cancellationReason = "cancellation_reason";
  static String cancelOrderItem = "cancel_order_item";
  static String orderItemId = "order_item_id";
  static String salaries = "salaries";

  // Custom fields (admin-defined, per module). Definitions endpoint sits under
  // `…/api/`, not under the seller/delivery-boy scope, so it is fetched by full
  // url — see customFieldsApi.dart.
  static String apiCustomFields = "api/custom_fields/list";
  static String module = "module";
  static String activeOnly = "active_only";
  static String customFieldValues = "custom_field_values";
  // `const` so it can be a default parameter value — `CustomFieldManageState`
  // seeds its module with it. Read-only everywhere, so nothing loses by it.
  static const String customFieldModuleProduct = "product";
  static String customFieldModuleSeller = "seller";
  static String customFieldModuleDeliveryBoy = "delivery_boy";

  // Seller-owned custom field management (create / edit / toggle / delete). All
  // sit under `…/api/`, not the seller scope, and take a JSON body — see
  // customFieldsApi.dart + sendApiJsonRequest.
  static String apiCustomFieldsSave = "api/custom_fields/save";
  static String apiCustomFieldsUpdate = "api/custom_fields/update";
  static String apiCustomFieldsUpdateStatus = "api/custom_fields/update_status";
  static String apiCustomFieldsDelete = "api/custom_fields/delete";
  static String isRequired = "is_required";
  static String translations = "translations";
  static String options = "options";
  static String sortOrder = "sort_order";
  static String isMine = "is_mine";

  // Seller-owned attribute management. List is paginated; save/update are
  // multipart (image-type values carry files); delete takes a JSON body. All
  // full-url, under `…/api/products/…`.
  static String apiAttributesList = "api/products/attributes";
  static String apiAttributesSave = "api/products/attributes/save";
  static String apiAttributesUpdate = "api/products/attributes/update";
  static String apiAttributesDelete = "api/products/attributes/delete";
  static String page = "page";
  static String perPage = "per_page";
  static String values = "values";
  static String value = "value";
  static String shortCode = "short_code";
  static String colorCode = "color_code";
  static String image = "image";
  static String sequence = "sequence";
  static String categoryIds = "category_ids";
  static String categoryIdsProvided = "category_ids_provided";

  // Seller-owned add-on group management (food module only). List is
  // paginated; save/update/delete take a JSON body — no files, so unlike
  // attributes these are plain `sendApiJsonRequest` calls. All sit under
  // `…/api/seller/…` — confirmed against the live capture, unlike attributes
  // and custom fields which sit under the non-seller-scoped `…/api/…`.
  static String apiAddonsList = "api/seller/addons";
  static String apiAddonsSave = "api/seller/addons/save";
  static String apiAddonsUpdate = "api/seller/addons/update";
  static String apiAddonsDelete = "api/seller/addons/delete";
  static String selectionType = "selection_type";
  // `min_select` dropped 2026-09-07: gone from the list response, and the
  // save/update endpoints now ignore it silently rather than validating it —
  // no longer worth sending.
  static String maxSelect = "max_select";
  static String price = "price";
  static String discountedPrice = "discounted_price";
  // Group secondary line. Lives inside `translations[<langId>]` next to `name`
  // on the way out, and on both the group row and its translation rows coming
  // back.
  static String subTitle = "sub_title";

  // Attaching add-on groups to a product. The panel appends a repeated
  // `addon_group_ids[]` part per selected group; the multipart params here are
  // a Map, so they go out indexed (`addon_group_ids[0]`, `[1]`, …) — the same
  // shape the attribute-combo params already use, and Laravel reads both as one
  // array. Read side comes back as `addon_groups[]` on the product record.
  static String addonGroupIds = "addon_group_ids";
  static String addonGroups = "addon_groups";
}
