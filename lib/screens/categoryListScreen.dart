import 'package:flutter/material.dart';
import 'package:project/helper/utils/generalImports.dart';
import 'package:project/models/productList.dart';

class CategoryListScreen extends StatefulWidget {
  final String? from;

  CategoryListScreen({Key? key, this.from}) : super(key: key);

  @override
  State<CategoryListScreen> createState() => _CategoryListScreenState();
}

class _CategoryListScreenState extends State<CategoryListScreen> {
  TextEditingController searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _searchDebounce;

  Map<String, String> _buildParams() {
    final provider = context.read<CategoryListProvider>();
    final lastId = provider.selectedCategoryIdsList[provider.selectedCategoryIdsList.length - 1];
    return {
      ApiAndParams.categoryId: lastId != "0" ? lastId : "0",
      ApiAndParams.search: searchController.text,
    };
  }

  @override
  void initState() {
    super.initState();

    Future.delayed(Duration.zero).then((value) {
      if (!mounted) return;
      context.read<CategoryListProvider>().getCategoryApiProvider(
            context: context,
            params: _buildParams(),
          );

      searchController.addListener(() {
        _searchDebounce?.cancel();
        _searchDebounce = Timer(const Duration(milliseconds: 400), () {
          if (!mounted) return;
          context.read<CategoryListProvider>().getCategoryApiProvider(
                context: context,
                params: _buildParams(),
                showError: false,
              );
        });
      });
    });
  }

  @override
  dispose() {
    _searchDebounce?.cancel();
    _searchFocusNode.dispose();
    searchController.dispose();
    super.dispose();
  }

