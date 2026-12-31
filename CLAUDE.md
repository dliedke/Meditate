# Meditate: release guide

Garmin Connect IQ watch app. `Meditate/` is the app; `HrvAlgorithms/`, `ScreenPicker/` and `StatusIconFonts/` are barrels it depends on.

## Always compile with UTF-8

Pass `-Dfile.encoding=UTF-8` to Java whenever you call the compiler jar directly. The SDK's own `monkeyc.bat` does this; a bare `java -jar monkeybrains.jar` does not. On Windows, JDK 11 then reads the sources as Cp1252 and corrupts accents, Korean and the icon glyphs.

The build still reports `BUILD SUCCESSFUL` when this happens. Version 9.3.0 was built broken this way, so always run the text check below.

## Adding a watch

1. Find the device ID: the folder name in `%APPDATA%\Garmin\ConnectIQ\Devices`. If it is missing, download it with the Connect IQ SDK Manager.
2. Add `<iq:product id="..."/>` to **all four** `manifest.xml` files (the app and the three barrels), in alphabetical order.
3. Look up `deviceFamily` in the device's `compiler.json`, e.g. `round-466x466`. If `Meditate/resources-<deviceFamily>/` does not exist, create it with a `constants.xml` scaled from the nearest size. Without it the app falls back to the small-screen values in `Meditate/resources/constants.xml`.
4. Check any new screen size in the simulator.

## Changing the version

Update both places:

- `version` on `<iq:application>` in `Meditate/manifest.xml` (not the barrels, and not the `version="3"` on the first element)
- `about_AppVersion` in all five `Meditate/resources*/strings/strings.xml` files (base, deu, kor, por, spa)

These files are UTF-8 with CRLF line endings. Git Bash `sed -i` turns them into LF and makes the whole file show as changed; check `git diff --stat` before committing.

## Building the package

Signing key: `C:\GarminSDK\developer_key`. Never commit it, and never replace it: store updates must be signed with the same key.

From Git Bash:

```bash
cd /c/GarminSDK/Meditate/Meditate
SDK=$(tr -d '\r\n' < "$APPDATA/Garmin/ConnectIQ/current-sdk.cfg")
OUT=C:/path/to/a/temp/folder   # outside the repo
java -Xms1g -Dfile.encoding=UTF-8 -Dapple.awt.UIElement=true \
  -jar "$(cygpath -m "$SDK")/bin/monkeybrains.jar" \
  -o "$OUT/Meditate.iq" -f "monkey.jungle;barrels.jungle" \
  -y C:/GarminSDK/developer_key -e -r -w -l 0 > "$OUT/release.log" 2>&1
```

- `-e` builds the store package for every device, `-r` is a release build, `-l 0` turns type checking off (as the project does).
- It takes about 12 minutes, so run it in the background. Progress is in `release.log` (`N OUT OF M DEVICES BUILT`).
- For a quick test of one watch (about 15 seconds), replace `-e` with `-d <deviceId>` and use a `.prg` output file.

## Checking the package before upload

An `.iq` file is a 7z archive with one `.prg` per hardware part number. Extract it to an empty folder:

```bash
"/c/Program Files/7-Zip/7z.exe" x -y -o"$OUT/extracted" "$OUT/Meditate.iq"
```

Then confirm that:

1. `extracted/manifest.xml` has the new version.
2. No part-number folder (`006-B...`) from the previous release is missing, and the new watches are there.
3. The text survived in every `.prg`. Save this outside the extracted folder and run `python -I check.py "$OUT/extracted"`:

```python
import os, sys

count, bad = 0, []
for path, _, files in os.walk(sys.argv[1]):
    for name in files:
        if name.endswith(".prg"):
            count += 1
            data = open(os.path.join(path, name), "rb").read()
            ok = b"\xef\xbf\xbd" not in data and any(
                text.encode("utf-8") in data for text in ("Meditação", "명상"))
            if not ok:
                bad.append(os.path.basename(path))
print(count, "prg files, corrupted:", bad)
sys.exit(1 if bad or not count else 0)
```

Some regional models contain only Portuguese or only Korean, so the script requires at least one of them.

If it reports a problem, do not upload. Compare with the previous release's package to tell a real fault from a changed string.

Only after all checks pass, copy the file to `Export/Meditate.iq` (ignored by git). Keep a copy of the previous package for comparison.

## Publishing

Publish only when the user asks for it. Claude can do it in the user's Edge with the Claude in Chrome extension; the user does the Garmin login. If the browser tools are missing, ask the user to send a message that starts with `@browser`.

1. Add the new version to the "What's New texts" section below in English, Portuguese and Korean, in the form `9.4.0 - Added support for ...`.
2. Open the [app update page](https://apps.garmin.com/developer/27465b15-5620-46da-a991-e410e822aad1/apps/c5fc5ea5-7d12-4fb9-be9c-701663a39db7/update). Use this link: the dashboard lists two apps called Meditate.
3. Type the version in "App Version".
4. Ask the user to click "Choose file" and select `C:\GarminSDK\Meditate\Export\Meditate.iq`. Claude can't attach it, because the package has about 14 MB and the extension only accepts about 10 MB. Then check in the page that the size and SHA-256 of the selected file match the checked package.
5. Click "Upload and publish" and wait for the validation (less than a minute). The next page must show "Status: Verified", "Signature: Verified" and the new version.
6. In each of the four languages (English, Português (Brasil), Português (Portugal), 한국어), add the new line at the top of "What's New", followed by an empty line.
   - Keep the older entries. The limit is 4000 characters, so when there is little room left, delete a few of the oldest entries at the bottom.
   - Set the whole text at once with JavaScript (native value setter, then an `input` event). When typing, the cursor can jump to the end of the text in the middle of the line.
7. Open each language again to check the text, leave the other fields as they are, and click "Submit".
8. Open the update page again. It must show the new version as "Latest app version". The public app page shows the new text at once, but the version number changes later.

If a published version is broken, raise the version number for the fix so users receive the update.

Commit message: the version and the change, e.g. `9.3.0 - Added support for ...`.

## What's New texts

Newest first. Add the lines for each new version here. The Portuguese text is used for both Brazil and Portugal.

### English

```
9.5.0 - Attempt to improve HRV detection a bit
9.4.0 - Fixed corrupted text and icons from version 9.3.0
9.3.0 - Added support for fēnix® 9, fēnix® 9 Pro, fēnix® 9 Pro Solar and MARQ® (Gen 3)
```

### Português

```
9.5.0 - Tentativa de melhorar um pouco a detecção da VFC (HRV)
9.4.0 - Corrigidos os textos e ícones corrompidos da versão 9.3.0
9.3.0 - Adicionado suporte para fēnix® 9, fēnix® 9 Pro, fēnix® 9 Pro Solar e MARQ® (Gen 3)
```

### 한국어

```
9.5.0 - HRV 감지 소폭 개선 시도
9.4.0 - 9.3.0 버전에서 글자와 아이콘이 깨지던 문제 수정
9.3.0 - fēnix® 9, fēnix® 9 Pro, fēnix® 9 Pro Solar 및 MARQ® (Gen 3) 지원 추가
```
