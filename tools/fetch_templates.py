#!/usr/bin/env python3
"""Godot 내보내기 틀(export templates)에서 Windows·Linux 것만 받아 설치한다.

공식 .tpz(약 1.3GB)는 zip 파일이라, HTTP 범위 요청으로 필요한 파일만 읽어 온다(약 0.3GB).
범위 요청이 안 되면 통째로 받는다.

쓰는 법: python3 tools/fetch_templates.py 4.7.2
설치 위치: ~/.local/share/godot/export_templates/<버전>.stable/
"""
import io
import os
import shutil
import sys
import urllib.request
import zipfile

WANTED = (
    "version.txt",
    "windows_release_x86_64.exe",
    "windows_debug_x86_64.exe",
    "linux_release.x86_64",
    "linux_debug.x86_64",
)
UA = {"User-Agent": "godot-template-fetch"}


class HttpFile(io.RawIOBase):
    """범위 요청으로 읽는 원격 파일(앞뒤로 옮겨 다니며 읽을 수 있다)."""

    def __init__(self, url: str):
        req = urllib.request.Request(url, headers={**UA, "Range": "bytes=0-0"})
        with urllib.request.urlopen(req, timeout=60) as r:
            if r.status != 206:
                raise OSError("범위 요청을 받지 않는 서버")
            self.url = r.geturl()
            self.size = int(r.headers["Content-Range"].split("/")[1])
        self.pos = 0

    def readable(self):
        return True

    def seekable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, off, whence=0):
        if whence == 0:
            self.pos = off
        elif whence == 1:
            self.pos += off
        else:
            self.pos = self.size + off
        return self.pos

    def readinto(self, b):
        if self.pos >= self.size:
            return 0
        end = min(self.pos + len(b), self.size) - 1
        for attempt in range(5):
            try:
                req = urllib.request.Request(self.url, headers={**UA, "Range": f"bytes={self.pos}-{end}"})
                with urllib.request.urlopen(req, timeout=120) as r:
                    data = r.read()
                break
            except OSError:
                if attempt == 4:
                    raise
        b[: len(data)] = data
        self.pos += len(data)
        return len(data)


def main() -> int:
    ver = sys.argv[1] if len(sys.argv) > 1 else "4.7.2"
    url = f"https://github.com/godotengine/godot/releases/download/{ver}-stable/Godot_v{ver}-stable_export_templates.tpz"
    dest = os.path.expanduser(f"~/.local/share/godot/export_templates/{ver}.stable")
    if all(os.path.exists(os.path.join(dest, w)) for w in WANTED):
        print("이미 있음:", dest)
        return 0
    os.makedirs(dest, exist_ok=True)
    try:
        src = io.BufferedReader(HttpFile(url), buffer_size=16 << 20)
    except OSError as e:
        print("범위 요청 실패, 통째로 받는다:", e)
        tmp = os.path.join(dest, "templates.tpz")
        with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=600) as r, open(tmp, "wb") as f:
            shutil.copyfileobj(r, f, 16 << 20)
        src = open(tmp, "rb")
    with zipfile.ZipFile(src) as z:
        names = {os.path.basename(n): n for n in z.namelist()}
        for w in WANTED:
            if w not in names:
                print("틀에 없음:", w)
                return 1
            out = os.path.join(dest, w)
            with z.open(names[w]) as fi, open(out, "wb") as fo:
                shutil.copyfileobj(fi, fo, 16 << 20)
            if not w.endswith(".txt"):
                os.chmod(out, 0o755)
            print("받음:", w, os.path.getsize(out) // (1 << 20), "MB")
    tmp = os.path.join(dest, "templates.tpz")
    if os.path.exists(tmp):
        os.remove(tmp)
    print("설치:", dest)
    return 0


if __name__ == "__main__":
    sys.exit(main())
