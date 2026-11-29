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

    for s_candidate in ["android/settings.gradle", "android/settings.gradle.kts"]:
        sp = Path(s_candidate)
        if sp.exists():
            sg = sp.read_text(encoding="utf-8")
            sg = re.sub(
                r'(org\.jetbrains\.kotlin\.android["\']?\s*(?:\)\s*)?version\s*["\'])[^"\']+(["\'])',
                r"\g<1>2.1.0\g<2>",
                sg,
            )
            sp.write_text(sg, encoding="utf-8")

    for b_candidate in ["android/build.gradle", "android/build.gradle.kts"]:
        bp = Path(b_candidate)
        if bp.exists():
            bg = bp.read_text(encoding="utf-8")
            bg = re.sub(
                r'(kotlin_version\s*=\s*["\'])[^"\']+(["\'])',
                r"\g<1>2.1.0\g<2>",
                bg,
            )
            if b_candidate.endswith(".gradle") and "subproject.name == 'speech_to_text'" not in bg:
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
                bg = bg + "\n".join(gradle_lines)
            bp.write_text(bg, encoding="utf-8")

    gp = Path("android/gradle.properties")
    if gp.exists():
        gprop = gp.read_text(encoding="utf-8")
        if "kotlin.version=" in gprop:
            gprop = re.sub(r"kotlin\.version=[^\r\n]+", "kotlin.version=2.1.0", gprop)
        else:
            gprop = gprop + "\nkotlin.version=2.1.0\n"
        gp.write_text(gprop, encoding="utf-8")


if __name__ == "__main__":
    main()
