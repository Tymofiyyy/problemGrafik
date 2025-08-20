// lib/screens/energy_chart_screen.dart
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import '../models/device.dart';
import '../models/energy_data.dart';
import '../services/energy_service.dart';

class EnergyChartScreen extends StatefulWidget {
  final Device device;

  const EnergyChartScreen({super.key, required this.device});

  @override
  State<EnergyChartScreen> createState() => _EnergyChartScreenState();
}

class _EnergyChartScreenState extends State<EnergyChartScreen> {
  List<EnergyData> _allData = [];
  List<EnergyData> _filteredData = [];
  String _selectedPeriod = '24h';
  bool _isLoading = true;
  Timer? _updateTimer;

  final Map<String, String> _periodOptions = {
    '1h': '1 година',
    '6h': '6 годин',
    '24h': '24 години',
    '7d': '7 днів',
    '30d': '30 днів',
    'all': 'Весь час',
  };

  @override
  void initState() {
    super.initState();
    _loadData();
    // Автоматичне оновлення кожні 5 секунд
    _updateTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _loadData();
    });
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    try {
      final energyService = EnergyService();
      _allData = await energyService.getEnergyData(widget.device.deviceId);

      debugPrint(
          'EnergyChartScreen: Loaded ${_allData.length} energy data points for ${widget.device.deviceId}');

      if (_allData.isNotEmpty) {
        debugPrint(
            'First data: ${_allData.first.timestamp} - ${_allData.first.powerKw} kW');
        debugPrint(
            'Last data: ${_allData.last.timestamp} - ${_allData.last.powerKw} kW');
      } else {
        debugPrint('EnergyChartScreen: No data available yet');
      }

      _filterData();
    } catch (e) {
      debugPrint('EnergyChartScreen: Error loading energy data: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _filterData() {
    final now = DateTime.now();

    switch (_selectedPeriod) {
      case '1h':
        _filteredData = _allData.lastHours(1);
        break;
      case '6h':
        _filteredData = _allData.lastHours(6);
        break;
      case '24h':
        _filteredData = _allData.lastHours(24);
        break;
      case '7d':
        _filteredData = _allData.lastDays(7);
        break;
      case '30d':
        _filteredData = _allData.lastDays(30);
        break;
      case 'all':
        _filteredData = List.from(_allData);
        break;
    }

    // Сортуємо за часом
    _filteredData.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    debugPrint(
        'Filtered data: ${_filteredData.length} points for period $_selectedPeriod');
  }

  Future<void> _clearData() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Очистити дані?'),
        content: const Text(
            'Ви впевнені, що хочете видалити всі збережені дані про енергію?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Скасувати'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Очистити'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final energyService = EnergyService();
      await energyService.clearData(widget.device.deviceId);
      await _loadData();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Дані очищено')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Енергія - ${widget.device.name}'),
        backgroundColor: const Color(0xFF3B82F6),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadData,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _clearData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Селектор періоду
                Container(
                  padding: const EdgeInsets.all(16),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _periodOptions.entries.map((entry) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(entry.value),
                            selected: _selectedPeriod == entry.key,
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _selectedPeriod = entry.key;
                                  _filterData();
                                });
                              }
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),

                // Статистика
                if (_filteredData.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _StatCard(
                          title: 'Поточна потужність',
                          value:
                              '${_filteredData.last.powerKw.toStringAsFixed(2)} kW',
                          icon: Icons.flash_on,
                          color: Colors.orange,
                        ),
                        _StatCard(
                          title: 'Загальна енергія',
                          value:
                              '${_filteredData.last.energyKwh.toStringAsFixed(2)} kWh',
                          icon: Icons.battery_charging_full,
                          color: Colors.green,
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 16),

                // Графіки
                Expanded(
                  child: _filteredData.isEmpty
                      ? const Center(
                          child: Text(
                            'Немає даних для відображення',
                            style: TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              // Графік потужності
                              _ChartCard(
                                title: 'Потужність (kW)',
                                child: SizedBox(
                                  height: 200,
                                  child: _buildPowerChart(),
                                ),
                              ),
                              const SizedBox(height: 16),
                              // Графік енергії
                              _ChartCard(
                                title: 'Накопичена енергія (kWh)',
                                child: SizedBox(
                                  height: 200,
                                  child: _buildEnergyChart(),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildPowerChart() {
    final spots = _filteredData.map((data) {
      return FlSpot(
        data.timestamp.millisecondsSinceEpoch.toDouble(),
        data.powerKw,
      );
    }).toList();

    final double minX = spots.isNotEmpty ? spots.first.x : 0.0;
    final double maxX = spots.isNotEmpty ? spots.last.x : 1.0;
    final double maxY = spots.isNotEmpty
        ? spots.map((s) => s.y).reduce((a, b) => a > b ? a : b) * 1.2
        : 5.0;

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: true,
          horizontalInterval: maxY > 5 ? 1 : 0.5,
          verticalInterval: (maxX - minX) / 5,
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: Colors.grey.withOpacity(0.3),
              strokeWidth: 1,
            );
          },
          getDrawingVerticalLine: (value) {
            return FlLine(
              color: Colors.grey.withOpacity(0.3),
              strokeWidth: 1,
            );
          },
        ),
        titlesData: FlTitlesData(
          show: true,
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: (maxX - minX) / 5,
              getTitlesWidget: (value, meta) {
                final date = DateTime.fromMillisecondsSinceEpoch(value.toInt());
                final format = _getDateFormat();
                return SideTitleWidget(
                  axisSide: meta.axisSide,
                  child: Text(
                    format.format(date),
                    style: const TextStyle(fontSize: 10),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: maxY > 5 ? 1 : 0.5,
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                return Text(
                  value.toStringAsFixed(1),
                  style: const TextStyle(fontSize: 12),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(
          show: true,
          border: Border.all(color: Colors.grey.withOpacity(0.5)),
        ),
        minX: minX,
        maxX: maxX,
        minY: 0,
        maxY: maxY,
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            gradient: LinearGradient(
              colors: [
                Colors.orange.withOpacity(0.8),
                Colors.orange,
              ],
            ),
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                colors: [
                  Colors.orange.withOpacity(0.3),
                  Colors.orange.withOpacity(0.1),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ],
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            tooltipBgColor: Colors.blueGrey.withOpacity(0.8),
            getTooltipItems: (List<LineBarSpot> touchedBarSpots) {
              return touchedBarSpots.map((barSpot) {
                final date = DateTime.fromMillisecondsSinceEpoch(
                  barSpot.x.toInt(),
                );
                return LineTooltipItem(
                  '${barSpot.y.toStringAsFixed(2)} kW\n${DateFormat('HH:mm').format(date)}',
                  const TextStyle(color: Colors.white),
                );
              }).toList();
            },
          ),
        ),
      ),
    );
  }

  Widget _buildEnergyChart() {
    final spots = _filteredData.map((data) {
      return FlSpot(
        data.timestamp.millisecondsSinceEpoch.toDouble(),
        data.energyKwh,
      );
    }).toList();

    final double minX = spots.isNotEmpty ? spots.first.x : 0.0;
    final double maxX = spots.isNotEmpty ? spots.last.x : 1.0;
    final double minY = spots.isNotEmpty
        ? spots.map((s) => s.y).reduce((a, b) => a < b ? a : b) * 0.9
        : 0.0;
    final double maxY = spots.isNotEmpty
        ? spots.map((s) => s.y).reduce((a, b) => a > b ? a : b) * 1.1
        : 10.0;

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: true,
          horizontalInterval: (maxY - minY) / 5,
          verticalInterval: (maxX - minX) / 5,
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: Colors.grey.withOpacity(0.3),
              strokeWidth: 1,
            );
          },
          getDrawingVerticalLine: (value) {
            return FlLine(
              color: Colors.grey.withOpacity(0.3),
              strokeWidth: 1,
            );
          },
        ),
        titlesData: FlTitlesData(
          show: true,
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: (maxX - minX) / 5,
              getTitlesWidget: (value, meta) {
                final date = DateTime.fromMillisecondsSinceEpoch(value.toInt());
                final format = _getDateFormat();
                return SideTitleWidget(
                  axisSide: meta.axisSide,
                  child: Text(
                    format.format(date),
                    style: const TextStyle(fontSize: 10),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: (maxY - minY) / 5,
              reservedSize: 50,
              getTitlesWidget: (value, meta) {
                return Text(
                  value.toStringAsFixed(1),
                  style: const TextStyle(fontSize: 12),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(
          show: true,
          border: Border.all(color: Colors.grey.withOpacity(0.5)),
        ),
        minX: minX,
        maxX: maxX,
        minY: minY,
        maxY: maxY,
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            gradient: LinearGradient(
              colors: [
                Colors.green.withOpacity(0.8),
                Colors.green,
              ],
            ),
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                colors: [
                  Colors.green.withOpacity(0.3),
                  Colors.green.withOpacity(0.1),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ],
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            tooltipBgColor: Colors.blueGrey.withOpacity(0.8),
            getTooltipItems: (List<LineBarSpot> touchedBarSpots) {
              return touchedBarSpots.map((barSpot) {
                final date = DateTime.fromMillisecondsSinceEpoch(
                  barSpot.x.toInt(),
                );
                return LineTooltipItem(
                  '${barSpot.y.toStringAsFixed(2)} kWh\n${DateFormat('HH:mm').format(date)}',
                  const TextStyle(color: Colors.white),
                );
              }).toList();
            },
          ),
        ),
      ),
    );
  }

  DateFormat _getDateFormat() {
    switch (_selectedPeriod) {
      case '1h':
      case '6h':
        return DateFormat('HH:mm');
      case '24h':
        return DateFormat('HH:mm');
      case '7d':
        return DateFormat('dd/MM');
      case '30d':
      case 'all':
        return DateFormat('dd/MM');
      default:
        return DateFormat('HH:mm');
    }
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _ChartCard({
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}
