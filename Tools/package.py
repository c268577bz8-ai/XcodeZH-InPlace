"""Package only reviewed source files and verify both local archives."""
import hashlib
import zipfile
from pathlib import Path

root=Path(__file__).resolve().parents[1]
dist=root/"Dist"
stem="XcodeZH-InPlace-2.0.2-"
binary=dist/(stem+"macOS.zip")
source=dist/(stem+"source.zip")
paths=["LICENSE",".gitignore","README.md","RELEASE.md","Licenses/Xcode-zh-MIT-LICENSE.txt",
       "Sources/Manager.swift","Sources/Worker.swift","Tools/PathCheck.swift","Tools/path-check.sh","Sources/Patch.swift","Sources/Info.plist",
       "Tools/build.sh","Tools/catalog.py","Tools/Icon.swift","Tools/package.py",
       "Tools/Trial.swift","Tools/trial.sh","INSTALLER.md","Tools/system-installer.sh"]
paths.extend("Translations/"+name+".json" for name in
             ("base","controls","editor","inspector","panels","templates","workflow"))
with zipfile.ZipFile(source,"w",compression=zipfile.ZIP_DEFLATED,compresslevel=9) as z:
    for name in paths:
        f=root/name
        assert f.resolve()==f
        z.write(f,"XcodeZH-InPlace/"+name)
hashes=[]
for f in (binary,source):
    with zipfile.ZipFile(f) as z:
        assert z.testzip() is None
        for name in z.namelist():
            assert not name.startswith("/") and ".." not in name.split("/")
            assert not any(t in name for t in ("Build/","TestXcode.app","TestStorage","__MACOSX/","Xcode.app/"))
            assert b"/Use"+b"rs/" not in z.read(name),name
    print(f.name,f.stat().st_size)
    hashes.append(hashlib.sha256(f.read_bytes()).hexdigest()+"  "+f.name)
(dist/"SHA256SUMS.txt").write_text("\n".join(hashes)+"\n")
(dist/"GitHub-Release.md").write_bytes((root/"RELEASE.md").read_bytes())
