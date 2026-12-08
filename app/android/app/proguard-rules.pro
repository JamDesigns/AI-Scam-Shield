# The Flutter ML Kit plugin references these optional compileOnly recognizers.
# ScanPage explicitly selects TextRecognitionScript.latin; these models are not bundled.
# Keep this list narrow: do not suppress missing-class diagnostics globally.
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions

# JavaMail loads its IMAPS provider by its resource-declared class name.
# Preserve only that TLS store and the constructor used by Session.getStore.
-keep class com.sun.mail.imap.IMAPSSLStore {
    public <init>(javax.mail.Session, javax.mail.URLName);
}
