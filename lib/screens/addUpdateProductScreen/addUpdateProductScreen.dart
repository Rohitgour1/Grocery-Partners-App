import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_file/open_file.dart';
import 'package:project/helper/utils/generalImports.dart';
import 'package:project/helper/utils/keyboardOverlay.dart';
import 'package:project/provider/tagsProvider.dart';
import 'package:project/models/brand.dart';
import 'package:project/models/countries.dart';
import 'package:project/models/productDetail.dart';
import 'package:project/models/productList.dart';
import 'package:project/models/tax.dart';
import 'package:project/provider/geminiProvider.dart';
import 'package:project/provider/productDeleteProvider.dart';
import 'package:project/repositories/addonsApi.dart';
import 'package:project/screens/addUpdateProductScreen/widget/productMultiLangManager.dart';
import 'package:project/screens/addUpdateProductScreen/widget/stepperCounter.dart';
import 'package:flutter_html/flutter_html.dart';

class ProductAddScreen extends StatefulWidget {
  final String productId;
  final String from;

  ProductAddScreen({Key? key, required this.productId, required this.from})
    : super(key: key);

  @override
  State<ProductAddScreen> createState() => _ProductAddScreenState();
}

enum Returnable { no, yes }

enum Cancellable { no, yes }

enum IsCodAllowed { no, yes }

enum RequirePrescription { no, yes }

enum ProductStockType { limited, unlimited }

class _ProductAddScreenState extends State<ProductAddScreen> {
  ProductListItem? product = null;

  PageController pageController = PageController();
  int currentPage = 0;

  // Admin-defined product custom fields (module: product). Rendered at the end
  // of the last page; validated and posted on save.
  final customFieldsFormKey = GlobalKey<CustomFieldsFormState>();
  CustomFieldValues productCustomFieldValues = CustomFieldValues.empty;

  // Add-on groups attachable to this product (food module only). The picker
  // lists the seller's own groups plus the global admin ones; selection is by
  // id so a product loaded before the list arrives still keeps its ticks.
  List<AddonGroup> addonGroupOptions = [];
  List<String> selectedAddonGroupIds = [];
  late bool isLoading = false, _useCustomPrompt = false;
  late ProductMultiLangManager _langManager;
  String selectedProductMainImage = "";
  Uint8List? mainImageBytes; // Store image bytes safely
  String htmlDescription = "";
  List<String> selectedProductOtherImages = [];

  TextEditingController edtProductName = TextEditingController();
  TextEditingController edtProductManufacturer = TextEditingController();
  TextEditingController edtProductTagsAdd = TextEditingController();
  TextEditingController edtMetaTitle = TextEditingController();
  TextEditingController edtMetaKeywords = TextEditingController();
  TextEditingController edtSchemaMarkup = TextEditingController();
  TextEditingController edtMetaDescription = TextEditingController();
  TextEditingController edtCustomAiPrompt = TextEditingController();
  TextEditingController edtBarcode = TextEditingController();

  String productTax = "";
  String productTaxId = "";

  String productBrand = "";
  String productBrandId = "";

  String productMadeIn = "";
  String productMadeInId = "";

  String productCategory = "";
  String productCategoryId = "";

  Returnable returnable = Returnable.no;
  TextEditingController edtProductReturnDays = TextEditingController();

  Cancellable cancellable = Cancellable.no;

  String productCancellableStatus = "";
  String productCancellableStatusId = "";

  TextEditingController edtProductTotalAllowedQuantity =
      TextEditingController();

  IsCodAllowed isCodAllowed = IsCodAllowed.no;

  RequirePrescription requirePrescription = RequirePrescription.no;

  ProductStockType productStockType = ProductStockType.limited;

  List<TextEditingController> edtProductVariantStock = [];
  List<TextEditingController> edtProductVariantPrice = [];
  List<TextEditingController> edtProductVariantPurchasePrice = [];
  List<TextEditingController> edtProductVariantDiscountedPrice = [];

  List<String> productVariantStockStatus = [];
  List<String> productVariantStockStatusId = [];

  int variantsLength = 1;

  // Only for edit product params
  String productId = "";
  List<String> variantIds = [];
  String productMainImage = "";
  List<ProductDetailImages> productOtherImages = [];
  List<String> productDeletedOtherImages = [];

  List<ProductDetailVariants> variantsList = [];

  // --- Attribute-based variants (admin-owned attributes, category-driven) ---
  // Values the seller ticked in the picker.
  List<AttributeValue> selectedAttributeValues = [];
  // Per variant row, the combo of attribute values it represents. Parallel to
  // the edtProductVariant* / variantIds lists (one entry per generated row).
  List<List<AttributeValue>> variantCombos = [];

  List<TagsData> selectedTags = [];
  File? mainImage;
  List<File>? otherImage;

  final FocusNode productVariantStockFocus = FocusNode();
  final FocusNode productVariantPriceFocus = FocusNode();
  final FocusNode productVariantPurchasePriceFocus = FocusNode();
  final FocusNode productVariantDiscountedPriceFocus = FocusNode();
  final FocusNode productStockFocus = FocusNode();
  final FocusNode productReturnDaysFocus = FocusNode();
  final FocusNode productTotalAllowedQuantityFocus = FocusNode();

  /// Helper method to attach listener
  void _setupFocusNode(FocusNode node) {
    node.addListener(() {
      if (Platform.isIOS) {
        if (node.hasFocus) {
          KeyboardOverlay.showOverlay(context);
        } else {
          KeyboardOverlay.removeOverlay();
        }
      }
    });
  }

  @override
  void initState() {
    _langManager = ProductMultiLangManager(
      contextRef: () => context,
      isMounted: () => mounted,
      onStateChanged: () {
        if (mounted) setState(() {});
      },
      getName: () => edtProductName,
      getManufacturer: () => edtProductManufacturer,
      getMetaTitle: () => edtMetaTitle,
      getMetaKeywords: () => edtMetaKeywords,
      getSchemaMarkup: () => edtSchemaMarkup,
      getMetaDescription: () => edtMetaDescription,
      getHtmlDescription: () => htmlDescription,
      setHtmlDescription: (v) {
        htmlDescription = v;
      },
      getSelectedTags: () => selectedTags,
    );

    Future.delayed(Duration.zero).then((value) async {
      context.read<TagsListProvider>().getTagsProvider(context);
      _loadAddonGroups();
      final languageProvider = context.read<LanguageProvider>();
      final alreadyLoaded =
          languageProvider.languageList?.data?.isNotEmpty == true;

      if (alreadyLoaded) {
        _langManager.setDefaultLanguage(languageProvider.languageList!.data!);
        await callApi();
      } else {
        await languageProvider.getAvailableLanguageList(
          params: {ApiAndParams.system_type: "2"},
          context: context,
        );
        _langManager.setDefaultLanguage(
          context.read<LanguageProvider>().languageList?.data ?? [],
        );
        await callApi();
      }
    });
    _setupFocusNode(productVariantStockFocus);
    _setupFocusNode(productVariantPriceFocus);
    _setupFocusNode(productVariantPurchasePriceFocus);
    _setupFocusNode(productVariantDiscountedPriceFocus);
    _setupFocusNode(productStockFocus);
    _setupFocusNode(productReturnDaysFocus);
    _setupFocusNode(productTotalAllowedQuantityFocus);
    super.initState();
  }

  /// Add-ons exist for the food module only — a seller belongs to exactly one
  /// module, fixed at registration, so this reads the stored id rather than
  /// switching at runtime.
  bool get _isFoodModule =>
      Constant.session.getData(ApiAndParams.moduleId) == "4";

  /// One page big enough to hold every group, matching the panel's own
  /// `per_page: 100` on this screen — the picker is a flat list with no paging.
  Future<void> _loadAddonGroups() async {
    if (!_isFoodModule) return;
    try {
      final Map<String, dynamic> data = await getAddonsManageListRepository(
        page: 1,
        perPage: 100,
      );
      if (!mounted) return;
      setState(() {
        // Inactive groups stay out of the picker: attaching one would show a
        // customise sheet the customer app then renders empty.
        addonGroupOptions = parseAddonGroupList(
          data[ApiAndParams.data],
        ).where((AddonGroup g) => g.status).toList();
      });
    } catch (_) {
      // Non-fatal: the product still saves, just without an add-on picker.
    }
  }

  /// Pre-ticks the picker on edit — see getProductAddonGroupIdsRepository for
  /// why this is a second call rather than a field on the product-detail model.
  Future<void> _loadSelectedAddonGroupIds() async {
    if (!_isFoodModule || widget.productId.isEmpty) return;
    try {
      final List<String> ids = await getProductAddonGroupIdsRepository(
        productId: widget.productId,
      );
      if (!mounted) return;
      setState(() => selectedAddonGroupIds = ids);
    } catch (_) {
      // Non-fatal: the picker just opens with nothing pre-ticked.
    }
  }

