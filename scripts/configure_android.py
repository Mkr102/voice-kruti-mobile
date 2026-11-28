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
                r"minSdk(?:Version)?\s*(?:=|\s)\s*[^\r\n]+", "minSdk = 21", g
            )
            if "compileSdk" not in g:
                g = re.sub(r"(android\s*\{)", r"\1\n    compileSdk = 36", g, count=1)
            p.write_text(g, encoding="utf-8")

    root_gradle = Path("android/build.gradle")
    if root_gradle.exists():
        rg = root_gradle.read_text(encoding="utf-8")
        gradle_lines = [
            "",
            "subprojects { subproject ->",
            "    if (subproject.name == 'speech_to_text') {",
            "        subproject.afterEvaluate {",
            "            if (!subproject.extensions.extraProperties.has('flutter')) {",
            "                subproject.extensions.add('flutter', [",
            "                    compileSdkVersion: 36,",
            "                    targetSdkVersion: 36,",
            "                    minSdkVersion: 21,",
            "                    ndkVersion: project.hasProperty('ndkVersion') ? project.ndkVersion : '25.1.8937393'",
            "                ])",
            "            }",
            "        }",
            "    }",
            "}",
            "",
        ]
        add_text = "\n".join(gradle_lines)
        if "subproject.name == 'speech_to_text'" not in rg:
            root_gradle.write_text(rg + add_text, encoding="utf-8")


if __name__ == "__main__":
    main()
