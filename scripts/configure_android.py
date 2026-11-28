from pathlib import Path
import re


def main() -> None:
    manifest = Path("android/app/src/main/AndroidManifest.xml")
    if manifest.exists():
        text = manifest.read_text(encoding="utf-8")
        perms = [
            '<uses-permission android:name="android.permission.INTERNET"/>',
            '<uses-permission android:name="android.permission.RECORD_AUDIO"/>',
            '<uses-permission android:name="android.permission.CAMERA"/>',
        ]
        for p in perms:
            if p not in text:
                text = text.replace("<application", p + "\n    <application", 1)
        if "android:usesCleartextTraffic=" not in text:
            text = text.replace(
                "<application", '<application android:usesCleartextTraffic="true"', 1
            )
        manifest.write_text(text, encoding="utf-8")

    for candidate in ["android/app/build.gradle", "android/app/build.gradle.kts"]:
        p = Path(candidate)
        if p.exists():
            g = p.read_text(encoding="utf-8")
            g = re.sub(
                r"compileSdk(?:Version)?\s*(?:=|\s)\s*[^\r\n]+", "compileSdk = 36", g
            )
            g = re.sub(
                r"targetSdk(?:Version)?\s*(?:=|\s)\s*[^\r\n]+", "targetSdk = 36", g
            )
            g = re.sub(
                r"minSdk(?:Version)?\s*(?:=|\s)\s*[^\r\n]+", "minSdk = 23", g
            )
            if re.search(r"ndkVersion\s*(?:=|\s)", g):
                g = re.sub(
                    r"ndkVersion\s*(?:=|\s)\s*[^\r\n]+",
                    'ndkVersion = "27.0.12077973"',
                    g,
                )
            elif "compileSdk" in g:
                g = g.replace(
                    "compileSdk = 36",
                    'compileSdk = 36\n    ndkVersion = "27.0.12077973"',
                    1,
                )
            p.write_text(g, encoding="utf-8")

    settings_gradle = Path("android/settings.gradle")
    if settings_gradle.exists():
        sg = settings_gradle.read_text(encoding="utf-8")
        sg = re.sub(
            r'(id\s+["\']org\.jetbrains\.kotlin\.android["\']\s+version\s+["\'])[^"\']+(["\'])',
            r"\g<1>2.1.0\g<2>",
            sg,
        )
        settings_gradle.write_text(sg, encoding="utf-8")

    root_gradle = Path("android/build.gradle")
    if root_gradle.exists():
        rg = root_gradle.read_text(encoding="utf-8")
        if "ext.kotlin_version" in rg:
            rg = re.sub(
                r'ext\.kotlin_version\s*=\s*["\'][^"\']+["\']',
                'ext.kotlin_version = "2.1.0"',
                rg,
            )
        elif "buildscript {" in rg:
            rg = rg.replace(
                "buildscript {",
                'buildscript {\n    ext.kotlin_version = "2.1.0"',
                1,
            )
        gradle_lines = [
            "",
            "subprojects { subproject ->",
            "    if (subproject.name == 'speech_to_text') {",
            "        subproject.afterEvaluate {",
            "            if (!subproject.extensions.extraProperties.has('flutter')) {",
            "                subproject.extensions.add('flutter', [",
            "                    compileSdkVersion: 36,",
            "                    targetSdkVersion: 36,",
            "                    minSdkVersion: 23,",
            "                    ndkVersion: '27.0.12077973'",
            "                ])",
            "            }",
            "        }",
            "    }",
            "}",
            "",
        ]
        add_text = "\n".join(gradle_lines)
        if "subproject.name == 'speech_to_text'" not in rg:
            rg = rg + add_text
        root_gradle.write_text(rg, encoding="utf-8")


if __name__ == "__main__":
    main()
