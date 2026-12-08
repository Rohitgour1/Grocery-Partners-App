import 'package:flutter/material.dart';
import 'package:project/helper/utils/generalImports.dart';
import 'package:project/models/productList.dart';

enum CategoryState {
  initial,
  loading,
  loaded,
  error,
}

class CategoryListProvider extends ChangeNotifier {
  CategoryState categoryState = CategoryState.initial;
  String message = '';
  List<CategoryData> categories = [];
  Map<String, List<CategoryData>> subCategoriesList = {};
  List<String> selectedCategoryIdsList = ["0"];
  List<String> selectedCategoryNamesList = ["All"];
  String currentSelectedCategoryId = "0";
  bool startedApiCalling = false;
  List<String> selectedCategories = [];
  List<String> selectedCategoriesNames = [];

  // --- Inline product browse (tapping a leaf category in browse mode) ---
  // A leaf has no sub-categories, so instead of drilling it shows that
  // category's products inside this same screen.
  bool showingProducts = false;
  CategoryState productsState = CategoryState.initial;
  List<ProductListItem> categoryProducts = [];
  String productsCategoryName = "";

  /// Loads the seller's products for a leaf category and flips the screen into
  /// product-browse mode.
  ///
  /// The seller `get_products` endpoint currently ignores the category filter
  /// param (verified: `?category_id=369` returns products from every category),
  /// so this does two things: sends `category_ids` (the param the customer app
  /// filters with, in case the backend honours it) AND filters client-side by
  /// each product's `category_id`. A generous limit is used so the client-side
  /// filter sees the whole catalog rather than just the first page.
  Future<void> getCategoryProducts({
    required String categoryId,
    required String categoryName,
    required BuildContext context,
  }) async {
    showingProducts = true;
    productsCategoryName = categoryName;
    productsState = CategoryState.loading;
    categoryProducts = [];
    notifyListeners();
    try {
      final params = <String, dynamic>{
        ApiAndParams.type: "all",
        "category_ids": categoryId,
        ApiAndParams.limit: "200",
        ApiAndParams.offset: "0",
      };
      final response =
          await getProductListApi(context: context, params: params);
      if (response[ApiAndParams.status].toString() == "1") {
        final all = ProductList.fromJson(response).data ?? [];
        // Safety net: keep only products that actually belong to this category,
        // since the endpoint does not filter server-side yet.
        categoryProducts =
            all.where((p) => p.categoryId == categoryId).toList();
      } else {
        categoryProducts = [];
      }
      productsState = CategoryState.loaded;
      notifyListeners();
    } catch (e) {
      message = e.toString();
      productsState = CategoryState.error;
      notifyListeners();
    }
  }

  /// Leaves product-browse mode (back to the category grid).
  void exitProductBrowse() {
    showingProducts = false;
    categoryProducts = [];
    productsState = CategoryState.initial;
    notifyListeners();
  }

  getCategoryApiProvider({
    required Map<String, String> params,
    required BuildContext context,
    bool showError = true,
  }) async {
    categoryState = CategoryState.loading;
    notifyListeners();
    try {
      var getCategoryData = await getCategoryListRepository(params: params);

      if (getCategoryData[ApiAndParams.status].toString() == "1") {
        Category category = Category.fromJson(getCategoryData);
        categories = category.data ?? [];

        categoryState = CategoryState.loaded;
        notifyListeners();
      } else {
        categories = [];
        categoryState = CategoryState.loaded;
        if (showError) {
          showMessage(
              context, getCategoryData[ApiAndParams.message], MessageType.error);
        }
        notifyListeners();
      }
    }catch (e) {
      message = e.toString();
      categoryState = CategoryState.error;
      notifyListeners();
    }
  }

  setCategoryList(List<CategoryData> categoriesList) {
    categories = categoriesList;
    notifyListeners();
  }

  setCategoryData(int index) {
    // Leaving product-browse mode whenever the breadcrumb jumps to a level.
    showingProducts = false;
    categoryProducts = [];
    currentSelectedCategoryId = selectedCategoryIdsList[index];
    // The cache is keyed inconsistently, so a breadcrumb level may be absent
    // (e.g. after leaving product-browse); guard against a null-cast crash.
    final cachedLevel = subCategoriesList["$index"];
    if (cachedLevel != null) {
      setCategoryList(cachedLevel);
    }

    if (index == 0) {
      selectedCategoryIdsList.clear();
      selectedCategoryNamesList.clear();
      selectedCategoryIdsList = ["0"];
      selectedCategoryNamesList = ["All"];
      currentSelectedCategoryId = "0";
    } else {
      selectedCategoryIdsList.removeRange(
          index, selectedCategoryIdsList.length - 1);
      selectedCategoryNamesList.removeRange(
          index, selectedCategoryNamesList.length - 1);
    }

    notifyListeners();
  }

  getCategoryApiProviderForRegistration(
      {required BuildContext context, String moduleId = ""}) async {
    try {
      var getCategoryData =
          await getMainCategoryListRepository(moduleId: moduleId);
      if (getCategoryData[ApiAndParams.status].toString() == "1") {
        Category category = Category.fromJson(getCategoryData);
        categories = category.data ?? [];
        categoryState = CategoryState.loaded;
        notifyListeners();
      } else {
        categoryState = CategoryState.error;
        Navigator.pop(context);
        showMessage(context, getCategoryData[ApiAndParams.message],
            MessageType.warning);
        notifyListeners();
      }
    }catch (e) {
      message = e.toString();
      Navigator.pop(context);
      categoryState = CategoryState.error;
      showMessage(context, message, MessageType.error);
      notifyListeners();
    }
  }

  addOrRemoveCategoryFromSelection(String id, String name) {
    if (selectedCategories.contains(id)) {
      selectedCategories.remove(id);
      selectedCategoriesNames.remove(name);
    } else {
      selectedCategories.add(id);
      selectedCategoriesNames.add(name);
    }
    notifyListeners();
  }
}
