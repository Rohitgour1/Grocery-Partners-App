import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocBuilder, BlocProvider;
import 'package:project/helper/utils/generalImports.dart';
import 'package:project/screens/addons/addonAddEditScreen.dart';

/// Seller-owned add-on management (food module only): paginated list of the
/// seller's own add-on groups plus global (admin) ones. Own groups are
/// editable/deletable/toggleable; global ones are read-only ("Managed by
/// admin"). Mirrors the web seller panel's Add-ons page.
class AddonListScreen extends StatefulWidget {
  const AddonListScreen({super.key});

  @override
  State<AddonListScreen> createState() => _AddonListScreenState();
}

class _AddonListScreenState extends State<AddonListScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    Future.delayed(Duration.zero).then((_) {
      if (!mounted) return;
      context.read<AddonManageCubit>().loadFirstPage();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      context.read<AddonManageCubit>().loadMore();
    }
  }

  Future<void> _openEditor([AddonGroup? addon]) async {
    final bool? changed = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider<AddonManageCubit>.value(
          value: context.read<AddonManageCubit>(),
          child: AddonAddEditScreen(addon: addon),
        ),
      ),
    );
    if (changed == true) {
      context.read<AddonManageCubit>().loadFirstPage(showLoader: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: getAppBar(
        context: context,
        title: CustomTextLabel(
          jsonKey: titleAddonsLabel,
          style: TextStyle(color: ColorsRes.mainTextColor),
        ),
        actions: [
          IconButton(
            tooltip: getTranslatedValue(context, addAddonLabel),
            onPressed: () => _openEditor(),
            icon: Icon(Icons.add, color: ColorsRes.mainTextColor),
          ),
        ],
      ),
      body: setRefreshIndicator(
        refreshCallback: () =>
            context.read<AddonManageCubit>().loadFirstPage(showLoader: false),
        child: BlocBuilder<AddonManageCubit, AddonManageState>(
          builder: (context, state) {
            final AddonManageCubit cubit = context.read<AddonManageCubit>();
            if (state.status == AddonManageStatus.loading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state.status == AddonManageStatus.error ||
                state.addons.isEmpty) {
              return _blank(
                title: state.status == AddonManageStatus.error
                    ? noDataLabel
                    : noAddonsMessageLabel,
                description: state.status == AddonManageStatus.error
                    ? noDataFoundLabel
                    : noAddonsDescriptionLabel,
                onRetry: () => cubit.loadFirstPage(),
              );
            }
            return ListView.separated(
              controller: _scrollController,
              padding: EdgeInsets.all(Constant.paddingOrMargin10),
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: state.addons.length + (state.hasMore ? 1 : 0),
              separatorBuilder: (_, __) => getSizedBox(height: 10),
              itemBuilder: (context, index) {
                if (index >= state.addons.length) {
                  return const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                return _addonCard(cubit, state, state.addons[index]);
              },
            );
          },
        ),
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

  Widget _addonCard(
    AddonManageCubit cubit,
    AddonManageState state,
    AddonGroup addon,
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
                  text: addon.name,
                  style: TextStyle(
                    color: ColorsRes.mainTextColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              _chip(getTranslatedValue(
                context,
                addon.isSingleSelect
                    ? addonSelectionSingleLabel
                    : addonSelectionMultipleLabel,
              )),
              getSizedBox(width: 6),
              _ownerBadge(addon.isMine),
            ],
          ),
          if (addon.options.isNotEmpty) ...[
            getSizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: addon.options.map((o) => _optionChip(o)).toList(),
            ),
          ],
          if (addon.isMine) ...[
            const Divider(height: 20),
            Row(
              children: [
                CustomTextLabel(
                  jsonKey: fieldActiveLabel,
                  style: TextStyle(color: ColorsRes.subTitleTextColor),
                ),
                Switch(
                  value: addon.status,
                  activeThumbColor: ColorsRes.appColor,
                  onChanged: state.isSubmitting
                      ? null
                      : (_) => _toggle(cubit, addon),
                ),
                const Spacer(),
                IconButton(
                  onPressed:
                      state.isSubmitting ? null : () => _openEditor(addon),
                  icon: Icon(Icons.edit_outlined, color: ColorsRes.appColor),
                ),
                IconButton(
                  onPressed: state.isSubmitting
                      ? null
                      : () => _confirmDelete(cubit, addon),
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

  Widget _optionChip(AddonOption option) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: ColorsRes.grey.withValues(alpha: 0.4)),
      ),
      child: CustomTextLabel(
        // `price: 0` is how a free option is stored — say so rather than
        // leaving the chip bare, which reads as "price unknown".
        text: "${option.name} (${_priceText(option)})",
        style: TextStyle(color: ColorsRes.subTitleTextColor, fontSize: 12),
      ),
    );
  }

  /// A discount only prints when it is actually one — `discounted_price`
  /// equal to `price` (a seller who typed the same amount twice) would read
  /// as a discount that isn't, so it is treated the same as no discount.
  String _priceText(AddonOption option) {
    if (option.price <= 0) {
      return getTranslatedValue(context, addonOptionFreeLabel);
    }
    final double? discounted = option.discountedPrice;
    if (discounted != null && discounted < option.price) {
      return "+${discounted.toString().currency} (was ${option.price.toString().currency})";
    }
    return "+${option.price.toString().currency}";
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
        style: TextStyle(color: ColorsRes.subTitleTextColor, fontSize: 11),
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

  Future<void> _toggle(AddonManageCubit cubit, AddonGroup addon) async {
    final res = await cubit.toggleStatus(addon);
    if (!mounted) return;
    showMessage(context, res.message,
        res.ok ? MessageType.success : MessageType.warning);
    if (res.ok) cubit.loadFirstPage(showLoader: false);
  }

  Future<void> _confirmDelete(
    AddonManageCubit cubit,
    AddonGroup addon,
  ) async {
    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        surfaceTintColor: ColorsRes.appColorTransparent,
        title: CustomTextLabel(jsonKey: deleteLabel),
        content: CustomTextLabel(
          jsonKey: deleteAddonConfirmLabel,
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
    final res = await cubit.deleteAddon(id: addon.id);
    if (!mounted) return;
    showMessage(context, res.message,
        res.ok ? MessageType.success : MessageType.warning);
    if (res.ok) cubit.loadFirstPage(showLoader: false);
  }
}
