# MartIQ: قواعد R8 — إبقاء Flutter والبلجنز اللي بتشتغل بالـreflection
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class dev.steenbakker.mobile_scanner.** { *; }
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
-keepattributes Signature,*Annotation*,EnclosingMethod,InnerClasses
-dontwarn io.flutter.embedding.**
-dontwarn com.google.mlkit.**
