"""Export the game, build its signed Xcode target, install, and launch on a paired iPhone."""
import argparse, os, shutil, subprocess, plistlib
from pathlib import Path
root=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('device',help='Paired device name or identifier from xcrun devicectl list devices')
parser.add_argument('--team',help='Override the team in the export preset')
parser.add_argument('--existing-export',action='store_true',help='Use current builds/ios Xcode project')
parser.add_argument('--install-only',action='store_true',help='Install without bringing the game to the foreground')
args=parser.parse_args()
def run(*cmd):subprocess.run([str(x) for x in cmd],check=True,cwd=root)
out=root/'builds/ios'
out.mkdir(parents=True,exist_ok=True)
(root/'builds/.gdignore').touch()
if not args.existing_export:
    godot=os.getenv('GODOT_BIN') or shutil.which('godot') or root.parent/'.tools/Godot.app/Contents/MacOS/Godot'
    run(godot,'--headless','--editor','--import','--quit')
    run(godot,'--headless','--export-debug','iOS',out/'YuanYuan.zip')
    path=out/'YuanYuan/YuanYuan-Info.plist'
    plist=plistlib.loads(path.read_bytes())
    for key in ['NSMicrophoneUsageDescription','NSCameraUsageDescription','NSPhotoLibraryUsageDescription']:
        if not plist.get(key):plist.pop(key,None)
    for key in ['UISupportedInterfaceOrientations','UISupportedInterfaceOrientations~ipad']:
        plist[key]=['UIInterfaceOrientationLandscapeLeft','UIInterfaceOrientationLandscapeRight']
    path.write_bytes(plistlib.dumps(plist,sort_keys=False))
derived=root/'builds/DeviceBuild'
run('xcodebuild','-project',out/'YuanYuan.xcodeproj','-scheme','YuanYuan','-configuration','Debug','-sdk','iphoneos','-destination','generic/platform=iOS','-derivedDataPath',derived,'-allowProvisioningUpdates',*(['DEVELOPMENT_TEAM='+args.team] if args.team else []),'build')
run('xcrun','devicectl','device','install','app','--device',args.device,derived/'Build/Products/Debug-iphoneos/YuanYuan.app')
if not args.install_only: run('xcrun','devicectl','device','process','launch','--terminate-existing','--device',args.device,'org.abai.yuanyuan')
