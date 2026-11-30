"""Prepares the android/ folder created by `flutter create` for SheSafe.

Run once from the project folder:   python tool/patch_android.py
(Windows: py tool/patch_android.py)

It adds the permissions (location, notifications, foreground service),
sets minSdk to 23 (needed by Firebase) and names the app "SheSafe".
Safe to run several times.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "android/app/src/main/AndroidManifest.xml"

PERMISSIONS = [
    "android.permission.INTERNET",
    "android.permission.ACCESS_FINE_LOCATION",
    "android.permission.ACCESS_COARSE_LOCATION",
    "android.permission.FOREGROUND_SERVICE",
    "android.permission.FOREGROUND_SERVICE_LOCATION",
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.WAKE_LOCK",
    "android.permission.VIBRATE",
]

QUERIES = """    <!-- SheSafe: open the SMS, phone and browser apps -->
    <queries>
        <intent><action android:name="android.intent.action.SENDTO" /><data android:scheme="sms" /></intent>
        <intent><action android:name="android.intent.action.VIEW" /><data android:scheme="sms" /></intent>
        <intent><action android:name="android.intent.action.DIAL" /><data android:scheme="tel" /></intent>
        <intent><action android:name="android.intent.action.VIEW" /><data android:scheme="tel" /></intent>
        <intent><action android:name="android.intent.action.VIEW" /><data android:scheme="https" /></intent>
    </queries>
"""


def fail(msg):
    print("ERREUR :", msg)
    sys.exit(1)


def patch_manifest():
    if not MANIFEST.exists():
        fail("android/ introuvable. Lancez d'abord : flutter create . --org tn.supcom --platforms android")
    text = MANIFEST.read_text(encoding="utf-8")
    lines = [
        f'    <uses-permission android:name="{p}" />\n'
        for p in PERMISSIONS
        if f'android:name="{p}"' not in text
    ]
    if lines:
        text = text.replace("<application", "".join(lines) + "    <application", 1)
    if "SheSafe: open the SMS" not in text:
        text = text.replace("</manifest>", QUERIES + "</manifest>", 1)
    text = re.sub(r'android:label="[^"]*"', 'android:label="SheSafe"', text, count=1)
    MANIFEST.write_text(text, encoding="utf-8")
    print("OK  AndroidManifest.xml")


def patch_gradle():
    for name in ("build.gradle.kts", "build.gradle"):
        path = ROOT / "android/app" / name
        if not path.exists():
            continue
        text = path.read_text(encoding="utf-8")
        new = re.sub(r"minSdk\s*=\s*[\w.]+", "minSdk = 23", text)
        new = re.sub(r"minSdkVersion\s+[\w.]+", "minSdkVersion 23", new)
        path.write_text(new, encoding="utf-8")
        print(f"OK  android/app/{name} (minSdk 23)")
        return
    fail("android/app/build.gradle(.kts) introuvable")


def remove_template_test():
    test = ROOT / "test/widget_test.dart"
    if test.exists() and "MyApp" in test.read_text(encoding="utf-8"):
        test.unlink()
        print("OK  test/widget_test.dart (exemple de Flutter) supprimé")


if __name__ == "__main__":
    patch_manifest()
    patch_gradle()
    remove_template_test()
    print("Terminé. Étape suivante : flutterfire configure")
