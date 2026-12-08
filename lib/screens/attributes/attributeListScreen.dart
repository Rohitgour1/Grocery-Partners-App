import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocBuilder, BlocProvider;
import 'package:project/helper/utils/generalImports.dart';
import 'package:project/screens/attributes/attributeAddEditScreen.dart';

/// Seller-owned attribute management: paginated list of the seller's own
/// attributes plus global (admin) ones. Own attributes are editable/deletable;
/// global ones are read-only ("Managed by admin"). Mirrors the web seller panel.
class AttributeListScreen extends StatefulWidget {
  const AttributeListScreen({super.key});

  @override
  State<AttributeListScreen> createState() => _AttributeListScreenState();
}

class _AttributeListScreenState extends State<AttributeListScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    Future.delayed(Duration.zero).then((_) {
      if (!mounted) return;
      context.read<AttributeManageCubit>().loadFirstPage();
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
      context.read<AttributeManageCubit>().loadMore();
    }
  }

  Future<void> _openEditor([Attribute? attribute]) async {
    final bool? changed = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider<AttributeManageCubit>.value(
          value: context.read<AttributeManageCubit>(),
          child: AttributeAddEditScreen(attribute: attribute),
        ),
      ),
    );
    if (changed == true) {
      context.read<AttributeManageCubit>().loadFirstPage(showLoader: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: getAppBar(
        context: context,
        title: CustomTextLabel(
          jsonKey: titleAttributesLabel,
          style: TextStyle(color: ColorsRes.mainTextColor),
        ),
        actions: [
          IconButton(
            tooltip: getTranslatedValue(context, addAttributeLabel),
            onPressed: () => _openEditor(),
            icon: Icon(Icons.add, color: ColorsRes.mainTextColor),
          ),
        ],
      ),
      body: Column(
        children: [
          const DeprecationNotice(jsonKey: globalAttributeDeprecatedLabel),
          Expanded(
            child: setRefreshIndicator(
              refreshCallback: () => context
                  .read<AttributeManageCubit>()
                  .loadFirstPage(showLoader: false),
              child: BlocBuilder<AttributeManageCubit, AttributeManageState>(
                builder: (context, state) {
                  final AttributeManageCubit cubit = context
                      .read<AttributeManageCubit>();
                  if (state.status == AttributeManageStatus.loading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (state.status == AttributeManageStatus.error ||
                      state.attributes.isEmpty) {
                    return _blank(
                      title: state.status == AttributeManageStatus.error
                          ? noDataLabel
                          : noAttributesMessageLabel,
                      description: state.status == AttributeManageStatus.error
                          ? noDataFoundLabel
                          : noAttributesDescriptionLabel,
                      onRetry: () => cubit.loadFirstPage(),
                    );
                  }
                  return ListView.separated(
                    controller: _scrollController,
                    padding: EdgeInsets.all(Constant.paddingOrMargin10),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount:
                        state.attributes.length + (state.hasMore ? 1 : 0),
                    separatorBuilder: (_, __) => getSizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (index >= state.attributes.length) {
                        return const Padding(
                          padding: EdgeInsets.all(12),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      return _attributeCard(
                        cubit,
                        state,
                        state.attributes[index],
                      );
                    },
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

  Widget _attributeCard(
    AttributeManageCubit cubit,
    AttributeManageState state,
    Attribute attribute,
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
                  text: attribute.name ?? "",
                  style: TextStyle(
                    color: ColorsRes.mainTextColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              _typeChip(attribute.type),
              getSizedBox(width: 6),
              _ownerBadge(attribute.isMine),
            ],
          ),
          if (attribute.values.isNotEmpty) ...[
            getSizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children:
                  attribute.values.map((v) => _valueChip(v)).toList(),
            ),
          ],
          if (attribute.categoriesCount > 0) ...[
            getSizedBox(height: 8),
            CustomTextLabel(
              text:
                  "${getTranslatedValue(context, categoriesLabelKey)}: ${attribute.categoriesCount}",
              style: TextStyle(
                  color: ColorsRes.subTitleTextColor, fontSize: 12),
            ),
          ],
          if (attribute.isMine) ...[
            const Divider(height: 20),
            Row(
              children: [
                const Spacer(),
                IconButton(
                  onPressed:
                      state.isSubmitting ? null : () => _openEditor(attribute),
                  icon: Icon(Icons.edit_outlined, color: ColorsRes.appColor),
                ),
                IconButton(
                  onPressed: state.isSubmitting
                      ? null
                      : () => _confirmDelete(cubit, attribute),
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

  Widget _valueChip(AttributeValue v) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: ColorsRes.grey.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (v.colorCode != null) ...[
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: _parseColor(v.colorCode!),
                shape: BoxShape.circle,
                border: Border.all(color: ColorsRes.grey.withValues(alpha: 0.5)),
              ),
            ),
            getSizedBox(width: 6),
          ] else if (v.imageUrl != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                width: 16,
                height: 16,
                child: setNetworkImg(image: v.imageUrl!, boxFit: BoxFit.cover),
              ),
            ),
            getSizedBox(width: 6),
          ],
          CustomTextLabel(
            text: v.label,
            style: TextStyle(color: ColorsRes.subTitleTextColor, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Color _parseColor(String hex) {
    final String h = hex.replaceAll("#", "").trim();
    if (h.length == 6) {
      return Color(int.parse("FF$h", radix: 16));
    }
    if (h.length == 8) {
      return Color(int.parse(h, radix: 16));
    }
    return ColorsRes.grey;
  }

  Widget _typeChip(String? type) {
    final String key = type == "color"
        ? "attr_type_color"
        : type == "image"
            ? "attr_type_image"
            : "attr_type_text";
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: ColorsRes.grey.withValues(alpha: 0.4)),
      ),
      child: CustomTextLabel(
        jsonKey: key,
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

  Future<void> _confirmDelete(
    AttributeManageCubit cubit,
    Attribute attribute,
  ) async {
    // In-use attributes cannot be deleted (backend also refuses) — tell the
    // seller up front instead of round-tripping a rejection.
    if (attribute.isInUse) {
      showMessage(context, getTranslatedValue(context, inUseCannotDeleteLabel),
          MessageType.warning);
      return;
    }
    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        surfaceTintColor: ColorsRes.appColorTransparent,
        title: CustomTextLabel(jsonKey: deleteLabel),
        content: CustomTextLabel(
          jsonKey: deleteAttributeConfirmLabel,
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
    final res = await cubit.deleteAttribute(id: attribute.id);
    if (!mounted) return;
    showMessage(context, res.message,
        res.ok ? MessageType.success : MessageType.warning);
    if (res.ok) cubit.loadFirstPage(showLoader: false);
  }
}
