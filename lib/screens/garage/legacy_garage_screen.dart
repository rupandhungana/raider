import 'package:flutter/material.dart';

import '../../data/repositories/legacy_garage_repository.dart';
import '../../domain/logic/garage_logic.dart';
import '../../domain/models/garage_models.dart';

class LegacyGarageScreen extends StatefulWidget {
  const LegacyGarageScreen({super.key, required this.repository});
  final LegacyGarageRepository repository;

  @override
  State<LegacyGarageScreen> createState() => _LegacyGarageScreenState();
}

class _LegacyGarageScreenState extends State<LegacyGarageScreen> {
  final _odometerController = TextEditingController();

  @override
  void dispose() {
    _odometerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repository;
    final economy = calculateFuelEconomy(repo.fillUps);
    final achievements = evaluateAchievements(
      rideCount: 12,
      distanceKm: 640,
      highestAverageKmh: 48,
      claimedCellCount: 34,
      fuelFillUpCount: repo.fillUps.length,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Garage')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addFillUp,
        icon: const Icon(Icons.local_gas_station),
        label: const Text('Add fill-up'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Odometer offset',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _odometerController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      suffixText: 'km',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () => repo.setOdometerOffset(
                      double.tryParse(_odometerController.text) ?? 0,
                    ),
                    child: const Text('Save offset'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.eco_outlined),
              title: const Text('Fuel economy'),
              trailing: Text(
                economy == 0 ? '—' : '${economy.toStringAsFixed(1)} km/L',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Fuel log',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          if (repo.fillUps.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('No fill-ups logged')),
            )
          else
            ...repo.fillUps.map(
              (fillUp) => Card(
                child: ListTile(
                  title: Text(
                    '${fillUp.litres.toStringAsFixed(1)} L · ${fillUp.odometerKm.toStringAsFixed(0)} km',
                  ),
                  subtitle: Text(
                    '${fillUp.at.toLocal()}${fillUp.partial ? ' · partial fill' : ''}',
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete fill-up',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () =>
                        setState(() => repo.removeFillUp(fillUp.id)),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          const Text(
            'Service reminders',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          ...repo.reminders.map(
            (reminder) => Card(
              child: ListTile(
                title: Text(reminder.title),
                subtitle: Text(
                  '${reminder.remainingKm.toStringAsFixed(0)} km remaining',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.check_circle_outline),
                  onPressed: () => setState(
                    () => repo.completeReminder(
                      reminder.id,
                      reminder.completedAtKm + reminder.remainingKm,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Achievements',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: achievements
                .map(
                  (achievement) => Chip(
                    avatar: Icon(
                      achievement.unlocked
                          ? Icons.emoji_events
                          : Icons.lock_outline,
                      size: 18,
                    ),
                    label: Text(achievement.title),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  void _addFillUp() {
    final litres = TextEditingController();
    final odometer = TextEditingController();
    var partial = false;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add fuel fill-up'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: litres,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Litres'),
              ),
              TextField(
                controller: odometer,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Odometer km'),
              ),
              CheckboxListTile(
                value: partial,
                onChanged: (value) =>
                    setDialogState(() => partial = value ?? false),
                title: const Text('Partial fill'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final amount = double.tryParse(litres.text);
                final km = double.tryParse(odometer.text);
                if (amount == null || km == null) return;
                setState(
                  () => widget.repository.addFillUp(
                    FuelFillUp(
                      id: '${DateTime.now().microsecondsSinceEpoch}',
                      at: DateTime.now(),
                      odometerKm: km,
                      litres: amount,
                      partial: partial,
                    ),
                  ),
                );
                Navigator.pop(dialogContext);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
