"""Rebuild delivered artifacts from the current source, keeping bounded logs."""
from pathlib import Path
import subprocess, re, json, time, plistlib, sys, shutil, os

root = Path(__file__).resolve().parents[1]
engine = os.getenv("GODOT_BIN") or shutil.which("godot") or root.parent / ".tools/Godot.app/Contents/MacOS/Godot"
for platform in ["macos","ios"]: (root/"builds"/platform).mkdir(parents=True,exist_ok=True)
(root/"builds/.gdignore").touch()
logs = root / "docs/build_logs"
logs.mkdir(parents=True, exist_ok=True)
results = []

def run(name, args, timeout=300):
    print("RUN", name, flush=True)
    start = time.monotonic()
    result = subprocess.run([str(x) for x in args], cwd=root, capture_output=True, text=True, timeout=timeout)
    output = result.stdout + result.stderr
    (logs / (name + ".log")).write_text(output)
    bad = result.returncode != 0 or re.search(r"(?:^|\n)(?:SCRIPT ERROR:|ERROR:)", output)
    results.append({"check":name,"passed":not bool(bad),"seconds":round(time.monotonic()-start,2)})
    (root / "docs/validation.json").write_text(json.dumps(results, indent=2))
    if bad:
        print(output[-12000:], flush=True)
        raise SystemExit(name + " failed; see docs/build_logs")
    print("PASS", name, flush=True)

if "--exports-only" not in sys.argv:
    run("import", [engine,"--headless","--path",root,"--editor","--import","--quit"])
    run("state", [engine,"--headless","--path",root,"--script","res://tests/test_state.gd"])
    run("appearance", [engine,"--headless","--path",root,"--script","res://tests/test_appearance.gd"])
    run("guest_portraits",[engine,"--path",root,"--script","res://tests/guest_portraits.gd"])
    run("gameplay", [engine,"--path",root,"--resolution","1600x900","--script","res://tests/gameplay_smoke.gd"])
    run("visual", [engine,"--path",root,"--resolution","1600x900","--script","res://tests/visual_smoke.gd"])
    run("hero_profile", [engine,"--path",root,"--script","res://tests/hero_profile.gd"])
    run("beauty", [engine,"--path",root,"--resolution","1600x900","--script","res://tests/beauty.gd"])
else:
    record = root / "docs/validation.json"
    results = [r for r in json.loads(record.read_text()) if r["check"] in ["import","state","appearance","guest_portraits","gameplay","visual","hero_profile","beauty"]]
run("macos_export", [engine,"--headless","--path",root,"--export-release","macOS",root/"builds/macos/YuanYuan.app"])
run("macos_adhoc_sign", ["codesign","--force","--deep","--sign","-",root/"builds/macos/YuanYuan.app"])
run("macos_signature_verify", ["codesign","--verify","--deep","--strict",root/"builds/macos/YuanYuan.app"])
run("ios_export", [engine,"--headless","--path",root,"--export-debug","iOS",root/"builds/ios/YuanYuan.zip"])
# These features are unused; omit empty template permission descriptions.
info_path = root/"builds/ios/YuanYuan/YuanYuan-Info.plist"
info = plistlib.loads(info_path.read_bytes())
for key in ["NSMicrophoneUsageDescription","NSPhotoLibraryUsageDescription","NSCameraUsageDescription"]:
    if not info.get(key): info.pop(key, None)
for key in ["UISupportedInterfaceOrientations","UISupportedInterfaceOrientations~ipad"]:
    info[key] = ["UIInterfaceOrientationLandscapeLeft","UIInterfaceOrientationLandscapeRight"]
info_path.write_bytes(plistlib.dumps(info, sort_keys=False))
run("ios_xcode_build", ["xcodebuild","-project",root/"builds/ios/YuanYuan.xcodeproj","-scheme","YuanYuan","-configuration","Debug","-sdk","iphoneos","-destination","generic/platform=iOS","-derivedDataPath",root/"builds/DerivedData","CODE_SIGNING_ALLOWED=NO","build"], timeout=600)
print("ALL BUILDS AND CHECKS PASSED", flush=True)
