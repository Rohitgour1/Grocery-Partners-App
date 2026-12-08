import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:project/helper/utils/generalImports.dart';

enum LanguageState {
  initial,
  loading,
  updating,
  loaded,
  error,
}

class LanguageProvider extends ChangeNotifier {
  LanguageState languageState = LanguageState.initial;
  LanguageJsonData? jsonData;
  Map<dynamic, dynamic> currentLanguage = {};
  Map<dynamic, dynamic> currentLocalOfflineLanguage = {};
  String languageDirection = "";
  List<LanguageListData> languages = [];
  LanguageList? languageList;
  String selectedLanguage = "0";

  /// Translations already fetched this session, keyed by language id. Backs the
  /// persistent cache so a second switch inside one session costs nothing.
  final Map<String, LanguageJsonData> _cachedLanguageData = {};

  /// Applies a translation payload to state and to the session keys.
  ///
  /// The one place that writes language state, so a cache hit and a fresh
  /// response cannot drift apart — that drift is how a cached language ends up
  /// rendering with the previous language's `admin_lang_id_for_fcm`.
  Future<void> _applyLanguageData(LanguageJsonData data) async {
    jsonData = data;
    languageDirection = data.data?.type ?? "ltr";
    currentLanguage = data.data?.jsonData ?? {};
    selectedLanguage = data.data?.id?.toString() ?? "0";

    Constant.session.setData(
      SessionManager.keySelectedLanguageId,
      data.data?.id?.toString() ?? "",
      false,
    );
    Constant.session.setData(
      SessionManager.keySelectedLanguageCode,
      data.data?.code?.toString() ?? "",
      false,
    );
    Constant.session.setData(
      SessionManager.keySelectedAdminLangIdForFcm,
      data.data?.adminLangIdForFcm?.toString() ?? "",
      false,
    );

    // The bundled English file backs `getTranslatedValue`'s last-resort lookup,
    // so a key missing from the active language still renders words.
    try {
      final String response =
          await rootBundle.loadString(Constant.getAssetsPath(4, "en"));
      setLocalLanguage(await json.decode(response));
    } catch (_) {}

    languageState = LanguageState.loaded;
    notifyListeners();
  }

  /// Reads a cached translation payload, or null when there is none to read.
  LanguageJsonData? _readCachedLanguage(String langId) {
    if (langId.isEmpty) return null;

    final LanguageJsonData? inMemory = _cachedLanguageData[langId];
    if (inMemory != null) return inMemory;

    final String cached = Constant.session.getData(
      "${SessionManager.keyCachedLanguageJsonPrefix}$langId",
    );
    if (cached.isEmpty) return null;

    try {
      final LanguageJsonData parsed =
          LanguageJsonData.fromJson(json.decode(cached));
      // An empty payload is worse than none: it would satisfy the cache check
      // and leave every label rendering as its own key.
      if (parsed.data?.jsonData == null || parsed.data!.jsonData!.isEmpty) {
        return null;
      }
      _cachedLanguageData[langId] = parsed;
      return parsed;
    } catch (e) {
      debugPrint("Failed to parse cached language data for $langId: $e");
      return null;
    }
  }

