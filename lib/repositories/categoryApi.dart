import 'package:flutter/material.dart';
import 'package:project/helper/utils/generalImports.dart';

Future<Map<String, dynamic>> getCategoryListRepository(
    {required Map<String, dynamic> params}) async {
  try {
    var response = await sendApiRequest(
        apiName: /* ApiAndParams.apiMainCategories */ ApiAndParams.apiSellerCategoriesList, params: params, isPost: false);

    return json.decode(response);
  } catch (e) {
    debugPrint("Error in getCategoryListRepository: ${e.toString()}");
    rethrow;
  }
}

Future<Map<String, dynamic>> getMainCategoryListRepository({String moduleId = ""}) async {
  try {
    // final sellerId = Constant.session.getData("id");
    final bool isLoggedIn = Constant.session.isUserLoggedIn();
    final String apiName = isLoggedIn
        ? ApiAndParams.apiCategories
        : "${ApiAndParams.seller}/${ApiAndParams.apiCategories}";
    Map<String, dynamic> params = {};
    var response = await sendApiRequest(
        apiName: apiName,
        params: /* sellerId.isNotEmpty ? {ApiAndParams.sellerId: sellerId} :  */params,
        isPost: false,
        // Scope categories to the module picked on the registration form.
        moduleIdOverride: moduleId);

    return json.decode(response);
  } catch (e) {
    debugPrint("Error in getMainCategoryListRepository: ${e.toString()}");
    rethrow;
  }
}
