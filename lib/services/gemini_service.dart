import 'dart:convert';
import 'dart:typed_data';
import 'package:google_generative_ai/google_generative_ai.dart';

class GeminiService {
  // Paste your Gemini API key from Google AI Studio here
  static const String _apiKey = String.fromEnvironment('GEMINI_API_KEY');

  final GenerativeModel _model;

  GeminiService()
      : _model = GenerativeModel(
    model: 'gemini-3.8-flash',
    apiKey: _apiKey,
    systemInstruction: Content.system(
      'You are an expert nutritionist and visual food analyst for the Fitai app. '
          'Analyze the provided food image and return a strictly valid JSON object matching this schema: '
          '{"dish_name": "string", "estimated_calories": number, "macros": {"protein_g": number, "carbs_g": number, "fat_g": number}, '
          '"recommendation": "Consume" | "Avoid" | "Moderate", "score_out_of_10": number, "ai_feedback": "string (1-2 sentences on health impact)"}',
    ),
    generationConfig: GenerationConfig(
      responseMimeType: 'application/json',
    ),
  );

  Future<Map<String, dynamic>> analyzeMeal(Uint8List imageBytes) async {
    final prompt = TextPart('Analyze this food image.');
    final imagePart = DataPart('image/jpeg', imageBytes);

    final response = await _model.generateContent([
      Content.multi([prompt, imagePart])
    ]);

    if (response.text != null && response.text!.isNotEmpty) {
      return jsonDecode(response.text!) as Map<String, dynamic>;
    }
    throw Exception('Failed to parse AI response');
  }
}