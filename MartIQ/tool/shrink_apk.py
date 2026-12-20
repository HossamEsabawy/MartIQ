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

    # 3) لغات الواجهة: عربي وإنجليزي بس
    if "localeFilters" not in s and "resourceConfigurations" not in s:
        if kts:
            s = s.replace("android {", 'android {\n    androidResources { localeFilters += listOf("ar", "en") }', 1)
        else:
            s = s.replace("android {", 'android {\n    defaultConfig { resourceConfigurations += ["ar", "en"] }', 1)

    io.open(path, "w", encoding="utf-8").write(s)
    return s


def main():
    for path in CANDIDATES:
        if os.path.exists(path):
            out = patch(path)
            sys.stdout.write(out)
            print("\n--- patched:", path)
            ok = all(k in out for k in ("abiFilters", "MinifyEnabled", "localeFilters"))
            print("--- checks:", ok)
            return 0 if ok else 1
    print("no android build file found")
    return 1


if __name__ == "__main__":
    sys.exit(main())
