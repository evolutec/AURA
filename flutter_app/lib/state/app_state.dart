import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../Parametres/Agents/agent_profile.dart';
import '../Parametres/CloudProviders/cloud_provider.dart';
import '../logger.dart';

class AppState extends ChangeNotifier {
  List<AgentProfile> agents = AgentProfile.defaults;
  String selectedAgent = 'ask';
  String selectedProvider = 'local';
  String? selectedModel;
  List<CloudProvider> cloudProviders = [];
  String modelsDir = 'C:\\Users\\evolu\\Documents\\LIA-X\\Models';
  String ramHeadroom = '512';
  String temperature = '0.7';
  String topP = '0.95';
  String topK = '40';
  String maxTokens = '512';
  String idleMinutes = '5';
  bool sidebarExpanded = true;
  double dockWidth = 340;
  bool toolsEnabled = true;
  final Set<String> loadedModels = {};

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    var loadedAgents = agents;
    final rawAgents = prefs.getString('agents');
    if (rawAgents != null) {
      try {
        final decoded = jsonDecode(rawAgents) as List<dynamic>;
        final parsed = decoded
            .whereType<Map<String, dynamic>>()
            .map(AgentProfile.fromJson)
            .where((a) => a.id.isNotEmpty && a.name.isNotEmpty)
            .toList();
        if (parsed.isNotEmpty) loadedAgents = parsed;
      } catch (e) {
        AppLogger.error('load agents failed: $e');
      }
    }
    agents = loadedAgents;
    final savedAgent = prefs.getString('selectedAgent') ?? selectedAgent;
    selectedAgent = agents.any((a) => a.id == savedAgent)
        ? savedAgent
        : agents.first.id;
    selectedProvider = prefs.getString('selectedProvider') ?? selectedProvider;
    selectedModel = prefs.getString('selectedModel');
    modelsDir = prefs.getString('modelsDir') ?? modelsDir;
    ramHeadroom = prefs.getString('ramHeadroom') ?? ramHeadroom;
    temperature = prefs.getString('temperature') ?? temperature;
    topP = prefs.getString('topP') ?? topP;
    topK = prefs.getString('topK') ?? topK;
    maxTokens = prefs.getString('maxTokens') ?? maxTokens;
    idleMinutes = prefs.getString('idleMinutes') ?? idleMinutes;
    sidebarExpanded = prefs.getBool('sidebarExpanded') ?? sidebarExpanded;
    dockWidth = prefs.getDouble('dockWidth') ?? dockWidth;
    toolsEnabled = true;
    final rawLoaded = prefs.getString('loaded_models');
    if (rawLoaded != null && rawLoaded.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawLoaded) as List<dynamic>;
        loadedModels
          ..clear()
          ..addAll(decoded.map((e) => e.toString()));
      } catch (e) {
        AppLogger.error('load loaded_models failed: $e');
      }
    }
    notifyListeners();
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selectedAgent', selectedAgent);
    await prefs.setString('selectedProvider', selectedProvider);
    if (selectedModel != null) {
      await prefs.setString('selectedModel', selectedModel!);
    }
    await prefs.setString('modelsDir', modelsDir);
    await prefs.setString('ramHeadroom', ramHeadroom);
    await prefs.setString('temperature', temperature);
    await prefs.setString('topP', topP);
    await prefs.setString('topK', topK);
    await prefs.setString('maxTokens', maxTokens);
    await prefs.setString('idleMinutes', idleMinutes);
    await prefs.setBool('sidebarExpanded', sidebarExpanded);
    await prefs.setDouble('dockWidth', dockWidth);
    await prefs.setString('loaded_models', jsonEncode(loadedModels.toList()));
  }
}