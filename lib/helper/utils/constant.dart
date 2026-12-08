import 'package:flutter/material.dart';
import 'package:project/helper/utils/generalImports.dart';
export 'package:geolocator/geolocator.dart';
enum NetworkStatus { Online, Offline }
class Constant {
  static String hostUrl = "https://admin.otwgrocers.com/";
  static String packageName = "com.otwgrocers.seller";
  static String appStoreUrl = "https://testflight.apple.com/join/Bmx2ZdOf";
  static int animationDuration = 1;
  static String playStoreUrl = "https://play.google.com/store/apps/details?id=$packageName";
  static int minimumRequiredMobileNumberLength = 7;
  static int messageDisplayDuration = 3500;
  static String appName = "OTW Grocers Partner";
  static String customPromptMessage = "Generate a detailed HTML-formatted product description based on the following custom input don\'t include image:";
  static String defaultPromptMessage(String productName) =>
      'Generate a long, engaging HTML-formatted description for a product named "$productName". Highlight its features, benefits, and unique qualities  Note:don\'t include image.';
  static String appStoreId = "app_store_id_here";
  static String demoMode = "0";
  static Map cityAddressMap = {};
  static String appKey = "app";
  static String selfPickupMode = "0";
  static String doorStepMode = "0";
  static GlobalKey<NavigatorState> navigatorKay = GlobalKey<NavigatorState>();
  static int appLoginType = 3;
  static int defaultDataLoadLimitAtOnce = 20;
  static int defaultImagesLoadLimitAtOnce = 50;
  static BorderRadius borderRadius5 = BorderRadius.circular(5);
  static BorderRadius borderRadius7 = BorderRadius.circular(7);
  static BorderRadius borderRadius10 = BorderRadius.circular(10);
  static BorderRadius borderRadius13 = BorderRadius.circular(13);
  static late SessionManager session;
  static int searchHistoryListLimit = 20;
  static List<String> themeList = ["System default", "Light", "Dark"];
  static List<String> orderStatusIcons = [
    "order_status_all_orders",
    "order_status_payment_pending",
    "order_status_received",
    "order_status_processed",
    "order_status_shipped",
    "order_status_out_for_delivery",
    "order_status_delivered",
    "order_status_cancelled",
    "order_status_returned",
  ];
  static List<String> orderStatusIconsSelfPickup = [
    "order_status_all_orders",
    "order_status_payment_pending",
    "order_status_processed",
    "order_status_shipped",
    "order_status_delivered",
    "order_status_cancelled",
    "order_status_returned",
  ];
  static String currency = "";
  static String currencyCode = "";
  static String currencyDecimalPoint = "0";
  static String privacyPolicy = "";
  static String termsConditions = "";
  static String appMaintenanceMode = "";
  static String appMaintenanceModeRemark = "";
  static String viewCustomerDetail = "1";
  static String sellerCommission = "0";
  static String deliveryBoyCommission = "0";
  static String enableRoadPathTracking = "0";
  static String getAssetsPath(int folder, String filename) {
    String path = "";
    switch (folder) {
      case 0:
        path = "assets/images/$filename";
        break;
      case 1:
        path = "assets/svg/$filename.svg";
        break;
      case 2:
        path = "assets/language/$filename.json";
        break;
      case 3:
        path = "assets/animation/$filename.json";
        break;
      case 4:
        path = "assets/$filename.json";
      case 5:
        path = "assets/mapTheme/$filename.json";
      case 6:
        path = "assets/svg/logo/$filename.svg";
    }
    return path;
  }
  static double paddingOrMargin2 = 2.00;
  static double paddingOrMargin3 = 3.00;
  static double paddingOrMargin5 = 5.00;
  static double paddingOrMargin7 = 7.00;
  static double paddingOrMargin8 = 8.00;
  static double paddingOrMargin10 = 10.00;
  static double paddingOrMargin12 = 12.00;
  static double paddingOrMargin14 = 14.00;
  static double paddingOrMargin15 = 15.00;
  static double paddingOrMargin18 = 18.00;
  static double paddingOrMargin20 = 20.00;
  static double paddingOrMargin25 = 20.00;
  static double paddingOrMargin30 = 30.00;
  static double paddingOrMargin40 = 40.00;
  static Future<String> getGetMethodUrlWithParams(
    String mainUrl,
    Map params,
  ) async {
    if (params.isNotEmpty) {
      mainUrl = "$mainUrl?";
      for (int i = 0; i < params.length; i++) {
        mainUrl =
            "$mainUrl${i == 0 ? "" : "&"}${params.keys.toList()[i]}=${params.values.toList()[i]}";
      }
    }
    return mainUrl;
  }
  static String getOrderStatusDisplayName(
    BuildContext context,
    String id, {
    bool isReturn = false,
  }) {
    if (isReturn) {
      switch (id) {
        case "0":
          return orderReturnStatusDisplayNamesAllOrdersLabel;
        case "1":
          return orderReturnStatusDisplayNamesPendingLabel;
        case "2":
          return orderReturnStatusDisplayNamesApprovedLabel;
        case "3":
          return orderReturnStatusDisplayNamesRejectedLabel;
        case "4":
          return orderReturnStatusDisplayNamesDeliveryBoyAssignedLabel;
        case "5":
          return orderReturnStatusDisplayNamesOutForPickupLabel;
        case "6":
          return orderReturnStatusDisplayNamesReceivedFromCustomerLabel;
        case "7":
          return orderReturnStatusDisplayNamesCancelledLabel;
        case "8":
          return orderReturnStatusDisplayNamesReturnToSellerLabel;
        default:
          return notAssignLabel;
      }
    } else {
      switch (id) {
        case "0":
          return orderReturnStatusDisplayNamesAllOrdersLabel;
        case "1":
          return orderStatusDisplayNamesAwaitingLabel;
        case "2":
          return orderStatusDisplayNamesReceivedLabel;
        case "3":
          return orderStatusDisplayNamesProcessedLabel;
        case "4":
          return orderStatusDisplayNamesShippedLabel;
        case "5":
          return orderStatusDisplayNamesOutForDeliveryLabel;
        case "6":
          return orderStatusDisplayNamesDeliveredLabel;
        case "7":
          return orderStatusDisplayNamesCancelledLabel;
        case "8":
          return orderStatusDisplayNamesReturnedLabel;
        case "9":
          return orderStatusDisplayNamesPendingLabel;
        case "10":
          return orderStatusDisplayNamesReadyForPickupLabel;
        case "11":
          return orderStatusDisplayNamesPickedUpLabel;
        default:
          return notAssignLabel;
      }
    }
  }
  static String formatDateTime(
    String dateTimeString, {
    String format = 'dd MMM yyyy, hh:mm a',
  }) {
    try {
      DateTime dateTime = DateTime.parse(dateTimeString).toLocal();
      return DateFormat(format).format(dateTime);
    } catch (e) {
      return '';
    }
  }
  static String formatDouble(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    } else {
      return value.toStringAsFixed(2);
    }
  }
}