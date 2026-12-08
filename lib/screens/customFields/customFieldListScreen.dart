import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocBuilder, BlocProvider;
import 'package:project/helper/utils/generalImports.dart';
import 'package:project/screens/customFields/customFieldAddEditScreen.dart';

/// Seller-owned custom field management: lists the seller's own fields plus the
/// global (admin) ones. Own fields can be toggled, edited and deleted; global
/// ones are read-only ("Managed by admin"). Mirrors the web seller panel's
/// Custom Fields page.
class CustomFieldListScreen extends StatefulWidget {
  const CustomFieldListScreen({super.key});

  @override
  State<CustomFieldListScreen> createState() => _CustomFieldListScreenState();
}

class _CustomFieldListScreenState extends State<CustomFieldListScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero).then((_) {
      if (!mounted) return;
      context.read<CustomFieldManageCubit>().loadFields();
    });
  }

  Future<void> _reload() =>
      context.read<CustomFieldManageCubit>().loadFields(showLoader: false);

  Future<void> _openEditor([CustomField? field]) async {
    final bool? changed = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider<CustomFieldManageCubit>.value(
          value: context.read<CustomFieldManageCubit>(),
          child: CustomFieldAddEditScreen(field: field),
        ),
      ),
    );
    if (changed == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: getAppBar(
        context: context,
        title: CustomTextLabel(
          jsonKey: titleCustomFieldsLabel,
          style: TextStyle(color: ColorsRes.mainTextColor),
        ),
        actions: [
          IconButton(
            tooltip: getTranslatedValue(context, addFieldLabel),
            onPressed: () => _openEditor(),
            icon: Icon(Icons.add, color: ColorsRes.mainTextColor),
          ),
        ],
      ),
      body: Column(
        children: [
          const DeprecationNotice(jsonKey: globalCustomFieldDeprecatedLabel),
          Expanded(
            child: setRefreshIndicator(
              refreshCallback: () => _reload(),
              child: BlocBuilder<CustomFieldManageCubit, CustomFieldManageState>(
                builder: (context, state) {
                  final CustomFieldManageCubit cubit =
                      context.read<CustomFieldManageCubit>();
                  if (state.status == CustomFieldManageStatus.loading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (state.status == CustomFieldManageStatus.error) {
                    return _blank(
                      title: noDataLabel,
                      description: noDataFoundLabel,
                      onRetry: () => cubit.loadFields(),
                    );
                  }
                  if (state.fields.isEmpty) {
                    return _blank(
                      title: noCustomFieldsMessageLabel,
                      description: noCustomFieldsDescriptionLabel,
                      onRetry: () => cubit.loadFields(),
                    );
                  }
                  return ListView.separated(
                    padding: EdgeInsets.all(Constant.paddingOrMargin10),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: state.fields.length,
                    separatorBuilder: (_, __) => getSizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        _fieldCard(cubit, state, state.fields[index]),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _blank({
    required String title,
    required String description,
    required VoidCallback onRetry,
  }) {
    return ListView(
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: DefaultBlankItemMessageScreen(
            image: "no_order_icon",
            title: title,
            description: description,
            buttonTitle: tryAgainLabel,
            callback: onRetry,
          ),
        ),
      ],
    );
  }

  Widget _fieldCard(
    CustomFieldManageCubit cubit,
    CustomFieldManageState state,
    CustomField field,
  ) {
    return Container(
      padding: EdgeInsets.all(Constant.paddingOrMargin12),
      decoration: DesignConfig.boxDecoration(Theme.of(context).cardColor, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: CustomTextLabel(
                  text: field.name,
                  style: TextStyle(
                    color: ColorsRes.mainTextColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              _ownerBadge(field.isMine),
            ],
          ),
          getSizedBox(height: 8),
          Row(
            children: [
              _chip(getTranslatedValue(context, field.type.labelKey)),
              if (field.isRequired) ...[
                getSizedBox(width: 6),
                _chip(getTranslatedValue(context, fieldRequiredLabel)),
              ],
            ],
          ),
          if (field.isMine) ...[
            const Divider(height: 20),
            Row(
              children: [
                CustomTextLabel(
                  jsonKey: fieldActiveLabel,
                  style: TextStyle(color: ColorsRes.subTitleTextColor),
                ),
                Switch(
                  value: field.status,
                  activeColor: ColorsRes.appColor,
                  onChanged: state.isSubmitting
                      ? null
                      : (_) => _toggle(cubit, field),
                ),
                const Spacer(),
                IconButton(
                  onPressed:
                      state.isSubmitting ? null : () => _openEditor(field),
                  icon: Icon(Icons.edit_outlined, color: ColorsRes.appColor),
                ),
                IconButton(
                  onPressed:
                      state.isSubmitting ? null : () => _confirmDelete(cubit, field),
                  icon: Icon(Icons.delete_outline, color: ColorsRes.appColorRed),
                ),
              ],
            ),
          ] else ...[
            getSizedBox(height: 8),
            CustomTextLabel(
              jsonKey: managedByAdminLabel,
              style: TextStyle(
                color: ColorsRes.subTitleTextColor,
                fontSize: 12,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _ownerBadge(bool isMine) {
    final Color color = isMine ? ColorsRes.appColorGreen : ColorsRes.grey;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: CustomTextLabel(
        jsonKey: isMine ? ownerMineLabel : ownerGlobalLabel,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _chip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: ColorsRes.grey.withValues(alpha: 0.4)),
      ),
      child: CustomTextLabel(
        text: text,
        style: TextStyle(color: ColorsRes.subTitleTextColor, fontSize: 12),
      ),
    );
  }

  Future<void> _toggle(
    CustomFieldManageCubit cubit,
    CustomField field,
  ) async {
    final res = await cubit.toggleStatus(field: field);
    if (!mounted) return;
    showMessage(context, res.message,
        res.ok ? MessageType.success : MessageType.warning);
    if (res.ok) _reload();
  }

  Future<void> _confirmDelete(
    CustomFieldManageCubit cubit,
    CustomField field,
  ) async {
    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        surfaceTintColor: ColorsRes.appColorTransparent,
        title: CustomTextLabel(jsonKey: deleteLabel),
        content: CustomTextLabel(
          jsonKey: deleteFieldConfirmLabel,
          style: TextStyle(color: ColorsRes.mainTextColor, fontSize: 15),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: CustomTextLabel(jsonKey: cancelLabel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: CustomTextLabel(
              jsonKey: deleteLabel,
              style: TextStyle(color: ColorsRes.appColorRed),
            ),
          ),
        ],
      ),
    );
    if (yes != true) return;
    final res = await cubit.deleteField(id: field.id);
    if (!mounted) return;
    showMessage(context, res.message,
        res.ok ? MessageType.success : MessageType.warning);
    if (res.ok) _reload();
  }
}