  callApi() {
    if (widget.productId.isEmpty) {
      // Attribute products start with no rows; the seller adds them via the picker.
      variantsLength = 0;
      // No product to fetch in add mode — flip the screen out of its initial
      // loading state so the form pages render instead of the shimmer.
      context.read<AddUpdateProductProvider>().updateProductDataLoadingState();
    } else {
      context
          .read<AddUpdateProductProvider>()
          .productById(
            params: {"product_id": widget.productId.checkNullString()},
            context: context,
          )
          .then((value) {
            if (value is ProductDetail) {
              ProductDetailData productDetailData = value.data!;
              productCustomFieldValues =
                  productDetailData.customFieldValues ??
                  CustomFieldValues.empty;
              variantsLength = productDetailData.variants?.length ?? 0;

              selectedTags = productDetailData.tags ?? [];

              _loadSelectedAddonGroupIds();

              for (ProductDetailVariants variant
                  in productDetailData.variants ?? []) {
                addExistVariant(variant: variant);
              }

              productMainImage =
                  productDetailData.imageUrl?.checkNullString() ?? "";
              htmlDescription =
                  productDetailData.description?.checkNullString().replaceAll(
                    RegExp(r'^```html\n|```$'),
                    '',
                  ) ??
                  "";
              for (ProductDetailImages otherImage
                  in productDetailData.images ?? []) {
                productOtherImages.add(otherImage);
              }

              if (widget.from == "duplicate") {
                productOtherImages.clear();
                productMainImage = "";
              }

              edtProductName = TextEditingController(
                text: productDetailData.name?.checkNullString() ?? "",
              );
              edtProductManufacturer = TextEditingController(
                text: productDetailData.manufacturer?.checkNullString() ?? "",
              );
              edtMetaTitle = TextEditingController(
                text: productDetailData.metaTitle?.checkNullString() ?? "",
              );
              edtMetaKeywords = TextEditingController(
                text: productDetailData.metaKeywords
                    .toString()
                    .checkNullString(),
              );
              edtSchemaMarkup = TextEditingController(
                text: productDetailData.schemaMarkup?.checkNullString() ?? "",
              );
              edtMetaDescription = TextEditingController(
                text:
                    productDetailData.metaDescription?.checkNullString() ?? "",
              );
              edtBarcode = TextEditingController(
                text: productDetailData.barcode?.checkNullString() ?? "",
              );

              productTax =
                  productDetailData.tax?.title?.checkNullString() ?? "";
              productTaxId = productDetailData.tax?.id?.checkNullString() ?? "";

              productBrand = productDetailData.brand?.translations?.name ?? "";
              productBrandId =
                  productDetailData.brand?.id?.checkNullString() ?? "";

              productMadeIn =
                  productDetailData.madeInCountry?.translations?.name
                      ?.checkNullString() ??
                  "";
              productMadeInId =
                  productDetailData.madeIn?.checkNullString() ?? "";

              productCategory =
                  productDetailData.category?.translations?.name
                      ?.checkNullString() ??
                  "";
              productCategoryId =
                  productDetailData.categoryId?.checkNullString() ?? "";

              returnable =
                  productDetailData.returnStatus?.checkNullString() == "0"
                  ? Returnable.no
                  : Returnable.yes;
              edtProductReturnDays = TextEditingController(
                text: productDetailData.returnDays?.checkNullString(),
              );

              cancellable =
                  productDetailData.cancelableStatus?.checkNullString() == "0"
                  ? Cancellable.no
                  : Cancellable.yes;

              productCancellableStatusId =
                  productDetailData.tillStatus?.checkNullString() ?? "";

              switch (productDetailData.tillStatus?.checkNullString() ?? "") {
                case '1':
                  productCancellableStatus = getTranslatedValue(
                    context,
                    orderStatusDisplayNamesAwaitingLabel,
                  );
                  break;
                case '2':
                  productCancellableStatus = getTranslatedValue(
                    context,
                    orderStatusDisplayNamesReceivedLabel,
                  );
                  break;
                case '3':
                  productCancellableStatus = getTranslatedValue(
                    context,
                    orderStatusDisplayNamesProcessedLabel,
                  );
                  break;
                case '4':
                  productCancellableStatus = getTranslatedValue(
                    context,
                    orderStatusDisplayNamesShippedLabel,
                  );
                  break;
                case '5':
                  productCancellableStatus = getTranslatedValue(
                    context,
                    orderStatusDisplayNamesOutForDeliveryLabel,
                  );
                  break;
                case '6':
                  productCancellableStatus = getTranslatedValue(
                    context,
                    orderStatusDisplayNamesDeliveredLabel,
                  );
                  break;
                case '7':
                  productCancellableStatus = getTranslatedValue(
                    context,
                    orderStatusDisplayNamesCancelledLabel,
                  );
                  break;
                case '8':
                  productCancellableStatus = getTranslatedValue(
                    context,
                    orderStatusDisplayNamesReturnedLabel,
                  );
                  break;
                default:
                  "";
              }

              edtProductTotalAllowedQuantity = TextEditingController(
                text: productDetailData.totalAllowedQuantity
                    .toString()
                    .checkNullString(),
              );

              isCodAllowed =
                  productDetailData.codAllowed.toString().checkNullString() ==
                      "0"
                  ? IsCodAllowed.no
                  : IsCodAllowed.yes;

              requirePrescription =
                  productDetailData.requirePrescription
                          .toString()
                          .checkNullString() ==
                      "1"
                  ? RequirePrescription.yes
                  : RequirePrescription.no;

              // Every product edits as an attribute product now: rebuild the
              // combo rows + picker selection from the saved variants' values.
              variantCombos = (productDetailData.variants ?? [])
                  .map((v) => v.attributeValues ?? <AttributeValue>[])
                  .toList();
              final Map<String, AttributeValue> uniqueValues = {};
              for (final combo in variantCombos) {
                for (final val in combo) {
                  uniqueValues[val.id] = val;
                }
              }
              selectedAttributeValues = uniqueValues.values.toList();

              productStockType =
                  productDetailData.isUnlimitedStock
                          .toString()
                          .checkNullString() ==
                      "0"
                  ? ProductStockType.limited
                  : ProductStockType.unlimited;

              if (productDetailData.translations != null) {
                final langs =
                    context.read<LanguageProvider>().languageList?.data ?? [];
                productDetailData.translations!.forEach((
                  langCode,
                  translation,
                ) {
                  final rawLangId = translation.languageId ?? "";
                  String mapKey = rawLangId;

                  final matched = langs.firstWhere(
                    (l) =>
                        (l.id ?? "") == rawLangId ||
                        (l.adminLangIdForFcm ?? "") == rawLangId ||
                        (l.code ?? "") == (translation.languageCode ?? ""),
                    orElse: () => LanguageListData(),
                  );
                  if ((matched.adminLangIdForFcm ?? "").isNotEmpty) {
                    mapKey = matched.adminLangIdForFcm!;
                  }

                  final entry = LanguageTranslationData(
                    name: translation.name ?? "",
                    manufacturer: translation.manufacturer ?? "",
                    description: translation.description ?? "",
                    metaTitle: translation.metaTitle ?? "",
                    metaKeywords: translation.metaKeywords ?? "",
                    schemaMarkup: translation.schemaMarkup ?? "",
                    metaDescription: translation.metaDescription ?? "",
                    tags: translation.tags ?? "",
                  );

                  if (rawLangId.isNotEmpty)
                    _langManager.translationMap[rawLangId] = entry;
                  if ((translation.languageCode ?? "").isNotEmpty)
                    _langManager.translationMap[translation.languageCode!] =
                        entry;
                  if (mapKey.isNotEmpty)
                    _langManager.translationMap[mapKey] = entry;
                });
              }

              _langManager.saveCurrentLanguageData();

              if (_langManager.selectedLanguageId.isNotEmpty) {
                _langManager.loadLanguageData(_langManager.selectedLanguageId);
              }

              setState(() {});
            }
          });
    }
  }

