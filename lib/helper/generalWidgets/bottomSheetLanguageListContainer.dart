import 'package:flutter/material.dart';
import 'package:project/helper/utils/generalImports.dart';
import 'package:project/provider/homeMainScreenProvider.dart';

class BottomSheetLanguageListContainer extends StatefulWidget {
  const BottomSheetLanguageListContainer({Key? key}) : super(key: key);

  @override
  State<BottomSheetLanguageListContainer> createState() =>
      _BottomSheetLanguageListContainerState();
}

class _BottomSheetLanguageListContainerState
    extends State<BottomSheetLanguageListContainer> {
  /// Which row is ticked, held here rather than in the provider.
  ///
  /// Ticking a row is not a language change — the change happens on Change.
  /// Writing it to the provider made every tap rebuild the whole app tree and
  /// left the provider claiming a language the seller had not committed to, so
  /// dismissing the sheet leaked the abandoned pick.
  late String _selectedLanguageId;

  @override
  void initState() {
    super.initState();
    _selectedLanguageId = Constant.session.getData(
      SessionManager.keySelectedLanguageId,
    );
    // No fetch here. The list is cached by LanguageProvider and was already
    // loaded at splash; refetching on every open cost a request and made the
    // sheet open into a shimmer the seller had to wait through.
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        final List<LanguageListData> languages =
            languageProvider.languageList?.data ?? languageProvider.languages;

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: Constant.paddingOrMargin15,
              vertical: Constant.paddingOrMargin10,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(top: 4, bottom: 12),
                    decoration: BoxDecoration(
                      color: ColorsRes.subTitleTextColor.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Center(
                  child: CustomTextLabel(
                    jsonKey: changeLanguageLabel,
                    softWrap: true,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium!.merge(
                          TextStyle(
                            letterSpacing: 0.5,
                            fontWeight: FontWeight.w600,
                            color: ColorsRes.mainTextColor,
                          ),
                        ),
                  ),
                ),
                getSizedBox(height: 12),
                if (languageProvider.languageState == LanguageState.loaded ||
                    languageProvider.languageState ==
                        LanguageState.updating) ...[
                  RadioGroup<String>(
                    groupValue: _selectedLanguageId,
                    onChanged: (String? value) {
                      if (value != null) {
                        setState(() => _selectedLanguageId = value);
                      }
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int index = 0; index < languages.length; index++)
                          _languageRow(languages[index]),
                      ],
                    ),
                  ),
                  getSizedBox(height: 16),
                  gradientBtnWidget(
                    context,
                    10,
                    callback: () => _onChangePressed(languageProvider, languages),
                    otherWidgets: (languageProvider.languageState ==
                            LanguageState.updating)
                        ? CircularProgressIndicator(
                            color: ColorsRes.appColorWhite,
                          )
                        : CustomTextLabel(
                            jsonKey: changeLabel,
                            softWrap: true,
                            style:
                                Theme.of(context).textTheme.titleMedium!.merge(
                                      TextStyle(
                                        color: ColorsRes.appColorWhite,
                                        letterSpacing: 0.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                          ),
                  ),
                  getSizedBox(height: 10),
                ] else if (languageProvider.languageState ==
                    LanguageState.loading) ...[
                  for (int i = 0; i < 4; i++)
                    CustomShimmer(
                      height: 26,
                      width: double.maxFinite,
                      margin: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 10,
                      ),
                    ),
                  getSizedBox(height: 16),
                  CustomShimmer(height: 55, width: double.maxFinite),
                  getSizedBox(height: 10),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _languageRow(LanguageListData language) {
    final String id = language.id.toString();

    return GestureDetector(
      // The whole row is the target, not just the radio.
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _selectedLanguageId = id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  start: Constant.paddingOrMargin10,
                ),
                child: CustomTextLabel(text: _labelFor(language)),
              ),
            ),
            Radio<String>(
              activeColor: ColorsRes.appColor,
              value: id,
            ),
          ],
        ),
      ),
    );
  }

  /// "Gujarati - GU". Prefers the admin's display name, which is the language
  /// written in its own script; `name` is the English one.
  ///
  /// `display_name` arrives as the literal string "null" from some builds, so
  /// that is checked as a value, not only against null.
  String _labelFor(LanguageListData language) {
    final String? display = language.displayName;
    final bool hasDisplay =
        display != null && display != "null" && display.trim().isNotEmpty;
    final String name = hasDisplay ? display : (language.name ?? "");
    final String code = language.code?.toUpperCase() ?? "";

    return code.isEmpty || code == "NULL" ? name : "$name - $code";
  }

  void _onChangePressed(
    LanguageProvider languageProvider,
    List<LanguageListData> languages,
  ) {
    final String currentLangId = Constant.session.getData(
      SessionManager.keySelectedLanguageId,
    );

    // Already on this language with its translations loaded: nothing to fetch,
    // nothing to rebuild. Just close.
    if (_selectedLanguageId == currentLangId &&
        languageProvider.currentLanguage.isNotEmpty) {
      Navigator.pop(context);
      return;
    }

    languageProvider.getLanguageDataProvider(
      params: {
        ApiAndParams.system_type: "2",
        ApiAndParams.id: _selectedLanguageId,
      },
      context: context,
    ).then((value) {
      if (!mounted) return;
      if (value != true) return;

      // getLanguageDataProvider has just written the new language's
      // admin_lang_id_for_fcm, so read it back rather than searching the list.
      final String fcmToken =
          Constant.session.getData(SessionManager.keyFCMToken);
      final String adminLangIdForFcm = Constant.session.getData(
        SessionManager.keySelectedAdminLangIdForFcm,
      );
      if (fcmToken.isNotEmpty && adminLangIdForFcm.isNotEmpty) {
        updateFcmTokenApi(params: {
          ApiAndParams.fcmToken: fcmToken,
          ApiAndParams.languageId: adminLangIdForFcm,
        }).catchError((e) {
          debugPrint("Error updating FCM token language: $e");
          return <String, dynamic>{};
        });
      }

      // Read the provider before popping: the lambda must not capture this
      // bottom sheet's context, which is about to be disposed.
      final HomeMainScreenProvider homeProvider =
          context.read<HomeMainScreenProvider>();
      homeProvider.refreshAllPages(homeProvider.selectBottomMenu);
      Navigator.pop(context);
    });
  }
}
