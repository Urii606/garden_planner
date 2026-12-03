import 'package:flutter/material.dart';

import '../garden_dates.dart';
import '../garden_validators.dart';

class GardenDateField extends StatelessWidget {
  const GardenDateField({
    super.key,
    required this.controller,
    required this.label,
    this.requiredDate = false,
  });
  final TextEditingController controller;
  final String label;
  final bool requiredDate;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      keyboardType: TextInputType.datetime,
      validator: (value) =>
          GardenValidators.date(value, required: requiredDate),
      decoration: InputDecoration(
        labelText: label,
        hintText: 'ДД.ММ.РРРР',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        suffixIcon: IconButton(
          tooltip: 'Обрати дату',
          icon: const Icon(Icons.calendar_today),
          onPressed: () async {
            final current =
                GardenDates.parse(controller.text) ?? DateTime.now();
            final selected = await showDatePicker(
              context: context,
              initialDate: current,
              firstDate: DateTime(1900),
              lastDate: DateTime(2100, 12, 31),
              helpText: label,
              cancelText: 'Скасувати',
              confirmText: 'Обрати',
            );
            if (selected != null && context.mounted) {
              controller.text = GardenDates.display(
                GardenDates.encode(selected),
              );
            }
          },
        ),
      ),
    ),
  );
}
