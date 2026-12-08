import 'package:project/helper/utils/generalImports.dart';

/// Fetches the list of store modules (Grocery, Pharmacy, ...).
///
/// Guest-accessible: called from seller registration before login, so it hits
/// `api/modules` (no seller/delivery_boy prefix). Needs no token.
Future getModules() async {
  try {
    var response = await sendApiRequest(
      apiName: ApiAndParams.apiModules,
      params: {},
      isPost: false,
    );
    return json.decode(response);
  } catch (e) {
    rethrow;
  }
}
