import 'dart:typed_data';
import 'gemini_client.dart';

/// Thrown when the photo does not show food or a drink.
class NotFoodException implements Exception {
  NotFoodException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Sends one food photo to Gemini and returns the nutrition analysis as JSON.
/// GeminiClient tries the fastest model first, then backup models if one is busy.
class GeminiService {
  static const _prompt = '''
You are an expert nutritionist and visual food analyst for the Fitai app.
Analyse the food or drink in the photo and reply with ONLY valid JSON in exactly this shape (no markdown, no extra text):
{
  "is_food": true,
  "not_food_reason": "",
  "dish_name": "string",
  "estimated_calories": 0,
  "macros": {"protein_g": 0, "carbs_g": 0, "fat_g": 0},
  "recommendation": "Consume",
  "score_out_of_10": 0,
  "ai_feedback": "1-2 sentences on health impact"
}

Rules:
- If the photo does not clearly show food or a drink, set "is_food" to false, explain briefly in "not_food_reason", and set all numbers to 0.
- Estimate for the whole portion visible in the photo. If several dishes are shown, add them up and name the meal.
- "recommendation" is exactly one of: Consume, Moderate, Avoid.
- "score_out_of_10" is a whole number from 0 to 10 (10 is the healthiest).
- Calories and macros are whole numbers. Keep "ai_feedback" under 35 words.
''';

  Future<Map<String, dynamic>> analyzeMeal(Uint8List imageBytes) async {
    final result = await GeminiClient.json(
      [
        {'text': _prompt},
        GeminiClient.imagePart(imageBytes),
      ],
      maxTokens: 1024,
    );
    if (result['is_food'] == false) {
      final why = (result['not_food_reason'] ?? '').toString().trim();
      throw NotFoodException(why.isNotEmpty
          ? 'No food found. $why'
          : 'No food found in this photo. Please take a photo of your meal.');
    }
    return result;
  }
}
