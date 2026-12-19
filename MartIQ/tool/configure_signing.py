#!/usr/bin/env python3
"""Prepare the generated Android project for a release build.

Runs in CI after `flutter create . --platforms=android`. It does two things:

1. Ensures android.permission.INTERNET is in the main manifest. Flutter only
   puts it in the debug/profile manifests, so a release build would have no
   network access at all (Supabase login/sync would fail with a DNS error).
2. Configures the stable release keystore from GitHub Actions secrets:
   KEYSTORE_BASE64, KEYSTORE_PASSWORD, KEY_ALIAS, KEY_PASSWORD.
   Without those secrets it keeps the debug signing config.
"""
import base64
import os
import pathlib
import sys

root = pathlib.Path(__file__).resolve().parent.parent
manifest = root / 'android' / 'app' / 'src' / 'main' / 'AndroidManifest.xml'
gradle = root / 'android' / 'app' / 'build.gradle.kts'

# ---- 1. INTERNET permission in the main manifest ----
if manifest.exists():
    src = manifest.read_text()
    marker = '<manifest xmlns:android="http://schemas.android.com/apk/res/android">'
    if marker not in src:
        print('unexpected manifest header', file=sys.stderr)
        sys.exit(1)
    added = []
    for perm in ('android.permission.INTERNET',):
        if perm not in src:
            src = src.replace(marker, marker + '\n    <uses-permission android:name="' + perm + '" />', 1)
            added.append(perm)
    if added:
        manifest.write_text(src)
        print('added permissions: ' + ', '.join(added))
    else:
        print('permissions already present')
else:
    print('main AndroidManifest.xml not found', file=sys.stderr)
    sys.exit(1)

# ---- 2. release signing ----
ks_b64 = os.environ.get('KEYSTORE_BASE64', '')
pw = os.environ.get('KEYSTORE_PASSWORD', '')
alias = os.environ.get('KEY_ALIAS', 'martiq')
key_pw = os.environ.get('KEY_PASSWORD', pw)

if not ks_b64 or not pw:
    print('no signing secrets provided, keeping the debug signing config')
    sys.exit(0)

if not gradle.exists():
    print('android/app/build.gradle.kts not found', file=sys.stderr)
    sys.exit(1)

(root / 'android' / 'app' / 'martiq-release.jks').write_bytes(base64.b64decode(ks_b64))
(root / 'android' / 'key.properties').write_text(
    'storeFile=martiq-release.jks\n'
    'storePassword=%s\n'
    'keyAlias=%s\n'
    'keyPassword=%s\n' % (pw, alias, key_pw)
)

gsrc = gradle.read_text()

if 'keystoreProperties' in gsrc:
    print('signing already configured')
    sys.exit(0)

gsrc = 'import java.io.FileInputStream\nimport java.util.Properties\n\n' + gsrc

loader = '''
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {'''
gsrc = gsrc.replace('\nandroid {', loader, 1)

signing = '''android {
    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
            }
        }
    }
'''
gsrc = gsrc.replace('android {', signing, 1)

old_line = 'signingConfig = signingConfigs.getByName("debug")'
new_line = ('signingConfig = if (keystorePropertiesFile.exists()) '
            'signingConfigs.getByName("release") else signingConfigs.getByName("debug")')
if old_line in gsrc:
    gsrc = gsrc.replace(old_line, new_line, 1)
else:
    print('release signingConfig line not found', file=sys.stderr)

gradle.write_text(gsrc)
print('release signing configured with alias', alias)

# ---- 3. arm64-only APK when the CI build asks for it (MARTIQ_ABI=arm64) ----
# بنستخدمه عشان الملف يفضل صغير وينفع يتبعت في الشات. البناء العادي مش بيتأثر.
if os.environ.get('MARTIQ_ABI', '').strip().lower() == 'arm64':
    gsrc = gradle.read_text()
    if 'abiFilters' not in gsrc and 'release {' in gsrc:
        gsrc = gsrc.replace('release {', 'release {\n            ndk { abiFilters += listOf("arm64-v8a") }', 1)
        gradle.write_text(gsrc)
        print('arm64-only ABI filter applied')
    else:
        print('arm64 ABI filter skipped')
