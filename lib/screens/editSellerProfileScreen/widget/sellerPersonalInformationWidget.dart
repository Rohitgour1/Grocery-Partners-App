import 'package:project/helper/utils/generalImports.dart';
import 'package:project/helper/utils/keyboardOverlay.dart';
import 'package:project/provider/passwordShowHideProvider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SellerPersonalInformationWidget extends StatefulWidget {
  final String from;
  final Map<String, dynamic> personalData;
  final Map<String, String> personalDataFile;

  const SellerPersonalInformationWidget({
    Key? key,
    required this.personalData,
    required this.personalDataFile,
    required this.from,
  }) : super(key: key);

  @override
  State<SellerPersonalInformationWidget> createState() =>
      SellerPersonalInformationWidgetState();
}

class SellerPersonalInformationWidgetState
    extends State<SellerPersonalInformationWidget> {
  TextEditingController edtUsername = TextEditingController();
  TextEditingController edtEmail = TextEditingController();
  TextEditingController edtMobile = TextEditingController();
  TextEditingController edtPassword = TextEditingController();
  TextEditingController edtConfirmPassword = TextEditingController();
  // read-only field showing the module chosen at registration
  TextEditingController edtModuleName = TextEditingController();

  final formKey = GlobalKey<FormState>();

  FocusNode focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    focusNode.addListener(() {
      bool hasFocus = focusNode.hasFocus;
      if (hasFocus) {
        KeyboardOverlay.showOverlay(context);
      } else {
        KeyboardOverlay.removeOverlay();
      }
    });
    _initializeControllers();
    // Module is picked only at registration and is permanent afterwards.
    // Load the options, and restore any prior pick when the seller navigates
    // back to this step (the provider persists the list + selection).
    if (widget.from == "registration") {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final moduleProvider = context.read<ModuleProvider>();
        if (moduleProvider.modules.isEmpty &&
            moduleProvider.moduleState != ModuleState.loading) {
          moduleProvider.getModulesProvider();
        }
        final savedId =
            widget.personalData[ApiAndParams.moduleId]?.toString() ?? "";
        if (savedId.isNotEmpty) {
          moduleProvider.setSelectedModule(savedId);
        }
      });
    }
  }

  void _initializeControllers() {
    edtUsername.text = widget.personalData[ApiAndParams.name] ?? "";
    edtEmail.text = widget.personalData[ApiAndParams.email] ?? "";
    edtMobile.text = widget.personalData[ApiAndParams.mobile] ?? "";

    edtPassword.text = widget.personalData[ApiAndParams.password] ?? "";
    edtConfirmPassword.text =
        widget.personalData[ApiAndParams.confirm_password] ?? "";
  }

  @override
  void didUpdateWidget(SellerPersonalInformationWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only reinitialize if the personalData reference actually changed (e.g., from API refresh)
    // Don't reinitialize on validation failures as it resets user input
    if (oldWidget.personalData != widget.personalData) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _initializeControllers();
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).cardColor,
      surfaceTintColor: ColorsRes.appColorTransparent,
      elevation: 0,
      child: Padding(
        padding: EdgeInsetsDirectional.all(15),
        child: /* Form(
          key: formKey,
          child: */ Column(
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
              thickness: 1,
            ),
            getSizedBox(height: 10),
            editBoxWidget(
              context: context,
              edtController: edtUsername,
              validationFunction: (value) => emptyValidation(
                value,
                getTranslatedValue(context, enterUserNameLabel),
              ),
              label: getTranslatedValue(context, userNameLabel),
              inputType: TextInputType.text,
            ),
            getSizedBox(height: 10),
            editBoxWidget(
              context: context,
              edtController: edtEmail,
              validationFunction: (value) => emailValidation(
                value!,
                getTranslatedValue(context, enterEmailLabel),
              ),
              label: getTranslatedValue(context, emailLabel),
              isEditable: widget.from == "registration",
              readOnly: widget.from.isEmpty,
              inputType: TextInputType.emailAddress,
            ),
            getSizedBox(height: 10),
            editBoxWidget(
              context: context,
              edtController: edtMobile,
              validationFunction: (value) => phoneValidation(
                value!,
                getTranslatedValue(context, enterValidMobileLabel),
              ),
              label: getTranslatedValue(context, mobileLabel),
              inputType: TextInputType.phone,
              focusNode: Platform.isIOS ? focusNode : null,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                CustomNumberTextInputFormatter(),
              ],
            ),
            getSizedBox(height: 10),
            if (widget.from.isEmpty)
              CustomTextLabel(
                jsonKey: keepBlankIfDontWantToChangePasswordLabel,
                softWrap: true,
                style: TextStyle(color: ColorsRes.appColorRed, fontSize: 12),
              ),
            if (widget.from.isEmpty) getSizedBox(height: 5),
            ChangeNotifierProvider<PasswordShowHideProvider>(
              create: (context) => PasswordShowHideProvider(),
              child: Consumer<PasswordShowHideProvider>(
                builder: (context, passwordShowHideProvider, child) {
                  return editBoxWidget(
                    context: context,
                    edtController: edtPassword,
                    validationFunction: (val) => widget.from == "registration"
                        ? passwordValidation(
                            val,
                            getTranslatedValue(context, enterPasswordLabel),
                          )
                        : optionalFieldValidation(
                            val!,
                            getTranslatedValue(context, enterPasswordLabel),
                          ),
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
                            image: passwordShowHideProvider.hidePassword == true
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
            getSizedBox(height: 10),
            if (widget.from.isEmpty)
              CustomTextLabel(
                jsonKey: keepBlankIfDontWantToChangePasswordLabel,
                softWrap: true,
                style: TextStyle(color: ColorsRes.appColorRed, fontSize: 12),
              ),
            if (widget.from.isEmpty) getSizedBox(height: 5),
            ChangeNotifierProvider<PasswordShowHideProvider>(
              create: (context) => PasswordShowHideProvider(),
              child: Consumer<PasswordShowHideProvider>(
                builder: (context, passwordShowHideProvider, child) {
                  // print("data:${widget.from == "registration"}--${widget.from == "registration" ? "Helllo" : "World"}");
                  return editBoxWidget(
                    context: context,
                    edtController: edtConfirmPassword,
                    validationFunction: (val) => widget.from == "registration"
                        ? validateConfirmPassword(val, edtPassword.text)
                        : optionalFieldValidation(
                            val!,
                            getTranslatedValue(context, enterPasswordLabel),
                          ),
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
                            image: passwordShowHideProvider.hidePassword == true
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
            SizedBox(height: 12),
            // Module picker — registration only; permanent once chosen
            if (widget.from == "registration")
              Consumer<ModuleProvider>(
                builder: (context, moduleProvider, _) {
                  // keep the read-only field synced with the chosen module
                  final selectedName =
                      moduleProvider.selectedModule?.name ?? "";
                  if (edtModuleName.text != selectedName) {
                    edtModuleName.text = selectedName;
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // tapping anywhere on the read-only field opens the sheet;
                      // AbsorbPointer stops the text field from eating the tap
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _openModuleSheet(moduleProvider),
                        child: AbsorbPointer(
                          child: editBoxWidget(
                            context: context,
                            edtController: edtModuleName,
                            validationFunction: (value) => emptyValidation(
                              value ?? "",
                              getTranslatedValue(
                                context,
                                enterSelectModuleLabel,
                              ),
                            ),
                            label: getTranslatedValue(
                              context,
                              selectModuleLabel,
                            ),
                            inputType: TextInputType.none,
                            readOnly: true,
                            tailIcon: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Icon(
                                Icons.keyboard_arrow_down,
                                color: ColorsRes.appColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                      getSizedBox(height: 10),
                    ],
                  );
                },
              ),
            if (widget.from.isNotEmpty) getSizedBox(height: 10),
          ],
        ) /* ,
        ), */,
      ),
    );
  }

  void _openModuleSheet(ModuleProvider moduleProvider) {
    if (moduleProvider.modules.isEmpty) {
      // not loaded yet (or failed) — kick off a fetch and let the user retry
      if (moduleProvider.moduleState != ModuleState.loading) {
        moduleProvider.getModulesProvider();
      }
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(15)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              getSizedBox(height: 12),
              CustomTextLabel(
                jsonKey: selectModuleLabel,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: ColorsRes.mainTextColor,
                ),
              ),
              getSizedBox(height: 8),
              Divider(height: 1, color: ColorsRes.grey.withValues(alpha: 0.3)),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                itemCount: moduleProvider.modules.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  color: ColorsRes.grey.withValues(alpha: 0.3),
                ),
                itemBuilder: (_, index) {
                  final module = moduleProvider.modules[index];
                  final bool isSelected =
                      module.id.toString() == moduleProvider.selectedModuleId;
                  return ListTile(
                    leading: module.imageUrl.isNotEmpty
                        ? SizedBox(
                            width: 32,
                            height: 32,
                            child: setNetworkImg(
                              image: module.imageUrl,
                              width: 32,
                              height: 32,
                              boxFit: BoxFit.contain,
                            ),
                          )
                        : null,
                    title: CustomTextLabel(
                      text: module.name,
                      style: TextStyle(
                        color: ColorsRes.mainTextColor,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                    trailing: isSelected
                        ? Icon(Icons.check, color: ColorsRes.appColor)
                        : null,
                    onTap: () {
                      moduleProvider.setSelectedModule(module.id.toString());
                      // sent to backend with the register call (auto-flows via
                      // apiParams = Map.from(registrationData))
                      widget.personalData[ApiAndParams.moduleId] = module.id
                          .toString();
                      Navigator.pop(ctx);
                    },
                  );
                },
              ),
              getSizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }
}
