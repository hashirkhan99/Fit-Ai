/// Supply GEMINI_API_KEY at build time for local development.
/// Get one for free at https://aistudio.google.com/apikey
const kGeminiApiKey = String.fromEnvironment('GEMINI_API_KEY');

/// Model used by the nutrition chat. Google retires older models, so if you see
/// a "model not found" error, look up the current Flash model name in
/// Google AI Studio and put it here.
const kGeminiChatModel = 'gemini-3.8-flash';

/// Backup models. If the main model is busy ("high demand") or unavailable, the app
/// automatically tries these one by one. Check current names in Google AI Studio.
const kGeminiFallbackModels = ['gemini-3.6-flash', 'gemini-3.5-flash-lite'];

/// Optional: a Google Maps Platform key with "Places API (New)" switched on.
/// With it, Gyms near me shows Google's full gym list (best for Pakistan).
/// Left empty, the app uses free OpenStreetMap data, and Google Maps itself
/// is one tap away.
const kGooglePlacesApiKey = String.fromEnvironment('GOOGLE_PLACES_API_KEY');
