"""تصغير APK: arm64 بس، R8 full mode، تقليص الموارد، ولغتين (ar/en).

بيتطبّق على مشروع أندرويد اللي Flutter بيولّده وقت البناء، مش على الكود المصدري.
"""
import io
import os
import re
import sys

CANDIDATES = [
    "android/app/build.gradle.kts",
    "android/app/build.gradle",
]


def patch(path):
    s = io.open(path, encoding="utf-8").read()
    kts = path.endswith(".kts")

    # 1) arm64-v8a بس: مكتبة الباركود بتيجي بملفات نظام لكل المعماريات
    if "abiFilters" not in s:
        if kts:
            s = s.replace("defaultConfig {", 'defaultConfig {\n        ndk { abiFilters += listOf("arm64-v8a") }', 1)
        else:
            s = s.replace("defaultConfig {", "defaultConfig {\n        ndk { abiFilters 'arm64-v8a' }", 1)

    # 2) R8 + تقليص الموارد على نسخة الإصدار
    rel = re.search(r"release \{", s)
    if rel and "isMinifyEnabled" not in s and "minifyEnabled" not in s:
        if kts:
            inject = ('release {\n'
                      '            isMinifyEnabled = true\n'
                      '            isShrinkResources = true\n'
                      '            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")')
        else:
            inject = ('release {\n'
                      '            minifyEnabled true\n'
                      '            shrinkResources true\n'
                      '            proguardFiles getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro"')
        s = s[:rel.start()] + inject + s[rel.start() + len("release {"):]

    # 2b) AGP 9 مابيطبّقش abiFilters على مكتبات الـAAR الجاهزة، فبنشيل باقي المعماريات وقت التغليف
    if "jniLibs" not in s:
        if kts:
            pkg = ('    packaging {\n'
                   '        jniLibs { excludes += listOf("lib/x86_64/**", "lib/armeabi-v7a/**") }\n'
                   '    }\n')
        else:
            pkg = ('    packagingOptions {\n'
                   '        jniLibs { excludes += ["lib/x86_64/**", "lib/armeabi-v7a/**"] }\n'
                   '    }\n')
        i = s.find("android {")
        if i >= 0:
            j = s.find("\n", i) + 1
            s = s[:j] + pkg + s[j:]

    # 3) لغات الواجهة: عربي وإنجليزي بس
    if "localeFilters" not in s and "resourceConfigurations" not in s:
        if kts:
            s = s.replace("android {", 'android {\n    androidResources { localeFilters += listOf("ar", "en") }', 1)
        else:
            s = s.replace("android {", 'android {\n    defaultConfig { resourceConfigurations += ["ar", "en"] }', 1)

    io.open(path, "w", encoding="utf-8").write(s)
    return s


PROGUARD = """# MartIQ: قواعد R8 — إبقاء Flutter والبلجنز اللي بتشتغل بالـreflection
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class dev.steenbakker.mobile_scanner.** { *; }
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
-keep class net.sqlcipher.** { *; }
-dontwarn net.sqlcipher.**
-keepattributes Signature,*Annotation*,EnclosingMethod,InnerClasses
-dontwarn io.flutter.embedding.**
-dontwarn com.google.mlkit.**
"""


def ensure_proguard(gradle_path):
    """R8 بيرفض البناء لو ملف القواعد مش موجود، و`flutter create` مابيعملوش."""
    target = os.path.join(os.path.dirname(gradle_path), "proguard-rules.pro")
    if not os.path.exists(target):
        io.open(target, "w", encoding="utf-8").write(PROGUARD)
        print("--- wrote", target)
    return target


def main():
    for path in CANDIDATES:
        if os.path.exists(path):
            ensure_proguard(path)
            out = patch(path)
            sys.stdout.write(out)
            print("\n--- patched:", path)
            ok = all(k in out for k in ("abiFilters", "MinifyEnabled", "localeFilters", "jniLibs"))
            print("--- checks:", ok)
            return 0 if ok else 1
    print("no android build file found")
    return 1


if __name__ == "__main__":
    sys.exit(main())
