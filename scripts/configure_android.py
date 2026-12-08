import shutil
from pathlib import Path

manifest_path = Path("android/app/src/main/AndroidManifest.xml")
content = manifest_path.read_text(encoding="utf-8")

content = content.replace(
    'android:label="metro_student_app"',
    'android:label="مكتبة مترو"',
)

if "android.permission.INTERNET" not in content:
    content = content.replace(
        "<application",
        '    <uses-permission android:name="android.permission.INTERNET"/>\n    <application',
        1,
    )

if "<queries>" not in content:
    queries_block = (
        "    <queries>\n"
        "        <intent>\n"
        '            <action android:name="android.intent.action.VIEW" />\n'
        '            <data android:scheme="https" />\n'
        "        </intent>\n"
        "    </queries>\n"
        "</manifest>"
    )
    content = content.replace("</manifest>", queries_block)

manifest_path.write_text(content, encoding="utf-8")
print("Updated AndroidManifest.xml successfully.")

icons_src_root = Path("assets/android_icons")
res_root = Path("android/app/src/main/res")
if icons_src_root.exists():
    for mipmap_dir in icons_src_root.iterdir():
        if mipmap_dir.is_dir():
            dest_dir = res_root / mipmap_dir.name
            dest_dir.mkdir(parents=True, exist_ok=True)
            for icon_file in mipmap_dir.glob("*.png"):
                shutil.copy2(icon_file, dest_dir / icon_file.name)
    print("Copied Metro launcher icons successfully.")
