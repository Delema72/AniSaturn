"""Render native reusable Liquid Glass views in an isolated simulator app."""
import json, os, pathlib, plistlib, subprocess, time

root=pathlib.Path.cwd()
out=root/"GlassSmoke.app"
out.mkdir(exist_ok=True)
def cmd(*args,timeout=60):
    return subprocess.check_output(args,stderr=subprocess.STDOUT,timeout=timeout,text=True)
try:
    devices=json.loads(cmd("xcrun","simctl","list","devices","available","-j"))["devices"]
    phones=[(runtime,d) for runtime,ls in devices.items() for d in ls if "iOS-26" in runtime and "iPhone" in d["name"] and d["isAvailable"]]
    if not phones: raise RuntimeError("No iOS 26 simulator")
    runtime,device=next(((r,d) for r,d in phones if "Pro Max" in d["name"]),phones[0])
    udid=device["udid"]
    sdk=cmd("xcrun","--sdk","iphonesimulator","--show-sdk-path").strip()
    cmd("xcrun","--sdk","iphonesimulator","clang++","-target","arm64-apple-ios26.0-simulator","-isysroot",sdk,"-fobjc-arc","-std=c++20","-Isrc/Misc","tests/AniGlassSmoke.mm","src/Misc/AniDesign.mm","src/Misc/AppColor.mm","-framework","UIKit","-framework","Foundation","-framework","QuartzCore","-framework","CoreGraphics","-o",str(out/"GlassSmoke"))
    plist={"CFBundleIdentifier":"com.anidelux.glass-smoke","CFBundleExecutable":"GlassSmoke","CFBundleName":"GlassSmoke","CFBundlePackageType":"APPL","CFBundleVersion":"1","CFBundleShortVersionString":"1.0","MinimumOSVersion":"26.0","UIDeviceFamily":[1],"UILaunchScreen":{}}
    (out/"Info.plist").write_bytes(plistlib.dumps(plist))
    cmd("codesign","--force","--sign","-",str(out))
    if device["state"]!="Booted":
        cmd("xcrun","simctl","boot",udid)
    cmd("xcrun","simctl","bootstatus",udid,"-b",timeout=130)
    cmd("xcrun","simctl","install",udid,str(out))
    cmd("xcrun","simctl","launch",udid,plist["CFBundleIdentifier"])
    time.sleep(3)
    print(cmd("xcrun","simctl","io",udid,"screenshot",str(root/"GlassSmoke.png")))
except Exception as e:
    print("Optional native glass visual check unavailable:",e)
    print(getattr(e,"output",""))
