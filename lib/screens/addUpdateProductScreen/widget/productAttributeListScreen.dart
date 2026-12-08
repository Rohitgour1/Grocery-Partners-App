import 'package:flutter/material.dart';
import 'package:project/helper/utils/generalImports.dart';

/// Attribute-value picker for the attribute-based variant system.
///
/// Admin defines attributes + values and assigns them to a category; the
/// seller only selects among them here. The seller ticks the values that apply
/// (per attribute); the add-product screen then forms the cartesian combos of
/// the ticked values into variant rows.
///
/// Returns `List<AttributeValue>` (the selected values across all attributes)
/// via `Navigator.pop`, or null when dismissed.
class ProductAttributeListScreen extends StatefulWidget {
  final String categoryId;

  /// Value ids to pre-tick (edit flow, from the product's existing variants).
  final List<String> preSelectedValueIds;

  const ProductAttributeListScreen({
    Key? key,
    required this.categoryId,
    this.preSelectedValueIds = const [],
  }) : super(key: key);

  @override
  State<ProductAttributeListScreen> createState() =>
      _ProductAttributeListScreenState();
}

class _ProductAttributeListScreenState
    extends State<ProductAttributeListScreen> {
  final Set<String> _selectedValueIds = {};

  @override
  void initState() {
    super.initState();
    _selectedValueIds.addAll(widget.preSelectedValueIds);
    Future.delayed(Duration.zero).then((_) {
      if (!mounted) return;
      context.read<AttributeProvider>().getAttributes(
            context: context,
            categoryId: widget.categoryId,
          );
    });
  }

  Color _hexColor(String? hex) {
    if (hex == null || hex.isEmpty) return Colors.grey;
    var h = hex.replaceAll("#", "").trim();
    if (h.length == 6) h = "FF$h";
    final v = int.tryParse(h, radix: 16);
    return v == null ? Colors.grey : Color(v);
  }

  /// What the seller may pick from: their own attributes, plus any global one
  /// this product already uses.
  ///
  /// Global attributes are being deprecated, so they are no longer offered for
  /// new selections. A product that already carries one keeps seeing it — the
  /// alternative is a seller opening an existing product, tapping Done, and
  /// losing those variants without being told. It stays flagged so they know
  /// which one to replace.
  List<Attribute> _visibleAttributes(List<Attribute> all) {
    return all
        .where((Attribute a) => !a.isGlobal || _isGrandfathered(a))
        .toList();
  }

  bool _isGrandfathered(Attribute a) =>
      a.values.any((v) => widget.preSelectedValueIds.contains(v.id));

  void _onDone() {
    final selected = <AttributeValue>[];
    // Deliberately the unfiltered list: a value the product already had must
    // survive the round trip even if its attribute is no longer offered.
    for (final attribute in context.read<AttributeProvider>().attributes) {
      for (final value in attribute.values) {
        if (_selectedValueIds.contains(value.id)) selected.add(value);
      }
    }
    Navigator.pop(context, selected);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: getAppBar(
        context: context,
        title: CustomTextLabel(
          jsonKey: productAttributesLabel,
          style: TextStyle(color: ColorsRes.mainTextColor),
        ),
      ),
      body: Consumer<AttributeProvider>(
        builder: (context, provider, _) {
          if (provider.state == AttributeState.loading ||
              provider.state == AttributeState.initial) {
            return getCategoryShimmer(context: context, count: 6);
          }
          final List<Attribute> visible = _visibleAttributes(
            provider.attributes,
          );
          if (visible.isEmpty) {
            // Everything this category offers is global: not an error, just
            // nothing left to pick since the deprecation. Point at the fix
            // rather than saying "no data found".
            final bool onlyGlobals = provider.attributes.isNotEmpty;
            return SizedBox(
              width: MediaQuery.of(context).size.width,
              height: MediaQuery.of(context).size.height * 0.7,
              child: DefaultBlankItemMessageScreen(
                image: "no_order_icon",
                title: onlyGlobals ? noAttributesMessageLabel : noDataLabel,
                description: onlyGlobals
                    ? noAttributesDescriptionLabel
                    : noDataFoundLabel,
                buttonTitle: tryAgainLabel,
                callback: () {
                  provider.getAttributes(
                    context: context,
                    categoryId: widget.categoryId,
                    forceRefresh: true,
                  );
                },
              ),
            );
          }
          return ListView.builder(
            padding: EdgeInsets.all(Constant.paddingOrMargin10),
            itemCount: visible.length,
            itemBuilder: (context, index) => _attributeSection(visible[index]),
          );
        },
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.all(Constant.paddingOrMargin10),
        child: InkWell(
          onTap: _onDone,
          child: Container(
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ColorsRes.appColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: CustomTextLabel(
              jsonKey: doneLabel,
              style: TextStyle(
                color: ColorsRes.appColorWhite,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _attributeSection(Attribute attribute) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomTextLabel(
                text: attribute.name ?? "",
                style: TextStyle(
                  color: ColorsRes.mainTextColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              if (attribute.isGlobal)
                CustomTextLabel(
                  jsonKey: globalAttributeReplaceHintLabel,
                  style: TextStyle(color: ColorsRes.appColor, fontSize: 11),
                ),
            ],
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children:
              attribute.values.map((v) => _valueChip(v)).toList(),
        ),
        getSizedBox(height: 12),
      ],
    );
  }

  Widget _valueChip(AttributeValue value) {
    final bool selected = _selectedValueIds.contains(value.id);
    final bool isColor = value.colorCode != null;
    final bool isImage = value.imageUrl != null;

    return InkWell(
      onTap: () {
        setState(() {
          if (selected) {
            _selectedValueIds.remove(value.id);
          } else {
            _selectedValueIds.add(value.id);
          }
        });
      },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? ColorsRes.appColor.withValues(alpha: 0.12)
              : Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? ColorsRes.appColor
                : ColorsRes.subTitleTextColor.withValues(alpha: 0.4),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isColor) ...[
              Container(
                height: 16,
                width: 16,
                decoration: BoxDecoration(
                  color: _hexColor(value.colorCode),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: ColorsRes.subTitleTextColor.withValues(alpha: 0.4),
                  ),
                ),
              ),
              getSizedBox(width: 6),
            ] else if (isImage) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 20,
                  width: 20,
                  child: setNetworkImg(
                    boxFit: BoxFit.cover,
                    image: value.imageUrl ?? "",
                  ),
                ),
              ),
              getSizedBox(width: 6),
            ],
            CustomTextLabel(
              text: value.label,
              style: TextStyle(
                color: selected ? ColorsRes.appColor : ColorsRes.mainTextColor,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            if (selected) ...[
              getSizedBox(width: 6),
              Icon(Icons.check_rounded, size: 16, color: ColorsRes.appColor),
            ],
          ],
        ),
      ),
    );
  }
}
