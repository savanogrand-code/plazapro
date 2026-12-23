#!/usr/bin/env python3
"""Points the download links and the in-app update at a new, signed release.

  python3 plaza_v2/tool/release_app.py <folder with the signed APKs> "What is new" "Another line"

The folder holds plaza-<version>.apk and plaza-<version>-32bit.apk, the same files that are already
in the public `apps` storage folder. Version and build number come from pubspec.yaml.
Merging the result into main makes every older app ask for this update, so upload the files first.
"""
import hashlib, json, pathlib, re, sys, urllib.request

root = pathlib.Path(__file__).resolve().parents[2]
folder, notes = pathlib.Path(sys.argv[1]), sys.argv[2:]
version, build = re.search(r'^version: (\S+)\+(\d+)$', (root / 'plaza_v2/pubspec.yaml').read_text(), re.M).groups()
assert int(build) < 1000, 'the build number must stay under 1000'
out = root / 'landing/app-version.json'
if out.exists():
    old = json.loads(out.read_text())
    assert int(build) >= old['build'], f"build {build} is older than the released {old['build']}"
store = 'https://api.plazapro.shop/storage/v1/object/public/apps/'
files = {}
for abi, name in {'arm64-v8a': f'plaza-{version}.apk', 'armeabi-v7a': f'plaza-{version}-32bit.apk'}.items():
    data = (folder / name).read_bytes()
    sha = hashlib.sha256(data).hexdigest()
    online = urllib.request.urlopen(urllib.request.Request(store + name, headers={'User-Agent': 'curl/8'})).read()
    assert hashlib.sha256(online).hexdigest() == sha, f'{name} online is not the same file'
    files[abi] = {'name': name, 'size': len(data), 'sha256': sha}
out.write_text(json.dumps({'package': 'shop.plazapro.plaza', 'version': version, 'build': int(build), 'notes': notes, 'files': files}, indent=2, ensure_ascii=False) + '\n')
v = root / 'vercel.json'
text = re.sub(re.escape(store) + r'plaza(-[\d.]+\d)?(-32bit|-arm32)?\.apk', lambda m: f"{store}plaza-{version}{'-32bit' if m[2] else ''}.apk", v.read_text())
json.loads(text)
v.write_text(text)
print(out.read_text())
