// lib/services/energy_service.dart
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/energy_data.dart';

class EnergyService {
  static final EnergyService _instance = EnergyService._internal();
  factory EnergyService() => _instance;
  EnergyService._internal();

  // Кеш для швидкого доступу
  final Map<String, List<EnergyData>> _cache = {};

  // Додає нові дані
  Future<void> addEnergyData(String deviceId, EnergyData data) async {
    try {
      print(
          'EnergyService: Adding data for $deviceId - ${data.powerKw} kW at ${data.timestamp}');

      // Оновлюємо кеш
      if (!_cache.containsKey(deviceId)) {
        _cache[deviceId] = [];
      }
      _cache[deviceId]!.add(data);

      // Обмежуємо розмір кешу
      if (_cache[deviceId]!.length > 1000) {
        _cache[deviceId]!.removeAt(0);
      }

      // Зберігаємо в SharedPreferences
      await _saveToStorage(deviceId);

      print(
          'EnergyService: Data saved successfully. Total points: ${_cache[deviceId]!.length}');
    } catch (e) {
      print('EnergyService: Error adding data: $e');
    }
  }

  // Отримує дані
  Future<List<EnergyData>> getEnergyData(String deviceId) async {
    try {
      // Якщо є в кеші - повертаємо
      if (_cache.containsKey(deviceId) && _cache[deviceId]!.isNotEmpty) {
        print(
            'EnergyService: Returning ${_cache[deviceId]!.length} points from cache');
        return List.from(_cache[deviceId]!);
      }

      // Інакше завантажуємо зі сховища
      await _loadFromStorage(deviceId);

      print(
          'EnergyService: Loaded ${_cache[deviceId]?.length ?? 0} points from storage');
      return _cache[deviceId] ?? [];
    } catch (e) {
      print('EnergyService: Error getting data: $e');
      return [];
    }
  }

  // Очищає дані
  Future<void> clearData(String deviceId) async {
    try {
      _cache.remove(deviceId);

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('energy_$deviceId');

      print('EnergyService: Data cleared for $deviceId');
    } catch (e) {
      print('EnergyService: Error clearing data: $e');
    }
  }

  // Зберігає в сховище
  Future<void> _saveToStorage(String deviceId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = _cache[deviceId] ?? [];

      // Зберігаємо тільки останні 500 записів
      final toSave = data.length > 500 ? data.sublist(data.length - 500) : data;

      final jsonList = toSave.map((e) => e.toJson()).toList();
      await prefs.setString('energy_$deviceId', json.encode(jsonList));
    } catch (e) {
      print('EnergyService: Error saving to storage: $e');
    }
  }

  // Завантажує зі сховища
  Future<void> _loadFromStorage(String deviceId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString('energy_$deviceId');

      if (jsonString != null) {
        final jsonList = json.decode(jsonString) as List;
        _cache[deviceId] = jsonList.map((e) => EnergyData.fromJson(e)).toList();
      } else {
        _cache[deviceId] = [];
      }
    } catch (e) {
      print('EnergyService: Error loading from storage: $e');
      _cache[deviceId] = [];
    }
  }
}
