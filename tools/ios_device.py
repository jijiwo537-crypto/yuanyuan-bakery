"""Export the game, build its signed Xcode target, install, and launch on a paired iPhone."""
import argparse, os, shutil, subprocess, plistlib, json, sys, tempfile, time
from pathlib import Path
root=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('device',nargs='?',help='Paired device name or identifier; omit to use the connected iPhone')
parser.add_argument('--team',help='Override the team in the export preset')
parser.add_argument('--existing-export',action='store_true',help='Use current builds/ios Xcode project')
parser.add_argument('--install-only',action='store_true',help='Install without bringing the game to the foreground')
args=parser.parse_args()
def run(*cmd):subprocess.run([str(x) for x in cmd],check=True,cwd=root)
def find_device():
    with tempfile.TemporaryDirectory() as tmp:
        out=Path(tmp)/'devices.json'
        subprocess.run(['xcrun','devicectl','list','devices','--json-output',str(out)],check=True,stdout=subprocess.DEVNULL)
        devices=json.loads(out.read_text()).get('result',{}).get('devices',[])
    found=[]
    for d in devices:
        hw=d.get('hardwareProperties',{}); conn=d.get('connectionProperties',{})
        if hw.get('platform')!='iOS' or hw.get('reality','physical')!='physical':continue
        if conn.get('pairingState')!='paired':continue
        rank=0 if conn.get('tunnelState')=='connected' else 1 if conn.get('transportType')=='wired' else 2
        if conn.get('tunnelState')=='unavailable':rank=3
        found.append((rank,d.get('deviceProperties',{}).get('name','iPhone'),d['identifier']))
    if not found:sys.exit('找不到已配對的 iPhone。請用傳輸線接上、解鎖手機後再試一次。')
    found.sort()
    print(f'使用裝置：{found[0][1]}')
    return found[0][2]
def find_godot():
    candidates=[os.getenv('GODOT_BIN'),shutil.which('godot'),root.parent/'.tools/Godot.app/Contents/MacOS/Godot',
        *sorted(Path('/Applications').glob('Godot*.app/Contents/MacOS/Godot'),reverse=True),
        *sorted(Path.home().glob('Applications/Godot*.app/Contents/MacOS/Godot'),reverse=True)]
    for c in candidates:
        if c and Path(c).exists():return c
    sys.exit('找不到 Godot。請安裝 Godot 4.7.2 到「應用程式」資料夾，或設定 GODOT_BIN。')
if not args.device:args.device=find_device()
out=root/'builds/ios'
out.mkdir(parents=True,exist_ok=True)
(root/'builds/.gdignore').touch()
if not args.existing_export:
    godot=find_godot()
    run(godot,'--headless','--editor','--import','--quit')
    run(godot,'--headless','--export-debug','iOS',out/'YuanYuan.zip')
    path=out/'YuanYuan/YuanYuan-Info.plist'
    plist=plistlib.loads(path.read_bytes())
    for key in ['NSMicrophoneUsageDescription','NSCameraUsageDescription','NSPhotoLibraryUsageDescription']:
        if not plist.get(key):plist.pop(key,None)
    for key in ['UISupportedInterfaceOrientations','UISupportedInterfaceOrientations~ipad']:
        plist[key]=['UIInterfaceOrientationLandscapeLeft','UIInterfaceOrientationLandscapeRight']
    # ProMotion: allow 120 Hz on iPhone 13 Pro and later Pro models.
    plist['CADisableMinimumFrameDurationOnPhone']=True
    path.write_bytes(plistlib.dumps(plist,sort_keys=False))
derived=root/'builds/DeviceBuild'
run('xcodebuild','-project',out/'YuanYuan.xcodeproj','-scheme','YuanYuan','-configuration','Debug','-sdk','iphoneos','-destination','generic/platform=iOS','-derivedDataPath',derived,'-allowProvisioningUpdates',*(['DEVELOPMENT_TEAM='+args.team] if args.team else []),'build')
# Installing needs a trusted, awake connection to the phone. A locked or
# sleeping phone, or one only reachable over Wi-Fi, fails with CoreDevice
# error 4016; wait for the player to unlock it and try again.
def on_device(*cmd):
    for attempt in range(6):
        if subprocess.run([str(x) for x in cmd],cwd=root).returncode == 0: return
        if attempt == 0:
            print('\n⚠️  連不上 iPhone。請：用傳輸線接上 Mac、解鎖手機並停在主畫面；')
            print('   如果手機跳出「要信任這部電腦嗎？」請按「信任」。每 10 秒會自動再試一次…\n')
        time.sleep(10)
    sys.exit('還是連不上 iPhone。請拔掉傳輸線重插、解鎖手機後，再雙擊一次更新（這次會很快，不用重新建置）。')
on_device('xcrun','devicectl','device','install','app','--device',args.device,derived/'Build/Products/Debug-iphoneos/YuanYuan.app')
if not args.install_only: on_device('xcrun','devicectl','device','process','launch','--terminate-existing','--device',args.device,'org.abai.yuanyuan')
