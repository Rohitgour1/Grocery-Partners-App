import 'package:flutter/material.dart';
import 'package:project/helper/utils/generalImports.dart';

enum ModuleState { initial, loading, loaded, error }

/// Holds the module list for the seller registration picker.
///
/// Unlike the customer app, the partner app does not switch modules at runtime
/// or send an X-Module-Id header — a seller belongs to exactly one module,
/// chosen here at registration and fixed forever after. This provider only
/// loads the choices and tracks the selected one.
class ModuleProvider extends ChangeNotifier {
  ModuleState moduleState = ModuleState.initial;
  String message = "";
  List<ModuleModel> modules = [];

  /// Module id the seller picked on the registration form ("" until chosen).
  String selectedModuleId = "";

  ModuleModel? get selectedModule {
    for (final m in modules) {
      if (m.id.toString() == selectedModuleId) return m;
    }
    return null;
  }

  Future<void> getModulesProvider() async {
    moduleState = ModuleState.loading;
    notifyListeners();
    try {
      Map<String, dynamic> response = await getModules();

      if (response[ApiAndParams.status].toString() == "1") {
        final parsed = ModulesResponse.fromJson(response);

        // only active modules, ordered by sort then id
        modules = parsed.data.where((m) => m.isActive).toList()
          ..sort((a, b) {
            final bySort = a.sort.compareTo(b.sort);
            return bySort != 0 ? bySort : a.id.compareTo(b.id);
          });

        moduleState = ModuleState.loaded;
      } else {
        message = response[ApiAndParams.message]?.toString() ?? "";
        moduleState = ModuleState.error;
      }
    } catch (e) {
      debugPrint("API Error in getModulesProvider: $e");
      message = e.toString();
      moduleState = ModuleState.error;
    }
    notifyListeners();
  }

  void setSelectedModule(String moduleId) {
    if (moduleId == selectedModuleId) return;
    selectedModuleId = moduleId;
    notifyListeners();
  }
}