  apicall(){
  Map<String, String> params = {};
    //params[ApiAndParams.sellerId] = Constant.session.getData("id");
    params[ApiAndParams.categoryId] = context
        .read<CategoryListProvider>()
        .selectedCategoryIdsList[context.read<CategoryListProvider>().selectedCategoryIdsList.length - 1];

    params[ApiAndParams.search] = searchController.text.toString();
    return context.read<CategoryListProvider>().getCategoryApiProvider(context: context, params: params);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: getAppBar(
        context: context,
        title: CustomTextLabel(
          jsonKey: titleCategoriesLabel,
          style: TextStyle(color: ColorsRes.mainTextColor),
        ),
      ),
      body: setRefreshIndicator(
        refreshCallback: () {
          return apicall();
        },
        child: SingleChildScrollView(
          child: Column(
            children: [
              Padding(
                padding:
                    EdgeInsetsDirectional.only(start: 10, end: 10, top: 10),
                child: editBoxWidget(
                  maxlines: 1,
                  context: context,
                  edtController: searchController,
                  focusNode: _searchFocusNode,
                  validationFunction: (value)=> optionalFieldValidation("",  ""),
                  label: getTranslatedValue(context, searchLabel),
                  hint: getTranslatedValue(context, searchLabel),
                  bgcolor: Theme.of(context).cardColor,
                  inputType: TextInputType.text,
                  tailIcon: searchController.text.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            searchController.clear();
                          },
                          icon: Icon(
                            Icons.close_rounded,
                            color: ColorsRes.mainTextColor,
                          ),
                        )
                      : null,
                ),
              ),
              subCategorySequenceWidget(),
              categoryWidget(),
            ],
          ),
        ),
      ),
    );
  }

  //categoryList ui
  categoryWidget() {
    return Column(
      mainAxisSize: .min,
      children: [
        Consumer<CategoryListProvider>(
            builder: (context, categoryListProvider, _) {
          if (categoryListProvider.showingProducts) {
            return productBrowseWidget(categoryListProvider);
          }
          return categoryListProvider.categoryState == CategoryState.loaded
              ? Card(
                  color: Theme.of(context).cardColor,
                  surfaceTintColor: ColorsRes.appColorTransparent,
                  elevation: 0,
                  margin: EdgeInsets.symmetric(
                      horizontal: Constant.paddingOrMargin10,
                      vertical: Constant.paddingOrMargin10),
                  child: (categoryListProvider.categories.isEmpty) ?
                SizedBox(width: MediaQuery.of(context).size.width, height: MediaQuery.of(context).size.height * 0.78,
                  child: DefaultBlankItemMessageScreen(
                      image: "no_order_icon",
                      title: noDataLabel,
                              description: noDataFoundLabel,
                              buttonTitle: tryAgainLabel,
                              callback: () {
                                apicall();
                              },
                  ),
                ):GridView.builder(
                    itemCount: categoryListProvider.categories.length,
                    padding: EdgeInsets.symmetric(
                        horizontal: Constant.paddingOrMargin10,
                        vertical: Constant.paddingOrMargin10),
                    shrinkWrap: true,
                    physics: NeverScrollableScrollPhysics(),
                    itemBuilder: (BuildContext context, int index) {
                      CategoryData category =
                          categoryListProvider.categories[index];

                      categoryListProvider.subCategoriesList[
                          categoryListProvider.selectedCategoryIdsList[
                              categoryListProvider
                                      .selectedCategoryIdsList.length -
                                  1]] = categoryListProvider.categories;

                      return CategoryItemContainer(
                          category: category,
                          voidCallBack: () {
                            if (category.hasChild == true) {
                              context
                                  .read<CategoryListProvider>()
                                  .selectedCategoryIdsList
                                  .add(
                                    category.id.toString(),
                                  );
                              context
                                  .read<CategoryListProvider>()
                                  .selectedCategoryNamesList
                                  .add(category.translations?.name ?? "");

                              Map<String, String> params = {};
                              // params[ApiAndParams.sellerId] = Constant.session.getData("id");
                              params[ApiAndParams.categoryId] = context
                                  .read<CategoryListProvider>()
                                  .selectedCategoryIdsList[context
                                      .read<CategoryListProvider>()
                                      .selectedCategoryIdsList
                                      .length -
                                  1];

                              params[ApiAndParams.search] =
                                  searchController.text.toString();
                              context
                                  .read<CategoryListProvider>()
                                  .getCategoryApiProvider(
                                      context: context, params: params);

                              setState(() {});
                            } else if (widget.from != null &&
                                widget.from == "product_add") {
                              Navigator.pop(context, category);
                            } else {
                              // Browse mode, leaf category (no sub-categories):
                              // show its products in this same screen.
                              final provider =
                                  context.read<CategoryListProvider>();
                              provider.selectedCategoryIdsList
                                  .add(category.id.toString());
                              provider.selectedCategoryNamesList
                                  .add(category.translations?.name ?? "");
                              provider.getCategoryProducts(
                                categoryId: category.id.toString(),
                                categoryName: category.translations?.name ?? "",
                                context: context,
                              );
                              setState(() {});
                            }
                          });
                    },
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        childAspectRatio: 0.8,
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10),
                  ),
                )
              : categoryListProvider.categoryState == CategoryState.loading
                  ? getCategoryShimmer(context: context, count: 9)
                  : SizedBox.shrink();
        }),
      ],
    );
  }

  // Inline product list shown when a leaf category is opened in browse mode.
  productBrowseWidget(CategoryListProvider provider) {
    if (provider.productsState == CategoryState.loading) {
      return getCategoryShimmer(context: context, count: 6);
    }
    if (provider.categoryProducts.isEmpty) {
      return SizedBox(
        width: MediaQuery.of(context).size.width,
        height: MediaQuery.of(context).size.height * 0.6,
        child: DefaultBlankItemMessageScreen(
          image: "no_order_icon",
          title: noDataLabel,
          description: noDataFoundLabel,
          buttonTitle: tryAgainLabel,
          callback: () {
            provider.getCategoryProducts(
              categoryId: provider.selectedCategoryIdsList.last,
              categoryName: provider.productsCategoryName,
              context: context,
            );
          },
        ),
      );
    }
    return ListView.builder(
      shrinkWrap: true,
      physics: NeverScrollableScrollPhysics(),
      padding: EdgeInsets.all(Constant.paddingOrMargin10),
      itemCount: provider.categoryProducts.length,
      itemBuilder: (context, index) =>
          productBrowseCard(provider.categoryProducts[index]),
    );
  }

  // Lightweight, tappable product row for the category browse view. Tap opens
  // the product detail, where the seller can edit/delete as usual.
  productBrowseCard(ProductListItem product) {
    final variants = product.variants ?? [];
    final Variants? variant = variants.isNotEmpty ? variants.first : null;
    final bool hasDiscount = variant != null &&
        double.tryParse(variant.discountedPrice?.toString() ?? "0") != 0;
    final String priceText = variant == null
        ? ""
        : (hasDiscount
            ? variant.discountedPrice.toString().currency
            : variant.price.toString().currency);
    final String label = variant?.variantLabel ?? "";

    return GestureDetector(
      onTap: () {
        Navigator.pushNamed(context, productDetailScreen, arguments: product);
      },
      child: Container(
        margin: EdgeInsets.only(bottom: Constant.paddingOrMargin10),
        padding: EdgeInsets.all(Constant.paddingOrMargin10),
        decoration: DesignConfig.boxDecoration(
            Theme.of(context).scaffoldBackgroundColor, 8),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 56,
                width: 56,
                child: setNetworkImg(
                  boxFit: BoxFit.cover,
                  image: product.imageUrl ?? "",
                ),
              ),
            ),
            getSizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomTextLabel(
                    text: product.translations?.name ?? product.name ?? "",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ColorsRes.mainTextColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (label.isNotEmpty) ...[
                    getSizedBox(height: 2),
                    CustomTextLabel(
                      text: label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ColorsRes.subTitleTextColor,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (priceText.isNotEmpty) ...[
              getSizedBox(width: 8),
              CustomTextLabel(
                text: priceText,
                style: TextStyle(
                  color: ColorsRes.appColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  //category index widget
  subCategorySequenceWidget() {
    return Consumer<CategoryListProvider>(
        builder: (context, categoryListProvider, _) {
      return categoryListProvider.selectedCategoryIdsList.length > 1
          ? Container(
              margin: EdgeInsets.all(Constant.paddingOrMargin10),
              padding: EdgeInsets.all(Constant.paddingOrMargin10),
              width: double.maxFinite,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.all(
                  Radius.circular(5),
                ),
              ),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.start,
                runSpacing: 5,
                spacing: 5,
                children: List.generate(
                    categoryListProvider.selectedCategoryIdsList.length,
                    (index) {
                  return GestureDetector(
                    onTap: () {
                      if (categoryListProvider.selectedCategoryIdsList.length !=
                          index) {
                        categoryListProvider.setCategoryData(index);
                      }
                    },
                    child: CustomTextLabel(
                        text:
                            "${categoryListProvider.selectedCategoryNamesList[index]}${categoryListProvider.selectedCategoryNamesList.length == (index + 1) ? "" : " > "}"),
                  );
                }),
              ),
            )
          : SizedBox.shrink();
    });
  }
}