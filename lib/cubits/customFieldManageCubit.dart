import 'package:flutter_bloc/flutter_bloc.dart' show Cubit;
import 'package:project/helper/utils/generalImports.dart';
import 'package:project/repositories/customFieldsApi.dart';

/// Where the list stands. Orthogonal to
/// [CustomFieldManageState.isSubmitting], which describes a write against a
/// list that is already on screen.
enum CustomFieldManageStatus { initial, loading, loaded, error }

/// The custom-field screen's state, in one immutable object.
class CustomFieldManageState {
  const CustomFieldManageState({
    this.status = CustomFieldManageStatus.initial,
    this.message = '',
    this.fields = const <CustomField>[],
    this.module = ApiAndParams.customFieldModuleProduct,
    this.isSubmitting = false,
  });

  final CustomFieldManageStatus status;

  /// Why the load failed. Empty in every other status.
  final String message;

  final List<CustomField> fields;

  /// The module whose fields are managed. The seller panel manages product
  /// custom fields; kept on the state so the same cubit serves other modules
  /// and so a reload after a write targets the module actually being shown.
  final String module;

  /// A write (save / toggle / delete) is in flight — screens disable actions.
  final bool isSubmitting;

  bool get isLoaded => status == CustomFieldManageStatus.loaded;

  CustomFieldManageState copyWith({
    CustomFieldManageStatus? status,
    String? message,
    List<CustomField>? fields,
    String? module,
    bool? isSubmitting,
  }) {
    return CustomFieldManageState(
      status: status ?? this.status,
      message: message ?? this.message,
      fields: fields ?? this.fields,
      module: module ?? this.module,
      isSubmitting: isSubmitting ?? this.isSubmitting,
    );
  }
}

/// Drives the seller-owned custom field management screen: the list (own +
/// global admin fields, including inactive ones) and the create / edit / toggle
/// / delete writes against it. Global fields are read-only here —
/// [CustomField.isMine] decides whether the row shows actions.
class CustomFieldManageCubit extends Cubit<CustomFieldManageState> {
  CustomFieldManageCubit() : super(const CustomFieldManageState());

  /// The screen can be popped while a request is in flight; emitting after
  /// close throws.
  void _emit(CustomFieldManageState next) {
    if (isClosed) return;
    emit(next);
  }

  /// Loads [module], or the module already on the state when none is given.
  ///
  /// Takes no [BuildContext] — the provider this replaces declared one and
  /// never used it, which is what kept the load untestable without a widget
  /// tree.
  Future<void> loadFields({String? module, bool showLoader = true}) async {
    final String target = module ?? state.module;
    if (showLoader) {
      _emit(
        state.copyWith(
          status: CustomFieldManageStatus.loading,
          module: target,
        ),
      );
    } else if (target != state.module) {
      _emit(state.copyWith(module: target));
    }
    try {
      final List<CustomField> fields = await getCustomFieldsManageList(
        module: target,
      );
      _emit(
        state.copyWith(
          status: CustomFieldManageStatus.loaded,
          fields: fields,
          message: '',
        ),
      );
    } catch (e) {
      _emit(
        state.copyWith(
          status: CustomFieldManageStatus.error,
          message: e.toString(),
        ),
      );
    }
  }

  /// Create (isEdit false) or edit (isEdit true, [id] set) one field.
  /// [translations] is keyed by language id → {name, options[]}, assembled by
  /// the screen so this cubit stays language-agnostic. Returns the server
  /// message; success is signalled by [ok] on the returned record.
  Future<({bool ok, String message})> saveField({
    required bool isEdit,
    String? id,
    required String type,
    required bool isRequired,
    required bool status,
    required Map<String, dynamic> translations,
  }) async {
    _emit(state.copyWith(isSubmitting: true));
    try {
      final Map<String, dynamic> body = {
        ApiAndParams.module: state.module,
        ApiAndParams.type: type,
        ApiAndParams.isRequired: isRequired ? 1 : 0,
        ApiAndParams.status: status ? 1 : 0,
        ApiAndParams.translations: translations,
        if (isEdit && id != null) ApiAndParams.id: id,
      };
      final res = await saveCustomFieldRepository(body: body, isEdit: isEdit);
      final bool ok = res[ApiAndParams.status].toString() == "1";
      return (ok: ok, message: res[ApiAndParams.message]?.toString() ?? "");
    } catch (e) {
      return (ok: false, message: e.toString());
    } finally {
      _emit(state.copyWith(isSubmitting: false));
    }
  }

  Future<({bool ok, String message})> toggleStatus({
    required CustomField field,
  }) async {
    _emit(state.copyWith(isSubmitting: true));
    try {
      final res = await updateCustomFieldStatusRepository(
        id: field.id,
        status: !field.status,
      );
      final bool ok = res[ApiAndParams.status].toString() == "1";
      return (ok: ok, message: res[ApiAndParams.message]?.toString() ?? "");
    } catch (e) {
      return (ok: false, message: e.toString());
    } finally {
      _emit(state.copyWith(isSubmitting: false));
    }
  }

  Future<({bool ok, String message})> deleteField({
    required String id,
  }) async {
    _emit(state.copyWith(isSubmitting: true));
    try {
      final res = await deleteCustomFieldRepository(id: id);
      final bool ok = res[ApiAndParams.status].toString() == "1";
      return (ok: ok, message: res[ApiAndParams.message]?.toString() ?? "");
    } catch (e) {
      return (ok: false, message: e.toString());
    } finally {
      _emit(state.copyWith(isSubmitting: false));
    }
  }
}
