import 'package:flutter_bloc/flutter_bloc.dart' show Cubit;
import 'package:project/helper/utils/generalImports.dart';
class AttributeValueInput {
  String? id;
  String value;
  String shortCode;
  String colorCode;
  String? imagePath;
  final String? imageUrl;
  AttributeValueInput({
    this.id,
    this.value = "",
    this.shortCode = "",
    this.colorCode = "",
    this.imagePath,
    this.imageUrl,
  });
}
enum AttributeManageStatus { initial, loading, loaded, error }
class AttributeManageState {
  const AttributeManageState({
    this.status = AttributeManageStatus.initial,
    this.message = '',
    this.attributes = const <Attribute>[],
    this.page = 1,
    this.total = 0,
    this.isLoadingMore = false,
    this.isSubmitting = false,
  });
  final AttributeManageStatus status;
  final String message;
  final List<Attribute> attributes;
  final int page;
  final int total;
  final bool isLoadingMore;
  final bool isSubmitting;
  bool get hasMore => attributes.length < total;
  AttributeManageState copyWith({
    AttributeManageStatus? status,
    String? message,
    List<Attribute>? attributes,
    int? page,
    int? total,
    bool? isLoadingMore,
    bool? isSubmitting,
  }) {
    return AttributeManageState(
      status: status ?? this.status,
      message: message ?? this.message,
      attributes: attributes ?? this.attributes,
      page: page ?? this.page,
      total: total ?? this.total,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isSubmitting: isSubmitting ?? this.isSubmitting,
    );
  }
}
class AttributeManageCubit extends Cubit<AttributeManageState> {
  AttributeManageCubit() : super(const AttributeManageState());
  static const int _perPage = 15;
  void _emit(AttributeManageState next) {
    if (isClosed) return;
    emit(next);
  }
  Future<void> loadFirstPage({bool showLoader = true}) async {
    _emit(
      state.copyWith(
        page: 1,
        status: showLoader ? AttributeManageStatus.loading : null,
      ),
    );
    try {
      final Map<String, dynamic> data =
          await getAttributesManageListRepository(page: 1, perPage: _perPage);
      _emit(
        state.copyWith(
          status: AttributeManageStatus.loaded,
          page: 1,
          total: int.tryParse(data[ApiAndParams.total].toString()) ?? 0,
          attributes: _parse(data[ApiAndParams.data]),
          message: '',
        ),
      );
    } catch (e) {
      _emit(
        state.copyWith(
          status: AttributeManageStatus.error,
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
      final Map<String, dynamic> data = await getAttributesManageListRepository(
        page: nextPage,
        perPage: _perPage,
      );
      _emit(
        state.copyWith(
          page: nextPage,
          total: int.tryParse(data[ApiAndParams.total].toString()) ??
              state.total,
          attributes: <Attribute>[
            ...state.attributes,
            ..._parse(data[ApiAndParams.data]),
          ],
          isLoadingMore: false,
        ),
      );
    } catch (_) {
      _emit(state.copyWith(isLoadingMore: false));
    }
  }
  List<Attribute> _parse(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map((e) => Attribute.fromJson(e))
        .toList();
  }
  Future<({bool ok, String message})> saveAttribute({
    required bool isEdit,
    String? id,
    required String type,
    required bool status,
    required Map<String, String> translations,
    required List<AttributeValueInput> values,
    required List<String> categoryIds,
    required bool syncCategories,
  }) async {
    _emit(state.copyWith(isSubmitting: true));
    try {
      final Map<String, dynamic> params = {
        ApiAndParams.status: status ? "1" : "0",
        ApiAndParams.type: type,
      };
      final Map<String, dynamic> translationsMap = {};
      translations.forEach((langId, name) {
        translationsMap[langId] = {ApiAndParams.name: name};
      });
      params[ApiAndParams.translations] = translationsMap;
      final List<Map<String, dynamic>> valuesList = [];
      final Map<String, File> files = {};
      for (int i = 0; i < values.length; i++) {
        final AttributeValueInput v = values[i];
        final Map<String, dynamic> vm = {
          ApiAndParams.sequence: i.toString(),
          ApiAndParams.value: v.value,
          ApiAndParams.shortCode: v.shortCode,
        };
        if (isEdit && v.id != null && v.id!.isNotEmpty) {
          vm[ApiAndParams.id] = v.id;
        }
        if (type == "color") {
          vm[ApiAndParams.colorCode] = v.colorCode;
        }
        valuesList.add(vm);
        if (type == "image" &&
            v.imagePath != null &&
            v.imagePath!.isNotEmpty) {
          files["${ApiAndParams.values}[$i][${ApiAndParams.image}]"] =
              File(v.imagePath!);
        }
      }
      params[ApiAndParams.values] = valuesList;
      if (syncCategories) {
        params[ApiAndParams.categoryIdsProvided] = "1";
        for (int i = 0; i < categoryIds.length; i++) {
          params["${ApiAndParams.categoryIds}[$i]"] = categoryIds[i];
        }
      }
      if (isEdit && id != null) params[ApiAndParams.id] = id;
      final res = await saveAttributeRepository(
        params: params,
        files: files,
        isEdit: isEdit,
      );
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
  Future<({bool ok, String message})> deleteAttribute({
    required String id,
  }) async {
    _emit(state.copyWith(isSubmitting: true));
    try {
      final res = await deleteAttributeRepository(id: id);
      final bool ok = res[ApiAndParams.status].toString() == "1";
      return (ok: ok, message: res[ApiAndParams.message]?.toString() ?? "");
    } catch (e) {
      return (ok: false, message: e.toString());
    } finally {
      _emit(state.copyWith(isSubmitting: false));
    }
  }
}