# Flutter
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }
-dontwarn io.flutter.embedding.**

# Kotlin
-keep class kotlin.** { *; }
-keep class kotlinx.** { *; }

# SQLite (sqflite)
-keep class com.tekartik.sqflite.** { *; }

# Bluetooth thermal printer
-keep class com.example.print_bluetooth_thermal.** { *; }

# Mobile scanner
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.mlkit.**

# PDF / Printing
-keep class net.nfet.flutter.printing.** { *; }

# Permission handler
-keep class com.baseflow.permissionhandler.** { *; }

# Image picker
-keep class io.flutter.plugins.imagepicker.** { *; }

# File picker
-keep class com.mr.flutter.plugin.filepicker.** { *; }

# Suppress warnings for missing classes (typical in Android release builds)
-dontwarn org.codehaus.mojo.animal_sniffer.IgnoreJRERequirement
-dontwarn javax.annotation.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**

# Keep model classes (kalau pakai serialization manual)
-keep class com.marchdev.kasirbymarchdev.** { *; }
