import 'package:flutter_bloc/flutter_bloc.dart' show Cubit;
import 'package:project/helper/utils/generalImports.dart';
import 'package:project/repositories/addonsApi.dart';
class AddonOptionInput {
  String? id;
  final Map<String, String> nameByLang;
  double price;
  double? discountedPrice;
  AddonOptionInput({
    this.id,
    Map<String, String>? nameByLang,
    this.price = 0,
    this.discountedPrice,
  }) : nameByLang = nameByLang ?? {};
}
enum AddonManageStatus { initial, loading, loaded, error }
class AddonManageState {
  const AddonManageState({
    this.status = AddonManageStatus.initial,
    this.message = '',
    this.addons = const <AddonGroup>[],
    this.page = 1,
    this.total = 0,
    this.isLoadingMore = false,
    this.isSubmitting = false,
  });
  final AddonManageStatus status;
  final String message;
  final List<AddonGroup> addons;
  final int page;
  final int total;
  final bool isLoadingMore;
  final bool isSubmitting;
  bool get hasMore => addons.length < total;
  AddonManageState copyWith({
    AddonManageStatus? status,
    String? message,
    List<AddonGroup>? addons,
    int? page,
    int? total,
    bool? isLoadingMore,
    bool? isSubmitting,
  }) {
    return AddonManageState(
      status: status ?? this.status,
      message: message ?? this.message,
      addons: addons ?? this.addons,
      page: page ?? this.page,
      total: total ?? this.total,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isSubmitting: isSubmitting ?? this.isSubmitting,
    );
  }
}
class AddonManageCubit extends Cubit<AddonManageState> {
  AddonManageCubit() : super(const AddonManageState());
  static const int _perPage = 10;
  void _emit(AddonManageState next) {
    if (isClosed) return;
    emit(next);
  }
  Future<void> loadFirstPage({bool showLoader = true}) async {
    _emit(
      state.copyWith(
        page: 1,
        status: showLoader ? AddonManageStatus.loading : null,
      ),
    );
    try {
      final Map<String, dynamic> data =
          await getAddonsManageListRepository(page: 1, perPage: _perPage);
      _emit(
        state.copyWith(
          status: AddonManageStatus.loaded,
          page: 1,
          total: int.tryParse(data[ApiAndParams.total].toString()) ?? 0,
          addons: parseAddonGroupList(data[ApiAndParams.data]),
          message: '',
        ),
      );
    } catch (e) {
      _emit(
        state.copyWith(
          status: AddonManageStatus.error,
          message: e.toString(),
        ),
      );
    }
  }
  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore) return;
    _emit(state.copyWith(isLoadingMore: true));
    try {
      final int nextPage = state.page + 1;
      final Map<String, dynamic> data = await getAddonsManageListRepository(
        page: nextPage,
        perPage: _perPage,
      );
      _emit(
        state.copyWith(
          page: nextPage,
          total: int.tryParse(data[ApiAndParams.total].toString()) ??
              state.total,
          addons: <AddonGroup>[
            ...state.addons,
            ...parseAddonGroupList(data[ApiAndParams.data]),
          ],
          isLoadingMore: false,
        ),
      );
    } catch (_) {
      _emit(state.copyWith(isLoadingMore: false));
    }
  }
  Future<({bool ok, String message})> saveAddon({
    required bool isEdit,
    String? id,
    required Map<String, String> nameByLang,
    required Map<String, String> subTitleByLang,
    required String type,
    required String selectionType,
    required int maxSelect,
    required bool status,
    required List<AddonOptionInput> options,
  }) async {
    _emit(state.copyWith(isSubmitting: true));
    try {
      final Map<String, dynamic> body = _buildBody(
        nameByLang: nameByLang,
        subTitleByLang: subTitleByLang,
        type: type,
        selectionType: selectionType,
        maxSelect: maxSelect,
        status: status,
        options: options,
      );
      if ((body[ApiAndParams.translations] as Map).isEmpty) {
        return (
          ok: false,
          message: "Cannot save: no language is available to write the name to.",
        );
      }
      if (isEdit && id != null) body[ApiAndParams.id] = id;
      final res = await saveAddonRepository(body: body, isEdit: isEdit);
      final bool ok = res[ApiAndParams.status].toString() == "1";
      return (
        ok: ok,
        message: (res[ApiAndParams.message] ??
                (res[ApiAndParams.data] is Map
                    ? res[ApiAndParams.data]["message"]
                    : ""))
            ?.toString() ??
            "",
      );
    } catch (e) {
      return (ok: false, message: e.toString());
    } finally {
      _emit(state.copyWith(isSubmitting: false));
    }
  }
  Future<({bool ok, String message})> toggleStatus(AddonGroup group) {
    if (group.nameByLang.isEmpty) {
      return Future.value((
        ok: false,
        message: "Cannot update: this add-on has no saved translations.",
      ));
    }
    return saveAddon(
      isEdit: true,
      id: group.id,
      nameByLang: group.nameByLang,
      subTitleByLang: group.subTitleByLang,
      type: group.type.isNotEmpty ? group.type : group.derivedType,
      selectionType: group.selectionType,
      maxSelect: group.maxSelect,
      status: !group.status,
      options: group.options
          .map((AddonOption o) => AddonOptionInput(
                id: o.id,
                nameByLang: Map<String, String>.from(o.nameByLang),
                price: o.price,
                discountedPrice: o.discountedPrice,
              ))
          .toList(),
    );
  }
  Map<String, dynamic> _buildBody({
    required Map<String, String> nameByLang,
    required Map<String, String> subTitleByLang,
    required String type,
    required String selectionType,
    required int maxSelect,
    required bool status,
    required List<AddonOptionInput> options,
  }) {
    final Map<String, dynamic> translations = {};
    for (final String langId in <String>{
      ...nameByLang.keys,
      ...subTitleByLang.keys,
    }) {
      if (langId.isEmpty) continue;
      translations[langId] = {
        ApiAndParams.name: nameByLang[langId] ?? "",
        ApiAndParams.subTitle: subTitleByLang[langId] ?? "",
      };
    }
    return {
      ApiAndParams.translations: translations,
      ApiAndParams.type: type,
      ApiAndParams.selectionType: selectionType,
      ApiAndParams.maxSelect: maxSelect,
      ApiAndParams.status: status ? 1 : 0,
      ApiAndParams.options: options.map((AddonOptionInput o) {
        final Map<String, dynamic> optionTranslations = {};
        o.nameByLang.forEach((langId, name) {
          if (langId.isEmpty) return;
          optionTranslations[langId] = {ApiAndParams.name: name};
        });
        return {
          ApiAndParams.id: o.id,
          ApiAndParams.price: o.price,
          ApiAndParams.discountedPrice: o.discountedPrice,
          ApiAndParams.translations: optionTranslations,
        };
      }).toList(),
    };
  }
  Future<({bool ok, String message})> deleteAddon({required String id}) async {
    _emit(state.copyWith(isSubmitting: true));
    try {
      final res = await deleteAddonRepository(id: id);
      final bool ok = res[ApiAndParams.status].toString() == "1";
      return (ok: ok, message: res[ApiAndParams.message]?.toString() ?? "");
    } catch (e) {
      return (ok: false, message: e.toString());
    } finally {
      _emit(state.copyWith(isSubmitting: false));
    }
  }
}