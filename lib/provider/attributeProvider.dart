import 'package:flutter/material.dart';
import 'package:project/helper/utils/generalImports.dart';

enum AttributeState { initial, loading, loaded, error }

/// Holds the attributes assigned to a category for the add/edit product
/// variant picker. Attributes are category-scoped (not paginated), so the
/// whole set loads at once and is cached by category id to avoid refetching
/// when the seller reopens the same category.
class AttributeProvider extends ChangeNotifier {
  String message = '';
  AttributeState state = AttributeState.initial;
  List<Attribute> attributes = [];

  /// Category the current [attributes] belong to; guards the cache.
  String? _loadedCategoryId;

  bool get isLoaded => state == AttributeState.loaded;

  /// Loads attributes for [categoryId]. No-ops when the same category is
  /// already loaded unless [forceRefresh] is set.
  Future<void> getAttributes({
    required BuildContext context,
    required String categoryId,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _loadedCategoryId == categoryId &&
        state == AttributeState.loaded) {
      return;
    }

    try {
      state = AttributeState.loading;
      attributes = [];
      notifyListeners();

      Map<String, dynamic> getData = await getAttributesApi(
        context: context,
        categoryId: categoryId,
      );

      if (getData[ApiAndParams.status].toString() == "1") {
        final dynamic raw = getData[ApiAndParams.data];
        attributes = (raw is List)
            ? raw
                  .whereType<Map<String, dynamic>>()
                  .map((e) => Attribute.fromJson(e))
                  .toList()
            : [];
        _loadedCategoryId = categoryId;
        state = AttributeState.loaded;
        notifyListeners();
      } else {
        state = AttributeState.error;
        notifyListeners();
        showMessage(
          context,
          getData[ApiAndParams.message],
          MessageType.warning,
        );
      }
    } catch (e) {
      message = e.toString();
      state = AttributeState.error;
      showMessage(context, message, MessageType.error);
      notifyListeners();
    }
  }

  /// Drops cached attributes — call when the category changes so the picker
  /// does not show a stale category's attributes.
  void clear() {
    attributes = [];
    _loadedCategoryId = null;
    state = AttributeState.initial;
    notifyListeners();
  }
}
