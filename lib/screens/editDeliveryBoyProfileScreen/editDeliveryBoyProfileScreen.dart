import 'package:flutter/material.dart';
import 'package:project/helper/utils/generalImports.dart';
import 'package:project/models/userProfile.dart';

class EditDeliveryBoyProfileScreen extends StatefulWidget {
  final String from;

  EditDeliveryBoyProfileScreen({Key? key, required this.from}) : super(key: key);

  @override
  State<EditDeliveryBoyProfileScreen> createState() => _EditDeliveryBoyProfileScreenState();
}

class _EditDeliveryBoyProfileScreenState extends State<EditDeliveryBoyProfileScreen> {
  bool isLoading = false;
  String selectedImagePath = "";

  final globalKeyPersonalInformationWidgetState = GlobalKey<DeliveryBoyPersonalInformationWidgetState>();

  // Admin-defined delivery-boy custom fields (module: delivery_boy). Rendered
  // on the personal step; captured into registrationData so both the register
  // (page 0) and edit (page 1) saves carry them.
  final deliveryBoyCustomFieldsFormKey = GlobalKey<CustomFieldsFormState>();
  CustomFieldValues deliveryBoyCustomFieldValues = CustomFieldValues.empty;

  Map<String, dynamic> registrationData = {};
  Map<String, String> registrationDataFiles = {};
  late Timer timer;
  int logoutTimerSeconds = 10;
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero).then((value) {
      if (widget.from.isEmpty) {
        registrationData[ApiAndParams.email] = Constant.session.getData(SessionManager.email);
        context.read<UserProfileProvider>().getProfile(context: context).then((value) {
          if (value is UserProfile) {
            // 'name' => 'required',
            // 'email' => 'email|required|unique:admins,email,'.$request->admin_id,
            // 'mobile' => 'required',
            // 'confirm_password' => 'same:password',
            // 'dob' => 'required',
            // 'bonus_percentage' => 'required',
            // 'ifsc_code' => 'required',
            // 'bank_name' => 'required',
            // 'bank_account_number' => 'required',
            // 'account_name' => 'required',
            // 'address' => 'required',
            // 'city_id' => 'required',
            // 'status' => 'required',

            UserProfileDeliveryBoy? deliveryBoy = value.data?.admin?.deliveryBoy!;

            registrationData["admin_id"] = deliveryBoy?.adminId?.toString() ?? "";
            registrationData["id"] = deliveryBoy?.id?.toString() ?? "";
            registrationData["name"] = deliveryBoy?.name?.toString() ?? "";
            registrationData["email"] = value.data?.admin?.email?.toString() ?? "";
            registrationData["mobile"] = deliveryBoy?.mobile?.toString() ?? "";
            registrationData["dob"] = deliveryBoy?.dob?.toString() ?? "";
            registrationData["bonus_percentage"] = deliveryBoy?.bonusPercentage?.toString() ?? "";
            registrationData["city_id"] = deliveryBoy?.cityId?.toString() ?? "";
            registrationData["status"] = deliveryBoy?.status?.toString() ?? "";
            registrationData["cities"] = deliveryBoy?.cities ?? [];
            registrationData["bonus_type"] = deliveryBoy?.bonusType ?? "0";
            deliveryBoyCustomFieldValues = deliveryBoy?.customFieldValues ?? CustomFieldValues.empty;
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: getAppBar(
        context: context,
        title: CustomTextLabel(
          jsonKey: titleProfileLabel,
          style: TextStyle(
            color: ColorsRes.mainTextColor,
          ),
        ),
      ),
      body: Consumer<UserProfileProvider>(
        builder: (context, userProfileProvider, _) {
          if (userProfileProvider.profileState == ProfileState.loaded ||
              (userProfileProvider.profileState == ProfileState.initial || widget.from.isNotEmpty)) {
            return Stack(
              children: [
                Form(key: _formKey,
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: EdgeInsetsDirectional.only(start: 5, end: 5),
                          children: [
                            if (widget.from.isNotEmpty)
                              Container(
                                decoration: BoxDecoration(
                                  color: ColorsRes.appColorRed.shade100,
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                padding: EdgeInsetsDirectional.only(start: 10, end: 10, top: 5, bottom: 5),
                                margin: EdgeInsetsDirectional.only(start: 5, end: 5, bottom: 5),
                                child: CustomTextLabel(
                                  jsonKey: allFieldsAreMandatoryLabel,
                                  softWrap: true,
                                  style: TextStyle(
                                    color: ColorsRes.appColorRed,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            if (userProfileProvider.currentPage == 0)
                              DeliveryBoyPersonalInformationWidget(
                                key: globalKeyPersonalInformationWidgetState,
                                personalData: registrationData,
                                personalDataFile: registrationDataFiles,
                                from: widget.from,
                              ),
                            if (userProfileProvider.currentPage == 0)
                              Padding(
                                padding: EdgeInsetsDirectional.all(5),
                                child: CustomFieldsForm(
                                  key: deliveryBoyCustomFieldsFormKey,
                                  module: ApiAndParams.customFieldModuleDeliveryBoy,
                                  initialValues: deliveryBoyCustomFieldValues,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: EdgeInsetsDirectional.all(10),
                        child: gradientBtnWidget(
                          context,
                          10,
                          title: getTranslatedValue(context, saveLabel),
                          callback: () {
                            // Single-page delivery form (register + edit). Only the
                            // fixed personal fields are captured here; bank / address /
                            // licence / NID are admin-driven dynamic fields rendered by
                            // CustomFieldsForm.
                            final personalState = globalKeyPersonalInformationWidgetState.currentState;
                            if (!(personalState?.formKey.currentState?.validate() == true ||
                                _formKey.currentState?.validate() == true)) {
                              personalState?.formKey.currentState?.validate();
                              _formKey.currentState?.validate();
                              return;
                            }

                            registrationData[ApiAndParams.name] = personalState?.edtDeliveryBoyUsername.text ?? "";
                            registrationData[ApiAndParams.email] = personalState?.edtDeliveryBoyEmail.text ?? "";
                            registrationData[ApiAndParams.mobile] = personalState?.edtDeliveryBoyMobile.text ?? "";

                            final dobText = personalState?.edtDeliveryBoyDateOfBirth.text ?? '';
                            if (dobText.trim().isEmpty) {
                              registrationData[ApiAndParams.dob] = "";
                            } else {
                              try {
                                DateTime parsedDate = DateFormat('dd-MM-yyyy').parse(dobText);
                                registrationData[ApiAndParams.dob] = DateFormat('yyyy-MM-dd').format(parsedDate);
                              } catch (e) {
                                registrationData[ApiAndParams.dob] = "";
                              }
                            }

                            if (personalState?.earningType == EarningType.commission) {
                              registrationData[ApiAndParams.bonusPercentage] = personalState?.edtDeliveryBoyCommission.text ?? "";
                            }
                            registrationData[ApiAndParams.bonusType] =
                                personalState?.earningType == EarningType.commission ? "1" : "0";

                            // Password: set when provided (register requires it via the form validator).
                            if (personalState?.edtPassword.text.isNotEmpty == true &&
                                personalState?.edtConfirmPassword.text.isNotEmpty == true) {
                              registrationData[ApiAndParams.password] = personalState?.edtPassword.text ?? "";
                              registrationData[ApiAndParams.confirm_password] = personalState?.edtConfirmPassword.text ?? "";
                            }
                            if (widget.from.isNotEmpty &&
                                (personalState?.edtConfirmPassword.text ?? '').isNotEmpty &&
                                (personalState?.edtConfirmPassword.text ?? '').length < 6) {
                              showMessage(context, getTranslatedValue(context, passwordMustBeSixCharactersLabel), MessageType.error);
                              return;
                            }

                            // Commission range checks
                            if (personalState?.earningType == EarningType.commission) {
                              final c = personalState?.edtDeliveryBoyCommission.text ?? '';
                              if (c.isEmpty) {
                                showMessage(context, getTranslatedValue(context, enterCommissionLabel), MessageType.error);
                                return;
                              } else if (double.parse(c) > 100) {
                                showMessage(context, getTranslatedValue(context, commissionShouldBeLessThanOrEqualTo100Label), MessageType.error);
                                return;
                              } else if (double.parse(c) <= 0) {
                                showMessage(context, getTranslatedValue(context, commissionShouldBeGreaterThan0Label), MessageType.error);
                                return;
                              }
                            }

                            // Custom fields (module: delivery_boy) — block on any required field left blank.
                            if (deliveryBoyCustomFieldsFormKey.currentState?.validate() == false) {
                              showMessage(context, getTranslatedValue(context, fieldIsRequiredLabel), MessageType.error);
                              return;
                            }
                            final String dbCfJson = deliveryBoyCustomFieldsFormKey.currentState?.valuesJson ?? "";
                            if (dbCfJson.isNotEmpty) {
                              registrationData[ApiAndParams.customFieldValues] = dbCfJson;
                            }
                            registrationDataFiles.addAll(deliveryBoyCustomFieldsFormKey.currentState?.fileParams ?? {});

                            final langs = context.read<LanguageProvider>().languageList?.data ?? [];
                            if (langs.isNotEmpty) {
                              final defaultLang = langs.firstWhere((l) => l.isDefault == "1", orElse: () => langs.first);
                              registrationData[ApiAndParams.language_id] = defaultLang.adminLangIdForFcm ?? "";
                            }

                            userProfileProvider.updateUserApiProvider(
                              context: context,
                              params: registrationData,
                              from: widget.from,
                              fileParamsFilesPath: registrationDataFiles,
                              fileParamsNames: {},
                            ).then((value) {
                              if (value == true) {
                                Constant.session.setData(SessionManager.name, registrationData["name"]?.toString() ?? Constant.session.getData(SessionManager.name), false);
                                Constant.session.setData(SessionManager.mobile, registrationData["mobile"]?.toString() ?? Constant.session.getData(SessionManager.mobile), true);
                                if (registrationData.containsKey("password") &&
                                    widget.from.isEmpty &&
                                    registrationData["password"].toString().isNotEmpty) {
                                  timer = Timer.periodic(Duration(seconds: 1), (time) {
                                    logoutTimerSeconds--;
                                    if (logoutTimerSeconds == 0) {
                                      if (timer.isActive) {
                                        timer.cancel();
                                      }
                                      Navigator.pop(context);
                                      Constant.session.logoutUser(context, confirmationRequired: false);
                                    }
                                  });
                                  showDialog(
                                    context: context,
                                    barrierDismissible: false,
                                    builder: (context) {
                                      return AlertDialog(
                                        backgroundColor: Theme.of(context).cardColor,
                                        surfaceTintColor: Theme.of(context).cardColor,
                                        title: CustomTextLabel(
                                          jsonKey: logoutLabel,
                                          style: TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                        actions: [
                                          GestureDetector(
                                            onTap: () {
                                              if (timer.isActive) {
                                                timer.cancel();
                                              }
                                              Navigator.pop(context);
                                              Constant.session.logoutUser(context, confirmationRequired: false);
                                            },
                                            child: CustomTextLabel(
                                              softWrap: true,
                                              jsonKey: logoutNowLabel,
                                              style: TextStyle(color: ColorsRes.appColor, fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                        ],
                                        content: CustomTextLabel(
                                          softWrap: true,
                                          text:
                                              "${getTranslatedValue(context, appWillLogoutInLabel)} $logoutTimerSeconds ${getTranslatedValue(context, secondsBecausePasswordChangedLabel)}",
                                        ),
                                      );
                                    },
                                  );
                                } else {
                                  Navigator.pop(context);
                                }
                              }
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                if (userProfileProvider.updateProfileState == UpdateProfileState.loading)
                  PositionedDirectional(
                    top: 0,
                    end: 0,
                    start: 0,
                    bottom: 0,
                    child: Container(
                      color: ColorsRes.appColorBlack.withValues(alpha: 0.2),
                      child: Center(
                        child: CircularProgressIndicator(),
                      ),
                    ),
                  ),
              ],
            );
          } else if (userProfileProvider.profileState == ProfileState.loading) {
            return CustomShimmer(
              height: context.height,
              width: context.width,
              margin: EdgeInsets.all(10),
            );
          } else {
            return Container();
          }
        },
      ),
    );
  }
}
