import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:fitai/services/meal_store.dart';

void main() {
  test('Meal.fromAnalysis reads the food analyzer JSON', () {
    final meal = Meal.fromAnalysis({
      'is_food': true,
      'dish_name': 'Chicken biryani',
      'estimated_calories': 650.4,
      'macros': {'protein_g': 32, 'carbs_g': '80', 'fat_g': 21.5},
      'recommendation': 'Moderate',
      'score_out_of_10': 12,
      'ai_feedback': 'Good protein, but heavy on rice and oil.',
    }, Uint8List(0));

    expect(meal.name, 'Chicken biryani');
    expect(meal.calories, 650);
    expect(meal.protein, 32);
    expect(meal.fat, 21.5);
    expect(meal.score, 10); // clamped to 0..10
    expect(meal.verdict, 'Moderate');
  });

  test('Meal.fromAnalysis survives missing fields', () {
    final meal = Meal.fromAnalysis({}, Uint8List(0));
    expect(meal.name, 'Unknown dish');
    expect(meal.calories, 0);
    expect(meal.verdict, 'Moderate');
  });
}
