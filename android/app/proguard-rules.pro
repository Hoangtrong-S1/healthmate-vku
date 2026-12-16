# HealthMate VKU — R8 / ProGuard rules for Google ML Kit Text Recognition (Latin only)
# Suppress missing-class warnings for optional non-Latin ML Kit scripts not bundled in this app.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