  Future getLanguageDataProvider({
    required Map<String, dynamic> params,
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    final String langId = params[ApiAndParams.id]?.toString() ??
        Constant.session.getData(SessionManager.keySelectedLanguageId);

    if (!forceRefresh) {
      final LanguageJsonData? cached = _readCachedLanguage(langId);
      if (cached != null) {
        await _applyLanguageData(cached);
        return true;
      }
    }

    languageState = LanguageState.updating;
    notifyListeners();

    try {
      Map<String, dynamic> getData =
          (await getSystemLanguageApi(context: context, params: params));

      if (getData[ApiAndParams.status].toString() == "1") {
        if (getData.containsKey(ApiAndParams.data)) {
          final LanguageJsonData parsed = LanguageJsonData.fromJson(getData);
          final String resolvedLangId = parsed.data?.id?.toString() ?? langId;

          if (resolvedLangId.isNotEmpty) {
            _cachedLanguageData[resolvedLangId] = parsed;
            Constant.session.setData(
              "${SessionManager.keyCachedLanguageJsonPrefix}$resolvedLangId",
              json.encode(getData),
              false,
            );
          }

          await _applyLanguageData(parsed);
          return true;
        }

        languageState = LanguageState.loaded;
        notifyListeners();
        return true;
      } else {
        languageState = LanguageState.error;
        notifyListeners();
        return null;
      }
    } catch (e) {
      debugPrint("API Error in getLanguageDataProvider: $e");

      // Offline: a language used before still renders in full.
      final LanguageJsonData? cached = _readCachedLanguage(langId);
      if (cached != null) {
        await _applyLanguageData(cached);
        return true;
      }

      // Never used before, so fall back to the bundled English file rather than
      // leaving the seller on a screen of raw translation keys.
      try {
        final String response =
            await rootBundle.loadString(Constant.getAssetsPath(4, "en"));
        final Map<dynamic, dynamic> local = await json.decode(response);
        currentLanguage = local;
        currentLocalOfflineLanguage = local;
        languageDirection = "ltr";
        languageState = LanguageState.loaded;
        notifyListeners();
        return true;
      } catch (localError) {
        debugPrint("Failed to load local language file: $localError");
      }

      languageState = LanguageState.error;
      showMessage(context, e.toString(), MessageType.error);
      notifyListeners();
      return null;
    }
  }

  Future getAvailableLanguageList({
    required Map<String, dynamic> params,
    required BuildContext context,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && languages.isNotEmpty) {
      languageState = LanguageState.loaded;
      return true;
    }

    if (!forceRefresh && _loadCachedLanguageList()) {
      notifyListeners();
      return true;
    }

    languageState = LanguageState.loading;
    notifyListeners();

    try {
      Map<String, dynamic> getData =
          (await getAvailableLanguagesApi(context: context, params: params));

      if (getData[ApiAndParams.status].toString() == "1") {
        if (getData.containsKey(ApiAndParams.data)) {
          languageList = LanguageList.fromJson(getData);
          languages = languageList?.data ?? [];

          Constant.session.setData(
            SessionManager.keyCachedAvailableLanguages,
            json.encode(getData),
            false,
          );
        }
      }

      languageState = LanguageState.loaded;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint("API Error in getAvailableLanguageList: $e");

      if (_loadCachedLanguageList()) {
        notifyListeners();
        return true;
      }

      // Nothing cached — offer English alone so the sheet has a row to draw
      // instead of an empty list with a dead Change button.
      languages = [
        LanguageListData(
          id: "1",
          name: "English",
          code: "en",
          isDefault: "1",
        ),
      ];
      languageState = LanguageState.loaded;
      notifyListeners();
      return true;
    }
  }

  /// Restores the language list from storage. Returns false when there is
  /// nothing usable cached, leaving state untouched for the caller to decide.
  bool _loadCachedLanguageList() {
    final String cached = Constant.session.getData(
      SessionManager.keyCachedAvailableLanguages,
    );
    if (cached.isEmpty) return false;

    try {
      final LanguageList parsed = LanguageList.fromJson(json.decode(cached));
      if (parsed.data == null || parsed.data!.isEmpty) return false;

      languageList = parsed;
      languages = parsed.data!;
      languageState = LanguageState.loaded;
      return true;
    } catch (e) {
      debugPrint("Failed to parse cached available languages: $e");
      return false;
    }
  }

  setLocalLanguage(Map<dynamic, dynamic> currentLocalLanguage) {
    currentLocalOfflineLanguage = currentLocalLanguage;
    notifyListeners();
  }

  setSelectedLanguage(String index) {
    selectedLanguage = index;
    notifyListeners();
  }
}