  // Helper function to build the tag ID string
  /// Multi-select of add-on groups to attach to this product. Hidden outside
  /// the food module and when the seller has no groups yet — the Add-ons screen
  /// under Profile is where they are created.
  Widget _addonGroupsPicker() {
    if (!_isFoodModule || addonGroupOptions.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        getSizedBox(height: 15),
        CustomTitleTextLabel(jsonKey: titleAddonsLabel),
        getSizedBox(height: 5),
        CustomTextLabel(
          jsonKey: selectAddonsHintLabel,
          style: TextStyle(color: ColorsRes.subTitleTextColor, fontSize: 12),
        ),
        getSizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: addonGroupOptions.map((AddonGroup group) {
            final bool selected = selectedAddonGroupIds.contains(group.id);
            return FilterChip(
              label: CustomTextLabel(
                text: group.name,
                style: TextStyle(
                  color: selected
                      ? ColorsRes.appColorWhite
                      : ColorsRes.mainTextColor,
                ),
              ),
              selected: selected,
              selectedColor: ColorsRes.appColor,
              checkmarkColor: ColorsRes.appColorWhite,
              backgroundColor: Theme.of(context).cardColor,
              onSelected: (bool value) {
                setState(() {
                  if (value) {
                    selectedAddonGroupIds.add(group.id);
                  } else {
                    selectedAddonGroupIds.remove(group.id);
                  }
                });
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  String _buildTagIdString(List<TagsData> selectedTags) {
    List<String> tagIdStrings = selectedTags.map((tag) {
      return tag.id != null ? tag.id.toString() : tag.name!;
    }).toList();
    return tagIdStrings.join(',');
  }

  void removeVariant(int index) {
    variantsList.removeAt(index);
    edtProductVariantStock.removeAt(index);
    edtProductVariantPrice.removeAt(index);
    edtProductVariantPurchasePrice.removeAt(index);
    edtProductVariantDiscountedPrice.removeAt(index);
    productVariantStockStatus.removeAt(index);
    productVariantStockStatusId.removeAt(index);
    // Keep the combo + saved-id lists aligned with the row lists.
    if (index < variantCombos.length) variantCombos.removeAt(index);
    if (index < variantIds.length) variantIds.removeAt(index);
    // Dropping a combo row means dropping that value from the picker selection.
    selectedAttributeValues = variantCombos
        .expand((c) => c)
        .fold<Map<String, AttributeValue>>({}, (m, v) {
          m[v.id] = v;
          return m;
        })
        .values
        .toList();
  }

  void addExistVariant({ProductDetailVariants? variant}) {
    variantIds.add(variant?.id?.toString() ?? "");
    edtProductVariantStock.add(
      TextEditingController(text: variant?.stock.toString()),
    );
    edtProductVariantPrice.add(
      TextEditingController(text: variant?.price.toString()),
    );
    edtProductVariantPurchasePrice.add(
      TextEditingController(text: variant?.purchasePrice.toString()),
    );
    edtProductVariantDiscountedPrice.add(
      TextEditingController(text: variant?.discountedPrice.toString()),
    );
    productVariantStockStatus.add(
      variant?.status.toString() == "1" ? availableLabel : soldOutLabel,
    );
    productVariantStockStatusId.add(variant?.status.toString() ?? "0");

    variantsList.add(variant!);
  }

  // --- Attribute-based variant helpers ------------------------------------

  /// Opens the attribute-value picker for the chosen category. On return, the
  /// ticked values are turned into cartesian combos (one variant row each).
  void openAttributePicker() {
    if (productCategoryId.isEmpty) {
      showMessage(
        context,
        getTranslatedValue(context, productCategoryHintLabel),
        MessageType.warning,
      );
      return;
    }
    Navigator.pushNamed(
      context,
      productAttributeListScreen,
      arguments: {
        'categoryId': productCategoryId,
        'preSelectedValueIds': selectedAttributeValues
            .map((e) => e.id)
            .toList(),
      },
    ).then((value) {
      if (value is List<AttributeValue>) {
        applySelectedAttributeValues(value);
      }
      FocusManager.instance.primaryFocus?.unfocus();
    });
  }

  /// Stable signature for a combo (order-independent) so entered price/stock
  /// can be carried over when the picker is reopened.
  String _comboSignature(List<AttributeValue> combo) {
    final ids = combo.map((e) => e.id).toList()..sort();
    return ids.join("-");
  }

  /// Cartesian product of value-groups (one group per attribute).
  List<List<AttributeValue>> _cartesian(List<List<AttributeValue>> groups) {
    List<List<AttributeValue>> result = [<AttributeValue>[]];
    for (final group in groups) {
      final next = <List<AttributeValue>>[];
      for (final combo in result) {
        for (final value in group) {
          next.add([...combo, value]);
        }
      }
      result = next;
    }
    return result;
  }

  /// Rebuilds the variant rows from the ticked attribute values: groups them by
  /// attribute, forms every combo, and preserves any price/stock already typed
  /// for a combo that still exists.
  void applySelectedAttributeValues(List<AttributeValue> values) {
    selectedAttributeValues = values;

    final Map<String, List<AttributeValue>> grouped = {};
    for (final v in values) {
      grouped.putIfAbsent(v.attributeId, () => []).add(v);
    }
    final combos = grouped.isEmpty
        ? <List<AttributeValue>>[]
        : _cartesian(grouped.values.toList());

    // Index existing rows by combo signature to carry over entered data.
    final Map<String, int> oldIndexBySig = {};
    for (int i = 0; i < variantCombos.length; i++) {
      oldIndexBySig[_comboSignature(variantCombos[i])] = i;
    }
    final oldPrice = [...edtProductVariantPrice];
    final oldPurchase = [...edtProductVariantPurchasePrice];
    final oldDiscount = [...edtProductVariantDiscountedPrice];
    final oldStock = [...edtProductVariantStock];
    final oldStatus = [...productVariantStockStatus];
    final oldStatusId = [...productVariantStockStatusId];
    final oldVariantIds = [...variantIds];

    edtProductVariantStock = [];
    edtProductVariantPrice = [];
    edtProductVariantPurchasePrice = [];
    edtProductVariantDiscountedPrice = [];
    productVariantStockStatus = [];
    productVariantStockStatusId = [];
    variantIds = [];
    variantCombos = [];
    variantsList = [];

    for (final combo in combos) {
      final old = oldIndexBySig[_comboSignature(combo)];
      edtProductVariantPrice.add(
        TextEditingController(text: old != null ? oldPrice[old].text : ""),
      );
      edtProductVariantPurchasePrice.add(
        TextEditingController(text: old != null ? oldPurchase[old].text : ""),
      );
      edtProductVariantDiscountedPrice.add(
        TextEditingController(text: old != null ? oldDiscount[old].text : ""),
      );
      edtProductVariantStock.add(
        TextEditingController(text: old != null ? oldStock[old].text : ""),
      );
      productVariantStockStatus.add(
        old != null ? oldStatus[old] : availableLabel,
      );
      productVariantStockStatusId.add(old != null ? oldStatusId[old] : "1");
      variantIds.add(old != null ? oldVariantIds[old] : "");
      variantCombos.add(combo);
      variantsList.add(ProductDetailVariants());
    }
    variantsLength = combos.length;

    // Dispose the controllers that were swapped out (their text was copied).
    for (final c in [
      ...oldPrice,
      ...oldPurchase,
      ...oldDiscount,
      ...oldStock,
    ]) {
      c.dispose();
    }

    setState(() {});
  }

  /// Joined label for a variant's combo ("Black • 500", "M • Red").
  String comboLabel(int index) {
    if (index < 0 || index >= variantCombos.length) return "";
    return attributeValuesLabel(variantCombos[index]);
  }

  backendApiProcess() async {
    // Attribute variants reuse the packet_* param keys on the write side.
    const String type = "packet";

    Map<String, String> params = {};

    if (widget.productId.isNotEmpty || widget.from != "duplicate") {
      params[ApiAndParams.id] = widget.productId;
    }

    for (int index = 0; index < variantsLength; index++) {
      if (variantsList[index].id != null && variantIds[index].isNotEmpty) {
        params["variant_id[$index]"] = variantIds[index].toString();
      } else {
        params["variant_id[$index]"] = "0";
      }
      // Combo of admin attribute values for this row: primary id +
      // the full set (combo_attribute_value_ids[row][pos]).
      final combo = variantCombos[index];
      if (combo.isNotEmpty) {
        params["attribute_value_id[$index]"] = combo.first.id;
      }
      for (int j = 0; j < combo.length; j++) {
        params["combo_attribute_value_ids[$index][$j]"] = combo[j].id;
      }
      params["${type}_price[$index]"] = edtProductVariantPrice[index].text
          .toString();
      params["${type}_purchase_price[$index]"] =
          edtProductVariantPurchasePrice[index].text.toString();
      params["discounted_price[$index]"] =
          edtProductVariantDiscountedPrice[index].text.toString();
      params["${type}_stock[$index]"] =
          productStockType == ProductStockType.unlimited
          ? "1"
          : edtProductVariantStock[index].text.toString();
      params["${type}_status[$index]"] =
          productVariantStockStatus[index] == availableLabel ? "1" : "0";
    }

    // Snapshot the currently visible language before building params.
    _langManager.saveCurrentLanguageData();

    // For top-level params always use default language data, regardless of
    // which language chip the user had selected when they tapped Save.
    final _topLevelLangs =
        context.read<LanguageProvider>().languageList?.data ?? [];
    final _defaultLangId = _topLevelLangs.isNotEmpty
        ? (_topLevelLangs
                  .firstWhere(
                    (l) => l.isDefault == "1",
                    orElse: () => _topLevelLangs.first,
                  )
                  .adminLangIdForFcm ??
              "")
        : "";

    // Use current text fields when on the default chip, or saved map entry
    // when on a non-default chip — avoids ?? fallback reading wrong-language data.
    final bool _onDefaultChip =
        !_langManager.isMultiLanguage ||
        _langManager.selectedLanguageId == _defaultLangId;
    final _defaultData = _langManager.translationMap[_defaultLangId];

    params["name"] = _onDefaultChip
        ? edtProductName.text.toString()
        : (_defaultData?.name ?? "");
    params["tag_ids"] = _buildTagIdString(selectedTags);
    params["tax_id"] = productTaxId.isEmpty ? "0" : productTaxId;
    params["brand_id"] = productBrandId.isEmpty ? "0" : productBrandId;
    params["description"] = base64Encode(
      utf8.encode(
        _onDefaultChip ? htmlDescription : (_defaultData?.description ?? ""),
      ),
    );
    params["type"] = "attribute";
    // One image shared across the generated combos (per-variant images are a
    // future enhancement).
    params["image_mode"] = "global";
    params["seller_id"] = Constant.session.getData("user_id");
    params["is_unlimited_stock"] =
        productStockType == ProductStockType.unlimited ? "1" : "0";
    params["meta_title"] = _onDefaultChip
        ? edtMetaTitle.text.toString()
        : (_defaultData?.metaTitle ?? "");
    params["meta_keywords"] = _onDefaultChip
        ? edtMetaKeywords.text.toString()
        : (_defaultData?.metaKeywords ?? "");
    params["schema_markup"] = _onDefaultChip
        ? edtSchemaMarkup.text.toString()
        : (_defaultData?.schemaMarkup ?? "");
    params["meta_description"] = _onDefaultChip
        ? edtMetaDescription.text.toString()
        : (_defaultData?.metaDescription ?? "");
    params["barcode"] = edtBarcode.text.toString();

    // Build translations JSON — delegated to the language manager.
    final translationsJson = _langManager.buildTranslationsJson();
    if (translationsJson != null) {
      params["translations"] = translationsJson;
    }

    params["category_id"] = productCategoryId;
    params["manufacturer"] = _onDefaultChip
        ? edtProductManufacturer.text.toString()
        : (_defaultData?.manufacturer ?? "");
    params["made_in"] = productMadeInId;
    params["shipping_type"] = "undefined";
    params["pincode_ids_exc"] = "undefined";
    params["return_status"] = returnable == Returnable.yes ? "1" : "0";
    params["return_days"] = returnable == Returnable.yes
        ? edtProductReturnDays.text.toString()
        : "0";
    params["cancelable_status"] = cancellable == Cancellable.yes ? "1" : "0";
    params["till_status"] =
        (cancellable == Cancellable.no && productCancellableStatusId.isEmpty)
        ? "0"
        : productCancellableStatusId;
    ;
    params["cod_allowed_status"] = isCodAllowed == IsCodAllowed.yes ? "1" : "0";
    params["require_prescription"] =
        (Constant.session.getData("module_id") == "2" &&
            requirePrescription == RequirePrescription.yes)
        ? "1"
        : "0";
    params["max_allowed_quantity"] = edtProductTotalAllowedQuantity.text
        .toString();
    params["tax_included_in_price"] = "0";
    params["deleteImageIds"] = "${productDeletedOtherImages.toString()}";

    // Add-on groups attached to this product. Indexed keys because the params
    // map cannot repeat `addon_group_ids[]` the way the panel's FormData does;
    // Laravel reads either shape as one array. Nothing is sent when none are
    // selected — same as the panel, which appends no part in that case, so both
    // clients hand the server identical bodies.
    for (int i = 0; i < selectedAddonGroupIds.length; i++) {
      params["${ApiAndParams.addonGroupIds}[$i]"] = selectedAddonGroupIds[i];
    }

    Map<String, File> filesMap = {};

    if (selectedProductMainImage.isNotEmpty) {
      filesMap["image"] = File(selectedProductMainImage);
    }

    if (selectedProductOtherImages.isNotEmpty) {
      for (int i = 0; i < selectedProductOtherImages.length; i++) {
        filesMap["other_images[$i]"] = File(selectedProductOtherImages[i]);
      }
    }

    // Custom fields (admin-defined). Non-file values ride as one JSON param;
    // file values as their own multipart parts. Omit the JSON param when empty
    // so the server merges rather than clears the record's existing values.
    final String customFieldsJson =
        customFieldsFormKey.currentState?.valuesJson ?? "";
    if (customFieldsJson.isNotEmpty) {
      params[ApiAndParams.customFieldValues] = customFieldsJson;
    }
    customFieldsFormKey.currentState?.fileParams.forEach((key, path) {
      filesMap[key] = File(path);
    });

    print("parameters: ${params["seller_id"]}");

    await context
        .read<AddUpdateProductProvider>()
        .addOrUpdateProducts(
          params: params,
          filesMap: filesMap,
          context: context,
          isAdd: (widget.productId.isEmpty || widget.from == "duplicate"),
          mainImage: mainImage,
          otherImage: otherImage ?? [],
        )
        .then((value) async {
          if (value != null) {
            Navigator.pop(context, true);
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AddUpdateProductProvider>(
      builder: (context, addUpdateProductProvider, child) {
        return Scaffold(
          appBar: getAppBar(
            context: context,
            title: CustomTextLabel(
              jsonKey: widget.from == "duplicate"
                  ? titleCloneProductsLabel
                  : widget.productId.isEmpty
                  ? titleAddProductsLabel
                  : titleUpdateProductsLabel,
              style: TextStyle(color: ColorsRes.mainTextColor),
            ),
          ),
          bottomNavigationBar:
              (addUpdateProductProvider.sellerGetProductByIdState ==
                      SellerGetProductByIdState.loaded &&
                  addUpdateProductProvider.tagsState == TagsState.loaded)
              ? Row(
                  children: [
                    Expanded(
                      child: CustomShimmer(
                        height: 40,
                        width: context.width,
                        borderRadius: 10,
                        margin: EdgeInsetsDirectional.only(start: 10),
                      ),
                    ),
                    Expanded(
                      child: CustomShimmer(
                        height: 40,
                        width: context.width,
                        borderRadius: 10,
                        margin: EdgeInsetsDirectional.only(start: 10, end: 10),
                      ),
                    ),
                    Expanded(
                      child: CustomShimmer(
                        height: 40,
                        width: context.width,
                        borderRadius: 10,
                        margin: EdgeInsetsDirectional.only(end: 10),
                      ),
                    ),
                  ],
                )
              : Container(
                  constraints: BoxConstraints(maxHeight: 60),
                  padding: EdgeInsetsDirectional.symmetric(horizontal: 15),
                  child: StepperCounter(
                    firstCounterText: currentPage == 0 ? null : backLabel,
                    firstItemVoidCallback: () {
                      if (currentPage == 0) {
                        Navigator.pop(context);
                      } else {
                        currentPage--;
                        pageController.animateToPage(
                          currentPage,
                          duration: Duration(milliseconds: 500),
                          curve: Curves.ease,
                        );
                      }
                    },
                    secondCounterText: "${currentPage + 1}/4",
                    thirdCounterText: currentPage == 3
                        ? (widget.productId.isEmpty ||
                                  widget.from == "duplicate")
                              ? addProductLabel
                              : updateProductLabel
                        : "next",
                    thirdItemVoidCallback: () =>
                        pageChangeValidation(currentPage),
                  ),
                ),
          body:
              addUpdateProductProvider.sellerGetProductByIdState ==
                  SellerGetProductByIdState.loading
              ? Container(
                  child: CustomShimmer(
                    width: context.width,
                    height: context.height,
                    margin: EdgeInsetsDirectional.all(10),
                    borderRadius: 10,
                  ),
                )
              : addUpdateProductProvider.sellerGetProductByIdState ==
                    SellerGetProductByIdState.loaded
              ? PageView(
                  physics: NeverScrollableScrollPhysics(),
                  onPageChanged: (value) {
                    currentPage = value;
                    setState(() {});
                  },
                  controller: pageController,
                  children: [
                    // 2. Product images screen
                    Container(
                      padding: EdgeInsetsDirectional.all(15),
                      alignment: Alignment.center,
                      child: Center(
                        child: ListView(
                          shrinkWrap: true,
                          physics: const ClampingScrollPhysics(),
                          children: [productInfoWidgets()],
                        ),
                      ),
                    ),
                    // 2. Product images screen
                    Container(
                      padding: EdgeInsetsDirectional.all(15),
                      alignment: Alignment.center,
                      child: Center(
                        child: ListView(
                          shrinkWrap: true,
                          physics: const ClampingScrollPhysics(),
                          children: [productImagesSelectionWidgets()],
                        ),
                      ),
                    ),
                    // 2. Product images screen
                    Container(
                      padding: EdgeInsetsDirectional.all(15),
                      alignment: Alignment.center,
                      child: Center(
                        child: ListView(
                          shrinkWrap: true,
                          physics: const ClampingScrollPhysics(),
                          children: [productVariantsWidgets()],
                        ),
                      ),
                    ),
                    // 4. Product other settings screen
                    Container(
                      padding: EdgeInsetsDirectional.all(15),
                      alignment: Alignment.center,
                      child: Center(
                        child: ListView(
                          shrinkWrap: true,
                          physics: const ClampingScrollPhysics(),
                          children: [productOtherSettingsWidgets()],
                        ),
                      ),
                    ),
                  ],
                )
              : DefaultBlankItemMessageScreen(
                  height: context.height,
                  image: "something_went_wrong",
                  title: getTranslatedValue(context, oopsErrorLabel),
                  description: getTranslatedValue(
                    context,
                    oopsErrorMessageLabel,
                  ),
                  buttonTitle: getTranslatedValue(context, tryAgainLabel),
                  callback: () async {
                    await callApi();
                  },
                ),
        );
      },
    );
  }

  // 1. PRODUCT INFO SCREEN
  Widget productInfoWidgets() {
    return Column(
      crossAxisAlignment: .start,
      children: [
        _langManager.buildLanguageChipsWidget(),
        Divider(height: 1, color: ColorsRes.grey, thickness: 0),
        SizedBox(height: 10),
        _langManager.buildAutoTranslateButton(
          currentTagsText: edtProductTagsAdd.text,
        ),
        getSizedBox(height: 5),
        Row(
          children: [
            CustomTitleTextLabel(
              text: _langManager.fieldLabel(productNameLabel),
            ),
            if (_langManager.isDefaultLanguageSelected) requiredFieldSign(),
          ],
        ),
        getSizedBox(height: 5),
        editBoxWidget(
          maxlines: 1,
          context: context,
          edtController: edtProductName,
          validationFunction: (value) => _langManager.isDefaultLanguageSelected
              ? emptyValidation(
                  value!,
                  getTranslatedValue(context, enterProductNameLabel),
                )
              : optionalFieldValidation("", ""),
          label: _langManager.fieldLabel(productNameLabel),
          hint: getTranslatedValue(context, productNameHintLabel),
          bgcolor: Theme.of(context).cardColor,
          inputType: TextInputType.text,
        ),
        getSizedBox(height: 15),
        //for seo
        Column(
          mainAxisSize: .min,
          crossAxisAlignment: .start,
          children: [
            Row(
              children: [
                CustomTitleTextLabel(
                  text: _langManager.fieldLabel(schemaMarkupLabel),
                ),
                toolTipSign(),
              ],
            ),
            getSizedBox(height: 5),
            editBoxWidget(
              maxlines: 1,
              context: context,
              edtController: edtSchemaMarkup,
              validationFunction: (value) => optionalFieldValidation("", ""),
              label: _langManager.fieldLabel(schemaMarkupLabel),
              hint: getTranslatedValue(context, schemaMarkupHintLabel),
              bgcolor: Theme.of(context).cardColor,
              inputType: TextInputType.text,
            ),
            getSizedBox(height: 15),
            CustomTitleTextLabel(
              text: _langManager.fieldLabel(metaKeywordsLabel),
            ),
            getSizedBox(height: 5),
            editBoxWidget(
              maxlines: 1,
              context: context,
              edtController: edtMetaKeywords,
              validationFunction: (value) => optionalFieldValidation("", ""),
              label: _langManager.fieldLabel(metaKeywordsLabel),
              hint: getTranslatedValue(context, metaKeywordsHintLabel),
              bgcolor: Theme.of(context).cardColor,
              inputType: TextInputType.text,
            ),
            getSizedBox(height: 15),
            CustomTitleTextLabel(text: _langManager.fieldLabel(metaTitleLabel)),
            getSizedBox(height: 5),
            editBoxWidget(
              maxlines: 1,
              context: context,
              edtController: edtMetaTitle,
              validationFunction: (value) => optionalFieldValidation("", ""),
              label: _langManager.fieldLabel(metaTitleLabel),
              hint: getTranslatedValue(context, metaTitleHintLabel),
              bgcolor: Theme.of(context).cardColor,
              inputType: TextInputType.text,
            ),
            getSizedBox(height: 15),
            CustomTitleTextLabel(
              text: _langManager.fieldLabel(metaDescriptionLabel),
            ),
            getSizedBox(height: 5),
            editBoxWidget(
              maxlines: 1,
              context: context,
              edtController: edtMetaDescription,
              validationFunction: (value) => optionalFieldValidation("", ""),
              label: _langManager.fieldLabel(metaDescriptionLabel),
              hint: getTranslatedValue(context, metaDescriptionHintLabel),
              bgcolor: Theme.of(context).cardColor,
              inputType: TextInputType.text,
            ),
            getSizedBox(height: 15),
            CustomTitleTextLabel(jsonKey: barcodeLabel),
            getSizedBox(height: 5),
            editBoxWidget(
              maxlines: 1,
              context: context,
              edtController: edtBarcode,
              validationFunction: (value) => optionalFieldValidation("", ""),
              label: getTranslatedValue(context, barcodeLabel),
              hint: getTranslatedValue(context, barcodeHintLabel),
              bgcolor: Theme.of(context).cardColor,
              inputType: TextInputType.text,
            ),
            getSizedBox(height: 15),
          ],
        ),
        Row(
          crossAxisAlignment: .start,
          children: [
            Expanded(
              child: ItemSelectionWidget(
                labelJsonKey: productTaxLabel,
                labelJsonKeyHint: productTaxHintLabel,
                selectedValue: productTax,
                selectedValueId: productTaxId,
                voidCallback: () {
                  Navigator.pushNamed(context, taxesListScreen).then((value) {
                    if (value is TaxesData) {
                      productTax =
                          "${value.translations?.title} (${value.percentage}%)";
                      productTaxId = "${value.id}";
                    }
                    FocusManager.instance.primaryFocus?.unfocus();
                    setState(() {});
                  });
                },
                voidCallbackForClearField: () {
                  productTax = "";
                  productTaxId = "";
                  setState(() {});
                },
              ),
            ),
            getSizedBox(width: 10),
            Expanded(
              child: ItemSelectionWidget(
                labelJsonKey: productBrandLabel,
                labelJsonKeyHint: productBrandHintLabel,
                selectedValue: productBrand,
                selectedValueId: productBrandId,
                voidCallback: () {
                  Navigator.pushNamed(context, brandListScreen).then((value) {
                    if (value is BrandData) {
                      productBrand = "${value.translations?.name ?? ""}";
                      productBrandId = "${value.id}";
                    }
                    FocusManager.instance.primaryFocus?.unfocus();
                    setState(() {});
                  });
                },
                voidCallbackForClearField: () {
                  productBrand = "";
                  productBrandId = "";
                  setState(() {});
                },
              ),
            ),
          ],
        ),
        getSizedBox(height: 15),
        ItemSelectionWidget(
          labelJsonKey: productMadeInLabel,
          labelJsonKeyHint: productMadeInHintLabel,
          selectedValue: productMadeIn,
          selectedValueId: productMadeInId,
          voidCallback: () {
            Navigator.pushNamed(context, countriesListScreen).then((value) {
              if (value is CountriesData) {
                productMadeIn = "${value.translations?.name ?? ""}";
                productMadeInId = "${value.id}";
                setState(() {});
              }
              FocusManager.instance.primaryFocus?.unfocus();
            });
          },
          voidCallbackForClearField: () {
            productMadeIn = "";
            productMadeInId = "";
            setState(() {});
          },
        ),
        getSizedBox(height: 15),
        ItemSelectionWidget(
          labelJsonKey: productCategoryLabel,
          labelJsonKeyHint: productCategoryHintLabel,
          selectedValue: productCategory,
          selectedValueId: productCategoryId,
          isFieldRequired: true,
          voidCallback: () {
            Navigator.pushNamed(
              context,
              categoryListScreen,
              arguments: "product_add",
            ).then((value) {
              if (value is CategoryData) {
                productCategory = "${value.translations?.name}";
                productCategoryId = "${value.id}";
                setState(() {});
              }
              FocusManager.instance.primaryFocus?.unfocus();
            });
          },
        ),
        // Veg/non-veg and FSSAI are now seller-defined product custom fields
        // (module: product) rather than static columns — see CustomFieldsForm.
        // Admin-defined product custom fields, below Category/Type per design.
        CustomFieldsForm(
          key: customFieldsFormKey,
          module: ApiAndParams.customFieldModuleProduct,
          initialValues: productCustomFieldValues,
        ),
        getSizedBox(height: 15),
        CustomTitleTextLabel(text: _langManager.fieldLabel(productTagsLabel)),
        getSizedBox(height: 5),
        Consumer<TagsListProvider>(
          builder: (context, tagsListProvider, child) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: MultiTagAutoComplete(
                    key: ValueKey(
                      "tags_${tagsListProvider.tagsData.length}_${selectedTags.map((e) => e.id ?? e.name).join(',')}",
                    ),
                    allTags: tagsListProvider.tagsData,
                    initialTags: selectedTags,
                    onTagsChanged: (tags) {
                      selectedTags = tags;
                      setState(() {});
                    },
                    // New tag has no id; sent to API by name via _buildTagIdString.
                    onAddNewTag: (name) {},
                  ),
                ),
                getSizedBox(width: 8),
                // Browse full tag list (checkbox picker).
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: ColorsRes.subTitleTextColor),
                  ),
                  child: IconButton(
                    icon: Icon(Icons.list_alt, color: ColorsRes.appColor),
                    tooltip: getTranslatedValue(context, tagsLabel),
                    onPressed: () {
                      Navigator.pushNamed(
                        context,
                        tagsListScreen,
                        arguments: List<TagsData>.from(selectedTags),
                      ).then((value) {
                        if (value is List<TagsData>) {
                          selectedTags = value;
                        }
                        FocusManager.instance.primaryFocus?.unfocus();
                        setState(() {});
                      });
                    },
                  ),
                ),
              ],
            );
          },
        ),
        _addonGroupsPicker(),
        getSizedBox(height: 15),
        CustomTitleTextLabel(
          text: _langManager.fieldLabel(productManufacturerLabel),
        ),
        getSizedBox(height: 5),
        editBoxWidget(
          maxlines: 1,
          context: context,
          edtController: edtProductManufacturer,
          validationFunction: (value) => optionalFieldValidation("", ""),
          label: _langManager.fieldLabel(productManufacturerLabel),
          hint: getTranslatedValue(context, productManufacturerHintLabel),
          bgcolor: Theme.of(context).cardColor,
          inputType: TextInputType.text,
        ),
        getSizedBox(height: 15),
        Row(
          children: [
            Expanded(child: CustomTitleTextLabel(jsonKey: customPromptLabel)),
            Switch(
              inactiveTrackColor: ColorsRes.grey,
              activeTrackColor: ColorsRes.appColor,
              value: _useCustomPrompt,
              onChanged: (val) {
                setState(() {
                  _useCustomPrompt = val;
                });
              },
            ),
          ],
        ),
        getSizedBox(height: 10),
        if (_useCustomPrompt)
          editBoxWidget(
            maxlines: 1,
            context: context,
            edtController: edtCustomAiPrompt,
            validationFunction: (value) => optionalFieldValidation("", ""),
            label: getTranslatedValue(context, customPromptLabel),
            hint: getTranslatedValue(context, enterCustomAiPromptLabel),
            bgcolor: Theme.of(context).cardColor,
            inputType: TextInputType.text,
          ),
        SizedBox(height: (_useCustomPrompt) ? 20 : 5),
        Row(
          mainAxisAlignment: .center,
          crossAxisAlignment: .center,
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: CustomTitleTextLabel(
                      text: _langManager.fieldLabel(productDescriptionLabel),
                    ),
                  ),
                  if (_langManager.isDefaultLanguageSelected)
                    requiredFieldSign(),
                ],
              ),
            ),
            Consumer<GeminiDescriptionProvider>(
              builder: (context, geminiDescriptionProvider, _) {
                return Expanded(
                  flex: 2,
                  child: GestureDetector(
                    onTap:
                        geminiDescriptionProvider.state ==
                            GeminiGenerationState.loading
                        ? null
                        : () async {
                            if (Constant.demoMode == "1") {
                              showMessage(
                                context,
                                getTranslatedValue(
                                  context,
                                  demoModeMessageLabel,
                                ),
                                MessageType.error,
                              );
                            } else {
                              if (edtProductName.text.trim().isEmpty) {
                                showMessage(
                                  context,
                                  getTranslatedValue(
                                    context,
                                    productNameValidationMessageLabel,
                                  ),
                                  MessageType.error,
                                );
                                return;
                              }
                              if (_useCustomPrompt &&
                                  edtCustomAiPrompt.text.trim().isEmpty) {
                                showMessage(
                                  context,
                                  getTranslatedValue(
                                    context,
                                    customPromptMessageLabel,
                                  ),
                                  MessageType.error,
                                );
                                return;
                              } /* 
                            if (Constant.textGenKey.isEmpty) {
                              showMessage(context, getTranslatedValue(context, apiKeyMissingLabel), MessageType.error);
                              return;
                            } */

                              String content = _useCustomPrompt
                                  ? '${Constant.customPromptMessage} ${edtCustomAiPrompt.text}'
                                  : Constant.defaultPromptMessage(
                                      edtProductName.text.trim(),
                                    ).replaceAll(
                                      '{productName}',
                                      edtProductName.text.trim(),
                                    );

                              await geminiDescriptionProvider
                                  .generateDescription(content, context)
                                  .then((onValue) {
                                    if (geminiDescriptionProvider.state ==
                                        GeminiGenerationState.loaded) {
                                      if (htmlDescription.isEmpty) {
                                        showMessage(
                                          context,
                                          getTranslatedValue(
                                            context,
                                            somethingWentWrongLabel,
                                          ),
                                          MessageType.error,
                                        );
                                      } else {
                                        setState(() {
                                          htmlDescription =
                                              geminiDescriptionProvider
                                                  .description
                                                  .replaceAll(
                                                    RegExp(r'^```html\n|```$'),
                                                    '',
                                                  );
                                        });
                                      }
                                    } else {
                                      showMessage(
                                        context,
                                        geminiDescriptionProvider.message,
                                        MessageType.error,
                                      );
                                    }
                                  });
                            }
                          },
                    child: Container(
                      decoration: BoxDecoration(
                        color: ColorsRes.appColor,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child:
                          geminiDescriptionProvider.state ==
                              GeminiGenerationState.loading
                          ? CustomTextLabel(
                              jsonKey: loadingLabel,
                              style: TextStyle(color: ColorsRes.appColorWhite),
                              textAlign: TextAlign.center,
                            )
                          : CustomTextLabel(
                              jsonKey: generateDescriptionWithAiLabel,
                              style: TextStyle(color: ColorsRes.appColorWhite),
                              textAlign: TextAlign.center,
                            ),
                      padding: EdgeInsetsDirectional.only(
                        top: 5,
                        bottom: 5,
                        start: 20,
                        end: 20,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        getSizedBox(height: 20),
        Container(
          constraints: BoxConstraints(
            minWidth: MediaQuery.sizeOf(context).width,
            minHeight: 65,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: Theme.of(context).cardColor,
          ),
          child: Stack(
            children: [
              Container(
                padding: EdgeInsetsDirectional.all(10),
                child: htmlDescription.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.only(left: 20, top: 10),
                        child: Text(
                          getTranslatedValue(context, descriptionGoesHereLabel),
                          style: TextStyle(color: ColorsRes.subTitleTextColor),
                        ),
                      )
                    : Html(
                        data: htmlDescription,
                        style: {
                          "body": Style(
                            color: ColorsRes.mainTextColor,
                            margin: Margins.zero,
                          ),
                        },
                      ),
              ),
              PositionedDirectional(
                top: 0,
                end: 0,
                child: IconButton(
                  onPressed: () {
                    Navigator.pushNamed(
                      context,
                      htmlEditorScreen,
                      arguments: htmlDescription,
                    ).then((value) {
                      if (value != null) {
                        htmlDescription = value.toString().replaceAll(
                          RegExp(r'^```html\n|```$'),
                          '',
                        );
                        setState(() {});
                      }
                      FocusManager.instance.primaryFocus?.unfocus();
                    });
                  },
                  icon: Icon(Icons.edit, color: ColorsRes.appColor),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 2. PRODUCT IMAGE SCREEN
  Widget productImagesSelectionWidgets() {
    return Column(
      crossAxisAlignment: .start,
      children: [
        //Product Main Image
        Row(
          children: [
            CustomTitleTextLabel(jsonKey: productMainImageLabel),
            requiredFieldSign(),
          ],
        ),
        getSizedBox(height: 10),
        Row(
          children: [
            if (selectedProductMainImage.isNotEmpty)
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: ColorsRes.subTitleTextColor),
                  color: Theme.of(context).cardColor,
                ),
                height: 105,
                width: 105,
                child: Center(
                  child: imgWidget(
                    fileName: selectedProductMainImage,
                    height: 90,
                    width: 90,
                  ),
                ),
              ),
            if (selectedProductMainImage.isEmpty && productMainImage.isNotEmpty)
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: ColorsRes.subTitleTextColor),
                  color: Theme.of(context).cardColor,
                ),
                height: 105,
                width: 105,
                child: Center(
                  child: ClipRRect(
                    borderRadius: Constant.borderRadius10,
                    clipBehavior: Clip.antiAliasWithSaveLayer,
                    child: setNetworkImg(
                      image: productMainImage.toString(),
                      width: 90,
                      height: 90,
                      boxFit: BoxFit.fill,
                    ),
                  ),
                ),
              ),
            if (selectedProductMainImage.isNotEmpty ||
                productMainImage.isNotEmpty)
              getSizedBox(width: 10),
            Expanded(
              child: InkWell(
                onTap: () async {
                  FilePickerResult? result = await FilePicker.platform
                      .pickFiles(
                        type: FileType.custom,
                        allowedExtensions: ['jpg', 'jpeg', 'png'],
                      );

                  if (result != null && result.files.single.path != null) {
                    File pickedFile = File(result.files.single.path!);
                    debugPrint("Selected file path: ${pickedFile.path}");

                    // Check if file exists
                    if (!await pickedFile.exists()) {
                      debugPrint("File does not exist: ${pickedFile.path}");
                      return;
                    }

                    // Move file to a persistent location
                    File? savedFile = await saveFileToLocalStorage(pickedFile);

                    // Set state if valid
                    setState(() {
                      mainImage = savedFile;
                      selectedProductMainImage = savedFile!.path.toString();
                    });

                    debugPrint("File ready for upload: ${savedFile!.path}");
                  } else {
                    debugPrint("No file selected");
                  }
                },
                child: SizedBox(
                  height: 100,
                  child: DottedBorder(
                    options: RoundedRectDottedBorderOptions(
                      dashPattern: [5],
                      strokeWidth: 2,
                      radius: Radius.circular(10),
                      color: ColorsRes.subTitleTextColor,
                    ),
                    child: Container(
                      height: 100,
                      color: ColorsRes.appColorTransparent,
                      padding: EdgeInsetsDirectional.all(10),
                      child: Center(
                        child: Column(
                          children: [
                            defaultImg(
                              image: AppAssets.uploadIcon,
                              iconColor: ColorsRes.subTitleTextColor,
                              height: 40,
                              width: 40,
                            ),
                            CustomTextLabel(
                              jsonKey: uploadImageHereLabel,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: ColorsRes.subTitleTextColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        getSizedBox(height: 20),
        //Product Other Image
        CustomTitleTextLabel(jsonKey: productOtherImagesLabel),
        getSizedBox(height: 10),
        InkWell(
          onTap: () async {
            hasStoragePermissionGiven().then((value) async {
              if (value) {
                // Multiple file path
                FilePickerResult? result = await FilePicker.platform.pickFiles(
                  type: FileType.custom,
                  allowedExtensions: ['jpg', 'jpeg', 'png'],
                  allowMultiple: true, // Allow multiple selection
                );

                if (result != null) {
                  List<File> pickedFiles = result.paths
                      .where((path) => path != null)
                      .map((path) => File(path!))
                      .toList();

                  // Check if all files exist
                  for (var file in pickedFiles) {
                    if (!await file.exists()) {
                      debugPrint("File does not exist: ${file.path}");
                      return;
                    }
                  }

                  // Optionally save files to a persistent location
                  List<File> savedFiles = [];
                  for (var file in pickedFiles) {
                    File? savedFile = await saveFileToLocalStorage(file);
                    if (savedFile != null) {
                      savedFiles.add(savedFile);
                    }
                  }

                  // Update state
                  setState(() {
                    otherImage = savedFiles;
                    selectedProductOtherImages = savedFiles
                        .map((file) => file.path)
                        .toList();
                  });

                  debugPrint("Selected files ready for upload:");
                  for (var file in otherImage!) {
                    print(file.path);
                  }
                } else {
                  debugPrint("No files selected");
                }
              }
            });
          },
          child: DottedBorder(
            options: RoundedRectDottedBorderOptions(
              dashPattern: [5],
              strokeWidth: 2,
              radius: Radius.circular(10),
              color: ColorsRes.subTitleTextColor,
            ),
            child: Container(
              height: 100,
              color: ColorsRes.appColorTransparent,
              padding: EdgeInsetsDirectional.all(10),
              child: Center(
                child: Column(
                  children: [
                    defaultImg(
                      image: AppAssets.uploadIcon,
                      iconColor: ColorsRes.subTitleTextColor,
                      height: 40,
                      width: 40,
                    ),
                    CustomTextLabel(
                      jsonKey: uploadImagesHereLabel,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ColorsRes.subTitleTextColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (selectedProductOtherImages.isNotEmpty ||
            productOtherImages.isNotEmpty)
          getSizedBox(height: 15),
        if (selectedProductOtherImages.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) => Wrap(
              runSpacing: 15,
              spacing: constraints.maxWidth * 0.05,
              children: List.generate(
                selectedProductOtherImages.length,
                (index) => Stack(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: ColorsRes.subTitleTextColor),
                        color: Theme.of(context).cardColor,
                      ),
                      width: constraints.maxWidth * 0.3,
                      height: constraints.maxWidth * 0.3,
                      child: Center(
                        child: imgWidget(
                          fileName: selectedProductOtherImages[index],
                          width: 105,
                          height: 105,
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      end: -10,
                      top: -10,
                      child: IconButton(
                        onPressed: () {
                          selectedProductOtherImages.removeAt(index);
                          setState(() {});
                        },
                        icon: CircleAvatar(
                          backgroundColor: ColorsRes.appColorRed,
                          maxRadius: 10,
                          child: Icon(
                            Icons.close_rounded,
                            color: ColorsRes.appColorWhite,
                            size: 15,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (selectedProductOtherImages.isEmpty && productOtherImages.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) => Wrap(
              runSpacing: 15,
              spacing: constraints.maxWidth * 0.05,
              children: List.generate(
                productOtherImages.length,
                (index) => Stack(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: ColorsRes.subTitleTextColor),
                        color: Theme.of(context).cardColor,
                      ),
                      width: constraints.maxWidth * 0.3,
                      height: constraints.maxWidth * 0.3,
                      child: Center(
                        child: ClipRRect(
                          borderRadius: Constant.borderRadius10,
                          clipBehavior: Clip.antiAliasWithSaveLayer,
                          child: setNetworkImg(
                            image: productOtherImages[index].imageUrl
                                .toString(),
                            width: 110,
                            height: 110,
                            boxFit: BoxFit.fill,
                          ),
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      end: -10,
                      top: -10,
                      child: IconButton(
                        onPressed: () {
                          productDeletedOtherImages.add(
                            productOtherImages[index].id.toString(),
                          );
                          productOtherImages.removeAt(index);
                          setState(() {});
                        },
                        icon: CircleAvatar(
                          backgroundColor: ColorsRes.appColorRed,
                          maxRadius: 10,
                          child: Icon(
                            Icons.close_rounded,
                            color: ColorsRes.appColorWhite,
                            size: 15,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget ItemSelectionWidget({
    required String labelJsonKey,
    required String labelJsonKeyHint,
    required VoidCallback voidCallback,
    required String selectedValue,
    required String selectedValueId,
    bool? titleRequired = true,
    bool? isFieldRequired,
    VoidCallback? voidCallbackForClearField,
  }) {
    return Column(
      crossAxisAlignment: .start,
      children: [
        if (titleRequired == true)
          Row(
            children: [
              CustomTitleTextLabel(jsonKey: labelJsonKey),
              if (isFieldRequired == true) requiredFieldSign(),
            ],
          ),
        if (titleRequired == true) getSizedBox(height: 5),
        Container(
          height: 60,
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(start: 10),
                  child: CustomTextLabel(
                    text:
                        (selectedValue.isNotEmpty && selectedValueId.isNotEmpty)
                        ? selectedValue
                        : getTranslatedValue(context, labelJsonKeyHint),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selectedValue.isNotEmpty
                          ? ColorsRes.mainTextColor
                          : ColorsRes.subTitleTextColor,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                onPressed: voidCallback,
                icon: Icon(
                  Icons.edit_rounded,
                  color: ColorsRes.subTitleTextColor,
                  size: 20,
                ),
              ),
              if (isFieldRequired != true)
                IconButton(
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  onPressed: voidCallbackForClearField ?? () {},
                  icon: Icon(
                    Icons.clear,
                    color: ColorsRes.subTitleTextColor,
                    size: 20,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // 3. PRODUCT VARIANTS SCREEN
  Widget productVariantsWidgets() {
    return Column(
      crossAxisAlignment: .start,
      children: [
        CustomTitleTextLabel(jsonKey: productStockTypeLabel),
        getSizedBox(height: 5),
        Container(
          height: 60,
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: .spaceEvenly,
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    productStockType = ProductStockType.limited;
                    setState(() {});
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: Radio<ProductStockType>(
                          value: productStockType,
                          groupValue: ProductStockType.limited,
                          onChanged: (value) {
                            productStockType = ProductStockType.limited;
                            setState(() {});
                          },
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      Expanded(
                        child: CustomTextLabel(
                          jsonKey: productStockTypeLimitedLabel,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    productStockType = ProductStockType.unlimited;
                    setState(() {});
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: Radio<ProductStockType>(
                          value: productStockType,
                          groupValue: ProductStockType.unlimited,
                          onChanged: (value) {
                            productStockType = ProductStockType.unlimited;
                            setState(() {});
                          },
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      Expanded(
                        child: CustomTextLabel(
                          jsonKey: productStockTypeUnlimitedLabel,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        getSizedBox(height: 15),
        InkWell(
          onTap: openAttributePicker,
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            decoration: BoxDecoration(
              color: ColorsRes.appColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: ColorsRes.appColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.tune_rounded, size: 20, color: ColorsRes.appColor),
                getSizedBox(width: 8),
                CustomTextLabel(
                  jsonKey: selectedAttributeValues.isEmpty
                      ? selectAttributesLabel
                      : editAttributesLabel,
                  style: TextStyle(
                    color: ColorsRes.appColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
        getSizedBox(height: 15),
        if (variantsLength == 0)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: CustomTextLabel(
                jsonKey: selectAttributesHintLabel,
                textAlign: TextAlign.center,
                style: TextStyle(color: ColorsRes.subTitleTextColor),
              ),
            ),
          ),
        Column(
          crossAxisAlignment: .start,
          children: List.generate(variantsLength, (index) {
            return Container(
              margin: EdgeInsetsDirectional.only(bottom: 15),
              padding: EdgeInsetsDirectional.all(15),
              decoration: BoxDecoration(
                border: Border.all(color: ColorsRes.grey, width: 2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: .start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: .start,
                          children: [
                            CustomTitleTextLabel(
                              jsonKey: productAttributesLabel,
                            ),
                            getSizedBox(height: 5),
                            Container(
                              width: double.infinity,
                              padding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: ColorsRes.grey),
                              ),
                              child: CustomTextLabel(
                                text: comboLabel(index),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: ColorsRes.mainTextColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (productStockType == ProductStockType.limited)
                        getSizedBox(width: 10),
                      if (productStockType == ProductStockType.limited)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: .start,
                            children: [
                              Row(
                                children: [
                                  CustomTitleTextLabel(
                                    jsonKey: productStockLabel,
                                  ),
                                  requiredFieldSign(),
                                ],
                              ),
                              getSizedBox(height: 5),
                              editBoxWidget(
                                maxlines: 1,
                                context: context,
                                edtController: edtProductVariantStock[index],
                                validationFunction: (value) =>
                                    optionalFieldValidation(
                                      value!,
                                      getTranslatedValue(
                                        context,
                                        enterProductStockLabel,
                                      ),
                                    ),
                                label: getTranslatedValue(
                                  context,
                                  productStockLabel,
                                ),
                                hint: getTranslatedValue(
                                  context,
                                  productStockHintLabel,
                                ),
                                bgcolor: Theme.of(context).cardColor,
                                inputType: TextInputType.number,
                                focusNode: Platform.isIOS
                                    ? productVariantStockFocus
                                    : null,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  CustomNumberTextInputFormatter(),
                                ],
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  getSizedBox(height: 15),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: .start,
                          children: [
                            Row(
                              children: [
                                CustomTitleTextLabel(
                                  jsonKey: productPriceLabel,
                                ),
                                requiredFieldSign(),
                              ],
                            ),
                            getSizedBox(height: 5),
                            editBoxWidget(
                              maxlines: 1,
                              context: context,
                              edtController: edtProductVariantPrice[index],
                              validationFunction: (value) =>
                                  optionalFieldValidation(
                                    value!,
                                    getTranslatedValue(
                                      context,
                                      enterProductPriceLabel,
                                    ),
                                  ),
                              label: getTranslatedValue(
                                context,
                                productPriceLabel,
                              ),
                              hint: getTranslatedValue(
                                context,
                                productPriceHintLabel,
                              ),
                              bgcolor: Theme.of(context).cardColor,
                              inputType: TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              focusNode: Platform.isIOS
                                  ? productVariantPriceFocus
                                  : null,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d+\.?\d*'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      getSizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: .start,
                          children: [
                            CustomTitleTextLabel(
                              jsonKey: productDiscountPriceLabel,
                            ),
                            getSizedBox(height: 5),
                            editBoxWidget(
                              maxlines: 1,
                              context: context,
                              edtController:
                                  edtProductVariantDiscountedPrice[index],
                              validationFunction: (value) =>
                                  optionalFieldValidation("", ""),
                              label: getTranslatedValue(
                                context,
                                productDiscountPriceLabel,
                              ),
                              hint: getTranslatedValue(
                                context,
                                productDiscountPriceHintLabel,
                              ),
                              bgcolor: Theme.of(context).cardColor,
                              inputType: TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              focusNode: Platform.isIOS
                                  ? productVariantDiscountedPriceFocus
                                  : null,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d+\.?\d*'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  getSizedBox(height: 15),
                  Column(
                    crossAxisAlignment: .start,
                    children: [
                      Row(
                        children: [
                          CustomTitleTextLabel(
                            jsonKey: productPurchasePriceLabel,
                          ),
                          Tooltip(
                            triggerMode: TooltipTriggerMode.tap,
                            showDuration: Duration(seconds: 5),
                            message: getTranslatedValue(
                              context,
                              purchasePriceTooltipLabel,
                            ),
                            child: Icon(
                              Icons.info,
                              color: ColorsRes.mainTextColor.withValues(
                                alpha: 0.8,
                              ),
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                      getSizedBox(height: 5),
                      editBoxWidget(
                        maxlines: 1,
                        context: context,
                        edtController: edtProductVariantPurchasePrice[index],
                        validationFunction: (value) =>
                            optionalFieldValidation("", ""),
                        label: getTranslatedValue(
                          context,
                          productPurchasePriceLabel,
                        ),
                        hint: getTranslatedValue(
                          context,
                          productPurchasePriceHintLabel,
                        ),
                        bgcolor: Theme.of(context).cardColor,
                        inputType: TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        focusNode: Platform.isIOS
                            ? productVariantPurchasePriceFocus
                            : null,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d+\.?\d*'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  getSizedBox(height: 15),
                  Row(
                    children: [
                      Expanded(
                        child: ItemSelectionWidget(
                          labelJsonKey: productStockStatusLabel,
                          labelJsonKeyHint: productStockStatusHintLabel,
                          voidCallback: () {
                            Navigator.pushNamed(
                              context,
                              productStockStatusScreen,
                            ).then((value) {
                              if (value is String) {
                                productVariantStockStatus[index] = "${value}";
                                setState(() {});
                              }
                              FocusManager.instance.primaryFocus?.unfocus();
                            });
                          },
                          selectedValue:
                              productVariantStockStatus[index].isNotEmpty
                              ? getTranslatedValue(
                                  context,
                                  productVariantStockStatus[index],
                                )
                              : "",
                          selectedValueId: "0",
                          isFieldRequired: true,
                        ),
                      ),
                    ],
                  ),
                  getSizedBox(height: 15),
                  Row(
                    children: [
                      Spacer(),
                      if (variantsLength != 1)
                        GestureDetector(
                          onTap: () {
                            showDialog(
                              context: context,
                              builder: (context) {
                                return AlertDialog(
                                  title: CustomTextLabel(
                                    jsonKey: deleteVariantLabel,
                                  ),
                                  backgroundColor: Theme.of(context).cardColor,
                                  surfaceTintColor:
                                      ColorsRes.appColorTransparent,
                                  content: CustomTextLabel(
                                    jsonKey:
                                        areYouSureYouWantToDeleteVariantMessageLabel,
                                    style: TextStyle(
                                      color: ColorsRes.mainTextColor,
                                      fontSize: 15,
                                    ),
                                  ),
                                  actions: [
                                    GestureDetector(
                                      onTap: () {
                                        Navigator.pop(context);
                                      },
                                      child: CustomTextLabel(
                                        jsonKey: cancelLabel,
                                        softWrap: true,
                                        style: TextStyle(
                                          color: ColorsRes.subTitleTextColor,
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    getSizedBox(width: 10),
                                    ChangeNotifierProvider(
                                      create: (context) =>
                                          DeleteProductProvider(),
                                      child: Consumer<DeleteProductProvider>(
                                        builder: (context, deleteProductProvider, child) {
                                          return GestureDetector(
                                            onTap: () async {
                                              if (widget.from == "update" &&
                                                  variantsList[index].id !=
                                                      null) {
                                                await deleteProductProvider
                                                    .deleteProducts(
                                                      params: {
                                                        "id":
                                                            variantsList[index]
                                                                .id
                                                                .toString(),
                                                      },
                                                      context: context,
                                                      from: "update_product",
                                                    )
                                                    .then((value) {
                                                      if (value != null) {
                                                        Navigator.pop(context);
                                                        removeVariant(index);
                                                        variantsLength--;
                                                        setState(() {});
                                                      }
                                                    });
                                              } else {
                                                Navigator.pop(context);
                                                removeVariant(index);
                                                variantsLength--;
                                                setState(() {});
                                              }
                                            },
                                            child:
                                                deleteProductProvider
                                                        .sellerProductDeleteState ==
                                                    SellerDeleteProductState
                                                        .loading
                                                ? Container(
                                                    height: 24,
                                                    width: 24,
                                                    child:
                                                        CircularProgressIndicator(
                                                          color: ColorsRes
                                                              .appColor,
                                                        ),
                                                  )
                                                : CustomTextLabel(
                                                    jsonKey: okLabel,
                                                    style: TextStyle(
                                                      color: ColorsRes.appColor,
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              color: ColorsRes.appColorRed,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              crossAxisAlignment: .center,
                              mainAxisAlignment: .center,
                              children: [
                                Icon(
                                  Icons.delete_forever_rounded,
                                  weight: 5,
                                  color: ColorsRes.appColorWhite,
                                  size: 20,
                                ),
                                getSizedBox(width: 5),
                                CustomTextLabel(
                                  jsonKey: removeLabel,
                                  style: TextStyle(
                                    color: ColorsRes.appColorWhite,
                                  ),
                                ),
                              ],
                            ),
                            padding: EdgeInsetsDirectional.only(
                              top: 5,
                              bottom: 5,
                              start: 20,
                              end: 20,
                            ),
                          ),
                        ),
                      if (variantsLength != 1) getSizedBox(width: 10),
                      Spacer(),
                    ],
                  ),
                ],
              ),
            );
          }),
        ),
        getSizedBox(height: 15),
      ],
    );
  }

  // 4. PRODUCT OTHER SETTING SCREEN VALIDATION
  Widget productOtherSettingsWidgets() {
    return Column(
      crossAxisAlignment: .start,
      children: [
        CustomTitleTextLabel(jsonKey: isReturnableLabel),
        getSizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: Container(
                height: 60,
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: .spaceEvenly,
                  children: [
                    GestureDetector(
                      onTap: () {
                        returnable = Returnable.no;
                        setState(() {});
                      },
                      child: Row(
                        children: [
                          Radio<Returnable>(
                            value: returnable,
                            groupValue: Returnable.no,
                            onChanged: (value) {
                              returnable = Returnable.no;
                              setState(() {});
                            },
                            visualDensity: VisualDensity.compact,
                          ),
                          CustomTextLabel(jsonKey: noLabel),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        returnable = Returnable.yes;
                        setState(() {});
                      },
                      child: Row(
                        children: [
                          Radio<Returnable>(
                            value: returnable,
                            groupValue: Returnable.yes,
                            onChanged: (value) {
                              returnable = Returnable.yes;
                              setState(() {});
                            },
                            visualDensity: VisualDensity.compact,
                          ),
                          CustomTextLabel(jsonKey: yesLabel),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            getSizedBox(width: 10),
            Expanded(
              child: editBoxWidget(
                maxlines: 1,
                context: context,
                isEditable: returnable == Returnable.yes,
                edtController: edtProductReturnDays,
                validationFunction: (value) => optionalFieldValidation(
                  value!,
                  getTranslatedValue(context, enterReturnDaysLabel),
                ),
                label: getTranslatedValue(context, returnDaysLabel),
                hint: getTranslatedValue(context, returnDaysHintLabel),
                bgcolor: Theme.of(context).cardColor,
                inputType: TextInputType.number,
                focusNode: Platform.isIOS ? productReturnDaysFocus : null,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  CustomNumberTextInputFormatter(),
                ],
              ),
            ),
          ],
        ),
        getSizedBox(height: 15),
        CustomTitleTextLabel(jsonKey: isCancellableLabel),
        getSizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: Container(
                height: 60,
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: .spaceEvenly,
                  children: [
                    GestureDetector(
                      onTap: () {
                        cancellable = Cancellable.no;
                        setState(() {});
                      },
                      child: Row(
                        children: [
                          Radio<Cancellable>(
                            value: cancellable,
                            groupValue: Cancellable.no,
                            onChanged: (value) {
                              cancellable = Cancellable.no;
                              setState(() {});
                            },
                            visualDensity: VisualDensity.compact,
                          ),
                          CustomTextLabel(jsonKey: noLabel),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        cancellable = Cancellable.yes;
                        setState(() {});
                      },
                      child: Row(
                        children: [
                          Radio<Cancellable>(
                            value: cancellable,
                            groupValue: Cancellable.yes,
                            onChanged: (value) {
                              cancellable = Cancellable.yes;
                              setState(() {});
                            },
                            visualDensity: VisualDensity.compact,
                          ),
                          CustomTextLabel(jsonKey: yesLabel),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            getSizedBox(width: 10),
            Expanded(
              child: ItemSelectionWidget(
                labelJsonKey: tillWhichStatusLabel,
                labelJsonKeyHint: tillWhichStatusHintLabel,
                selectedValue: getTranslatedValue(
                  context,
                  productCancellableStatus,
                ),
                selectedValueId: productCancellableStatusId,
                titleRequired: false,
                isFieldRequired: true,
                voidCallback: () {
                  if (cancellable == Cancellable.yes) {
                    Navigator.pushNamed(
                      context,
                      statusesListScreen,
                      arguments: "addProduct",
                    ).then((value) {
                      if (value is OrderStatusesData) {
                        productCancellableStatus = "${value.statusName}";
                        productCancellableStatusId = "${value.id}";
                        setState(() {});
                      }
                      FocusManager.instance.primaryFocus?.unfocus();
                    });
                  } else {
                    showMessage(
                      context,
                      getTranslatedValue(
                        context,
                        selectCancellableYesFirstLabel,
                      ),
                      MessageType.error,
                    );
                  }
                },
              ),
            ),
          ],
        ),
        getSizedBox(height: 15),
        /* CustomTitleTextLabel(
          jsonKey: totalAllowedQuantityLabel,
        ), */
        getSizedBox(height: 5),
        editBoxWidget(
          maxlines: 1,
          context: context,
          edtController: edtProductTotalAllowedQuantity,
          validationFunction: (value) => optionalFieldValidation(
            value!,
            getTranslatedValue(context, enterTotalAllowedQuantityLabel),
          ),
          label: getTranslatedValue(context, totalAllowedQuantityLabel),
          hint: getTranslatedValue(context, totalAllowedQuantityHintLabel),
          bgcolor: Theme.of(context).cardColor,
          inputType: TextInputType.number,
          focusNode: Platform.isIOS ? productTotalAllowedQuantityFocus : null,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            CustomNumberTextInputFormatter(),
          ],
        ),
        getSizedBox(height: 15),
        CustomTitleTextLabel(jsonKey: isCodAllowLabel),
        getSizedBox(height: 5),
        Container(
          height: 60,
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: .spaceEvenly,
            children: [
              GestureDetector(
                onTap: () {
                  isCodAllowed = IsCodAllowed.no;
                  setState(() {});
                },
                child: Row(
                  children: [
                    Radio<IsCodAllowed>(
                      value: isCodAllowed,
                      groupValue: IsCodAllowed.no,
                      onChanged: (value) {
                        isCodAllowed = IsCodAllowed.no;
                        setState(() {});
                      },
                      visualDensity: VisualDensity.compact,
                    ),
                    CustomTextLabel(jsonKey: noLabel),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () {
                  isCodAllowed = IsCodAllowed.yes;
                  setState(() {});
                },
                child: Row(
                  children: [
                    Radio<IsCodAllowed>(
                      value: isCodAllowed,
                      groupValue: IsCodAllowed.yes,
                      onChanged: (value) {
                        isCodAllowed = IsCodAllowed.yes;
                        setState(() {});
                      },
                      visualDensity: VisualDensity.compact,
                    ),
                    CustomTextLabel(jsonKey: yesLabel),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (Constant.session.getData("module_id") == "2") ...[
          getSizedBox(height: 15),
          CustomTitleTextLabel(jsonKey: requirePrescriptionLabel),
          getSizedBox(height: 5),
          Container(
            height: 60,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                GestureDetector(
                  onTap: () {
                    requirePrescription = RequirePrescription.no;
                    setState(() {});
                  },
                  child: Row(
                    children: [
                      Radio<RequirePrescription>(
                        value: requirePrescription,
                        groupValue: RequirePrescription.no,
                        onChanged: (value) {
                          requirePrescription = RequirePrescription.no;
                          setState(() {});
                        },
                        visualDensity: VisualDensity.compact,
                      ),
                      CustomTextLabel(jsonKey: noLabel),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    requirePrescription = RequirePrescription.yes;
                    setState(() {});
                  },
                  child: Row(
                    children: [
                      Radio<RequirePrescription>(
                        value: requirePrescription,
                        groupValue: RequirePrescription.yes,
                        onChanged: (value) {
                          requirePrescription = RequirePrescription.yes;
                          setState(() {});
                        },
                        visualDensity: VisualDensity.compact,
                      ),
                      CustomTextLabel(jsonKey: yesLabel),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  pageChangeValidation(int currentPage) {
    switch (currentPage) {
      case 0:
        // 1. PRODUCT INFO SCREEN VALIDATION
        productInfoValidation();
      case 1:
        // 2. PRODUCT IMAGE SCREEN VALIDATION
        productImageValidation();
      case 2:
        // 3. PRODUCT VARIANT SCREEN VALIDATION
        productVariantValidation();
      case 3:
        // 4. PRODUCT OTHER SETTING SCREEN VALIDATION
        productOtherSettingsValidation();
      default:
        showMessage(context, somethingWentWrongLabel, MessageType.error);
    }
  }

  // 1. PRODUCT INFO SCREEN VALIDATION
  void productInfoValidation() async {
    try {
      // Snapshot current chip's data before reading anything.
      _langManager.saveCurrentLanguageData();

      // Compulsory-field validation is only for the default language.
      // Determine which name/description to validate:
      //   • On default chip  → current text fields (just saved to map above)
      //   • On non-default chip → saved map entry for the default language
      final _valLangs =
          context.read<LanguageProvider>().languageList?.data ?? [];
      final _valDefaultId = _valLangs.isNotEmpty
          ? (_valLangs
                    .firstWhere(
                      (l) => l.isDefault == "1",
                      orElse: () => _valLangs.first,
                    )
                    .adminLangIdForFcm ??
                "")
          : "";

      final String _defaultName;
      final String _defaultDescription;

      if (!_langManager.isMultiLanguage ||
          _langManager.selectedLanguageId == _valDefaultId) {
        // On default language chip — current fields hold the default language data.
        _defaultName = edtProductName.text;
        _defaultDescription = htmlDescription;
      } else {
        // On a non-default chip — read from the saved default-language snapshot.
        final _defData = _langManager.translationMap[_valDefaultId];
        _defaultName = _defData?.name ?? "";
        _defaultDescription = _defData?.description ?? "";
      }

      if (_defaultName.trim().isEmpty) {
        showMessage(
          context,
          getTranslatedValue(context, productNameValidationMessageLabel),
          MessageType.error,
        );
      } else if (productCategory.isEmpty) {
        showMessage(
          context,
          getTranslatedValue(context, productCategoryValidationMessageLabel),
          MessageType.error,
        );
      } else if (_defaultDescription.isEmpty) {
        showMessage(
          context,
          getTranslatedValue(context, productDescriptionValidationMessageLabel),
          MessageType.error,
        );
      } else if (customFieldsFormKey.currentState?.validate() == false) {
        // Required custom field left blank — inline errors already shown on
        // this page, below Category/Type.
        showMessage(
          context,
          getTranslatedValue(context, fieldIsRequiredLabel),
          MessageType.error,
        );
      } else {
        currentPage++;
        pageController.animateToPage(
          currentPage,
          duration: Duration(milliseconds: 500),
          curve: Curves.ease,
        );
      }
    } catch (e) {
      showMessage(context, e.toString(), MessageType.error);
    }
  }

  // 2. PRODUCT IMAGE SCREEN VALIDATION
  void productImageValidation() async {
    try {
      if (selectedProductMainImage.isEmpty &&
          (widget.productId.isEmpty || widget.from == "duplicate")) {
        showMessage(
          context,
          getTranslatedValue(context, productMainImageValidationMessageLabel),
          MessageType.error,
        );
      } else {
        currentPage++;
        pageController.animateToPage(
          currentPage,
          duration: Duration(milliseconds: 500),
          curve: Curves.ease,
        );
      }
    } catch (e) {
      showMessage(context, e.toString(), MessageType.error);
    }
  }

  // 3. PRODUCT VARIANTS SCREEN VALIDATION
  void productVariantValidation() async {
    try {
      await allVariantFieldsValidation().then((value) {
        if (value == true) {
          currentPage++;
          pageController.animateToPage(
            currentPage,
            duration: Duration(milliseconds: 500),
            curve: Curves.ease,
          );
        }
      });
    } catch (e) {
      showMessage(context, e.toString(), MessageType.error);
    }
  }

  Future<bool> allVariantFieldsValidation() async {
    // Attribute products build their rows from the picker; require at least one.
    if (variantsLength == 0) {
      showMessage(
        context,
        getTranslatedValue(context, selectAttributesHintLabel),
        MessageType.error,
      );
      return false;
    }
    for (int index = 0; index < variantsLength; index++) {
      if (productStockType == ProductStockType.limited &&
          edtProductVariantStock[index].text.isEmpty &&
          productVariantStockStatus[index] == availableLabel) {
        showMessage(
          context,
          "${getTranslatedValue(context, inVariantLabel)} ${index + 1} ${getTranslatedValue(context, variantStockZeroValidationMessageLabel)}",
          MessageType.error,
        );
        return false;
      } else if (productStockType == ProductStockType.limited &&
          productVariantStockStatus[index] != soldOutLabel &&
          edtProductVariantStock[index].text.toDouble! <= 0.0) {
        showMessage(
          context,
          "${getTranslatedValue(context, inVariantLabel)} ${index + 1} ${getTranslatedValue(context, variantStockEmptyValidationMessageLabel)}",
          MessageType.error,
        );
        return false;
      } else if (edtProductVariantPrice[index].text.isEmpty) {
        showMessage(
          context,
          "${getTranslatedValue(context, inVariantLabel)} ${index + 1} ${getTranslatedValue(context, variantPriceEmptyValidationMessageLabel)}",
          MessageType.error,
        );
        return false;
      } else if (edtProductVariantPrice[index].text.toDouble! <= 0.0) {
        showMessage(
          context,
          "${getTranslatedValue(context, inVariantLabel)} ${index + 1} $variantPriceEmptyValidationMessageLabel",
          MessageType.error,
        );
        return false;
      } else if (edtProductVariantDiscountedPrice[index].text.isNotEmpty &&
          (edtProductVariantDiscountedPrice[index].text.toString().toDouble! >=
              edtProductVariantPrice[index].text.toString().toDouble!)) {
        showMessage(
          context,
          "${getTranslatedValue(context, inVariantLabel)} ${index + 1} ${getTranslatedValue(context, variantDiscountedPriceAndPriceValidationMessageLabel)}",
          MessageType.error,
        );
        return false;
      } else if (productVariantStockStatus[index].isEmpty) {
        showMessage(
          context,
          "${getTranslatedValue(context, inVariantLabel)} ${index + 1} ${getTranslatedValue(context, variantStockStatusEmptyValidationMessageLabel)}",
          MessageType.error,
        );
        return false;
      }
    }
    return true;
  }

  // 4. PRODUCT IMAGE SCREEN VALIDATION
  void productOtherSettingsValidation() async {
    try {
      if (cancellable == Cancellable.yes &&
          productCancellableStatusId.isEmpty) {
        showMessage(
          context,
          getTranslatedValue(
            context,
            productCancelableStatusSelectionValidationMessageLabel,
          ),
          MessageType.error,
        );
      } else if (returnable == Returnable.yes &&
          edtProductReturnDays.text.isEmpty) {
        showMessage(
          context,
          getTranslatedValue(
            context,
            productReturnableStatusSelectionValidationMessageLabel,
          ),
          MessageType.error,
        );
      } else {
        backendApiProcess();
      }
    } catch (e) {
      showMessage(context, e.toString(), MessageType.error);
    }
  }

  imgWidget({required String fileName, double? height, double? width}) {
    return GestureDetector(
      onTap: () {
        try {
          OpenFile.open(fileName);
        } catch (e) {
          showMessage(context, e.toString(), MessageType.error);
        }
      },
      child: fileName.split(".").last == "pdf"
          ? Center(
              child: defaultImg(
                image: AppAssets.pdfIcon,
                height: 50,
                width: 50,
              ),
            )
          : ClipRRect(
              borderRadius: Constant.borderRadius10,
              clipBehavior: Clip.antiAliasWithSaveLayer,
              child: Image.file(
                File(fileName),
                width: width ?? 90,
                height: height ?? 90,
                fit: BoxFit.fill,
              ),
            ),
    );
  }

  Widget requiredFieldSign() {
    return CustomTextLabel(
      text: " * ",
      style: TextStyle(
        color: ColorsRes.appColorRed,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget toolTipSign() {
    return Tooltip(
      triggerMode: TooltipTriggerMode.tap,
      showDuration: Duration(seconds: 5),
      message: getTranslatedValue(context, schemaMarkupInfoLabel),
      child: Icon(
        Icons.info,
        color: ColorsRes.mainTextColor.withValues(alpha: 0.8),
      ),
    );
  }

  Widget CustomTitleTextLabel({String? jsonKey, String? text}) {
    return CustomTextLabel(
      jsonKey: jsonKey,
      text: text,
      style: TextStyle(color: ColorsRes.mainTextColor.withValues(alpha: 0.8)),
    );
  }
}
