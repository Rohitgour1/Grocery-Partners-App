import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:project/helper/utils/generalImports.dart';
import 'package:project/helper/utils/keyboardOverlay.dart';
import 'package:project/models/cities.dart';
import 'package:project/provider/passwordShowHideProvider.dart';

enum EarningType { commission, salaried }

class DeliveryBoyPersonalInformationWidget extends StatefulWidget {
  final String from;
  final Map<String, dynamic> personalData;
  final Map<String, String> personalDataFile;

  const DeliveryBoyPersonalInformationWidget(
      {Key? key,
      required this.personalData,
      required this.personalDataFile,
      required this.from})
      : super(key: key);

  @override
  State<DeliveryBoyPersonalInformationWidget> createState() =>
      DeliveryBoyPersonalInformationWidgetState();
}

class DeliveryBoyPersonalInformationWidgetState
    extends State<DeliveryBoyPersonalInformationWidget> {
  late TextEditingController edtDeliveryBoyUsername,
      edtDeliveryBoyEmail,
      edtDeliveryBoyMobile,
      edtDeliveryBoyDateOfBirth,
      edtDeliveryBoyAddress,
      edtPassword,
      edtConfirmPassword,
      edtDeliveryBoyCommission;

  final formKey = GlobalKey<FormState>();

  EarningType earningType = EarningType.commission;

  FocusNode focusNode = FocusNode();
  FocusNode mobileFocusNode = FocusNode();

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
    _setupFocusNode(focusNode);
    _setupFocusNode(mobileFocusNode);
    edtDeliveryBoyUsername = TextEditingController(
      text: widget.personalData[ApiAndParams.name],
    );
    edtDeliveryBoyMobile = TextEditingController(
      text: widget.personalData[ApiAndParams.mobile],
    );
    edtDeliveryBoyEmail = TextEditingController(
      text: widget.personalData[ApiAndParams.email],
    );
    edtDeliveryBoyDateOfBirth = TextEditingController(
      text: widget.personalData[ApiAndParams.dob],
    );

    /* edtDeliveryBoyAddress = TextEditingController(
      text: widget.personalData[ApiAndParams.address],
    ); */
     edtDeliveryBoyAddress = TextEditingController(
        text: (widget.personalData['cities'] as List<Cities>?)?.map((e) => e.name).first.toString() ??
            widget.personalData[ApiAndParams.address] ??
            ""); // Use the first city name or the address if cities is empty

    edtDeliveryBoyCommission = TextEditingController(
        text: widget.personalData[ApiAndParams.bonusPercentage]);

    earningType = widget.personalData[ApiAndParams.bonusType].toString() == "0"
        ? EarningType.salaried
        : EarningType.commission;
    edtPassword = TextEditingController();
    edtConfirmPassword = TextEditingController();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).cardColor,
      surfaceTintColor: ColorsRes.appColorTransparent,
      elevation: 0,
      child: Padding(
        padding: EdgeInsetsDirectional.all(15),
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: .start,
            children: [
              CustomTextLabel(
                jsonKey: personalInformationLabel,
                style: TextStyle(
                  fontWeight: FontWeight.w400,
                  fontSize: 18,
                  color: ColorsRes.mainTextColor,
                ),
              ),
              getSizedBox(height: 10),
              Divider(
                  height: 1,
                  color: ColorsRes.grey.withValues(alpha: 0.5),
                  thickness: 1),
              getSizedBox(height: 10),
              editBoxWidget(
                context: context,
                edtController: edtDeliveryBoyUsername,
                validationFunction: (value)=> emptyValidation(value!,  getTranslatedValue(context, enterUserNameLabel)),
                label: getTranslatedValue(context, userNameLabel),
                inputType: TextInputType.text,
              ),
              getSizedBox(
                height: 10,
              ),
              editBoxWidget(
                context: context,
                edtController: edtDeliveryBoyEmail,
                validationFunction: (value)=> emailValidation(value!,  getTranslatedValue(context, enterEmailLabel)),
                label: getTranslatedValue(context, emailLabel),
                isEditable: widget.from == "registration",
                readOnly: widget.from.isEmpty,
                inputType: TextInputType.text,
              ),
              getSizedBox(
                height: 10,
              ),
              editBoxWidget(
                context: context,
                edtController: edtDeliveryBoyDateOfBirth,
                validationFunction: (value)=> emptyValidation(value!,  getTranslatedValue(context, enterDateOfBirthLabel)),
                label: getTranslatedValue(context, dateOfBirthLabel),
                inputType: TextInputType.none,
                tailIcon: Row(
                  mainAxisSize: .min,
                  children: [
                    GestureDetector(
                      onTap: () {
                        showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          keyboardType: TextInputType.datetime,
                          firstDate: DateTime(1800),
                          lastDate: DateTime.now(),
                        ).then((selectedDate) {
                          if (selectedDate != null) {
                            // format date in required form here we use yyyy-MM-dd that means time is removed
                            edtDeliveryBoyDateOfBirth.text =
                                DateFormat('dd-MM-yyyy').format(selectedDate);
                          } else {
                            edtDeliveryBoyDateOfBirth.text = "";
                          }
                        });
                      },
                      child: Padding(
                        padding: EdgeInsetsDirectional.all(10),
                        child: defaultImg(
                          image: AppAssets.datePickerIcon,
                          iconColor: ColorsRes.appColor,
                          height: 25,
                          width: 25,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              getSizedBox(
                height: 10,
              ),
              editBoxWidget(
                context: context,
                edtController: edtDeliveryBoyMobile,
                focusNode: Platform.isIOS? mobileFocusNode : null,
                validationFunction: (value)=> emptyValidation(value!,  getTranslatedValue(context, enterValidMobileLabel)),
                label: getTranslatedValue(context, mobileLabel),
                inputType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  CustomNumberTextInputFormatter()
                ],
              ),
              getSizedBox(
                height: 10,
              ),
              if (widget.from.isEmpty)
                CustomTextLabel(
                  jsonKey: keepBlankIfDontWantToChangePasswordLabel,
                  softWrap: true,
                  style: TextStyle(
                    color: ColorsRes.appColorRed,
                    fontSize: 12,
                  ),
                ),
              if (widget.from.isEmpty)
                getSizedBox(
                  height: 5,
                ),
              ChangeNotifierProvider<PasswordShowHideProvider>(
                create: (context) => PasswordShowHideProvider(),
                child: Consumer<PasswordShowHideProvider>(
                  builder: (context, passwordShowHideProvider, child) {
                    return editBoxWidget(
                      context: context,
                      edtController: edtPassword,
                      validationFunction: (val) => widget.from == "registration" ? passwordValidation(val, getTranslatedValue(context, enterPasswordLabel)) : optionalFieldValidation(val!, getTranslatedValue(context, enterPasswordLabel)),
                      label: getTranslatedValue(context, passwordLabel),
                      inputType: TextInputType.text,
                      tailIcon: GestureDetector(
                        onTap: () {
                          passwordShowHideProvider.showHidePassword();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: SizedBox(
                            child: defaultImg(
                              image:
                                  passwordShowHideProvider.hidePassword == true
                                      ? AppAssets.hidePasswordIcon
                                      : AppAssets.showPasswordIcon,
                              iconColor: ColorsRes.appColor,
                            ),
                            height: 10,
                            width: 10,
                          ),
                        ),
                      ),
                      ishidetext: passwordShowHideProvider.hidePassword == true,
                      maxlines: 1,
                    );
                  },
                ),
              ),
              getSizedBox(
                height: 10,
              ),
              if (widget.from.isEmpty)
                CustomTextLabel(
                  jsonKey: keepBlankIfDontWantToChangePasswordLabel,
                  softWrap: true,
                  style: TextStyle(
                    color: ColorsRes.appColorRed,
                    fontSize: 12,
                  ),
                ),
              if (widget.from.isEmpty)
                getSizedBox(
                  height: 5,
                ),
              ChangeNotifierProvider<PasswordShowHideProvider>(
                create: (context) => PasswordShowHideProvider(),
                child: Consumer<PasswordShowHideProvider>(
                  builder: (context, passwordShowHideProvider, child) {
                    return editBoxWidget(
                        context: context,
                        edtController: edtConfirmPassword,
                        validationFunction: (val) => widget.from == "registration" ? validateConfirmPassword(val,edtPassword.text) : optionalFieldValidation(val!, getTranslatedValue(context, enterPasswordLabel)),
                        label: getTranslatedValue(context, confirmPasswordLabel),
                        inputType: TextInputType.text,
                        tailIcon: GestureDetector(
                          onTap: () {
                            passwordShowHideProvider.showHidePassword();
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: SizedBox(
                              child: defaultImg(
                                image: passwordShowHideProvider.hidePassword ==
                                        true
                                    ? AppAssets.hidePasswordIcon
                                    : AppAssets.showPasswordIcon,
                                iconColor: ColorsRes.appColor,
                              ),
                              height: 10,
                              width: 10,
                            ),
                          ),
                        ),
                        ishidetext:
                            passwordShowHideProvider.hidePassword == true,
                        maxlines: 1);
                  },
                ),
              ),
              getSizedBox(
                height: 10,
              ),
              getSizedBox(height: 10),
              // if (widget.from.isNotEmpty)
                editBoxWidget(
                  context: context,
                  edtController: edtDeliveryBoyAddress,
                  validationFunction: (value)=> emptyValidation(value!,  getTranslatedValue(context, enterSelectCityLabel)),
                  label: getTranslatedValue(context, selectCityLabel),
                  inputType: TextInputType.none,
                  tailIcon: IconButton(
                    onPressed: () {
                      /* Navigator.pushNamed(context, cityListScreen).then(
                        (value) {
                          if (value is Cities) {
                            widget.personalData.addAll({
                              ApiAndParams.city_id: value.id.toString(),
                            });
                            edtDeliveryBoyAddress.text =
                                value.formattedAddress.toString();
                          }
                        },
                      ); */
                      Navigator.pushNamed(context, cityListScreen, arguments: true).then(
                        (value) {
                          if (value is Cities) {
                            widget.personalData.addAll({
                              ApiAndParams.address: value.formattedAddress.toString(),
                              ApiAndParams.city_id: value.id.toString(),
                            });

                            edtDeliveryBoyAddress.text = value.name.toString();

                            setState(() {});
                          }
                        },
                      );
                    },
                    icon: Icon(
                      Icons.edit,
                      color: ColorsRes.appColor,
                    ),
                  ),
                ),
              getSizedBox(
                height: 10,
              ),
              getSizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  mainAxisAlignment: .start,
                  crossAxisAlignment: .start,
                  children: [
                    Padding(
                      padding: EdgeInsetsDirectional.only(start: 10, top: 10),
                      child: CustomTextLabel(
                        jsonKey: earningTypeLabel,
                        style: TextStyle(
                          color: ColorsRes.mainTextColor.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: .spaceEvenly,
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              earningType = EarningType.commission;
                              setState(() {});
                            },
                            child: Container(
                              color: ColorsRes.appColorTransparent,
                              child: Row(
                                children: [
                                  Radio<EarningType>(
                                    value: EarningType.commission,
                                    fillColor: WidgetStateProperty.resolveWith<Color>((states) {
                                      if (states.contains(WidgetState.selected)) {
                                        return ColorsRes.appColor; // Active color
                                      }
                                      return ColorsRes.mainTextColor; // Inactive color
                                    }),
                                    groupValue: earningType,
                                    onChanged: (value) {
                                      earningType = EarningType.commission;
                                      setState(() {});
                                    },
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  CustomTextLabel(
                                    jsonKey: earningTypeCommissionLabel,
                                  )
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              earningType = EarningType.salaried;
                              setState(() {});
                            },
                            child: Container(
                              color: ColorsRes.appColorTransparent,
                              child: Row(
                                children: [
                                  Radio<EarningType>(
                                    value: EarningType.salaried,
                                    fillColor: WidgetStateProperty.resolveWith<Color>((states) {
                                      if (states.contains(WidgetState.selected)) {
                                        return ColorsRes.appColor; // Active color
                                      }
                                      return ColorsRes.mainTextColor; // Inactive color
                                    }),
                                    groupValue: earningType,
                                    onChanged: (value) {
                                      earningType = EarningType.salaried;
                                      setState(() {});
                                    },
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  CustomTextLabel(
                                    jsonKey: earningTypeSalariedLabel,
                                  )
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (earningType == EarningType.commission)
                getSizedBox(
                  height: 10,
                ),
              if (earningType == EarningType.commission)
                editBoxWidget(
                  context: context,
                  isEditable: widget.from==""?false:true,
                  edtController: edtDeliveryBoyCommission,
                  validationFunction: (value)=> widget.from==""?optionalFieldValidation("", ""):percentageValidation(value!,  getTranslatedValue(context, enterCommissionLabel)),
                  label: getTranslatedValue(context, commissionTitleLabel),
                  hint: getTranslatedValue(context, commissionHintLabel),focusNode: Platform.isIOS ? focusNode : null,
                  inputType: TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d*')),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}