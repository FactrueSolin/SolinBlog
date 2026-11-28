#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
PYTHON_BIN="${PYTHON:-}"

log() {
    printf '[screenshots] %s\n' "$*"
}

fail() {
    printf '[screenshots][FAIL] %s\n' "$*" >&2
    exit 1
}

detect_python() {
    if [[ -n "${PYTHON_BIN}" ]]; then
        command -v "${PYTHON_BIN}" >/dev/null 2>&1 || fail "missing required command: ${PYTHON_BIN}"
    elif command -v python >/dev/null 2>&1; then
        PYTHON_BIN="python"
    elif command -v python3 >/dev/null 2>&1; then
        PYTHON_BIN="python3"
    elif command -v python.exe >/dev/null 2>&1; then
        PYTHON_BIN="python.exe"
    else
        fail "missing required command: python"
    fi
}

detect_python
cd "${ROOT_DIR}"
log "generating header/footer style screenshots into assets/screenshots/"

"${PYTHON_BIN}" - "${ROOT_DIR}" <<'PY'
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

root = pathlib.Path(sys.argv[1])
front = root / "front"
out_dir = root / "assets" / "screenshots"


def find_browser():
    override = os.environ.get("SOLINBLOG_BROWSER")
    if override:
        return override
    for name in (
        "google-chrome",
        "google-chrome-stable",
        "chrome",
        "chromium",
        "chromium-browser",
        "msedge",
        "microsoft-edge",
    ):
        found = shutil.which(name)
        if found:
            return found
    candidates = []
    for env in ("PROGRAMFILES", "PROGRAMFILES(X86)", "LOCALAPPDATA"):
        base = os.environ.get(env)
        if base:
            candidates.append(pathlib.Path(base) / "Google/Chrome/Application/chrome.exe")
            candidates.append(pathlib.Path(base) / "Microsoft/Edge/Application/msedge.exe")
    candidates.append(pathlib.Path("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"))
    candidates.append(pathlib.Path("/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge"))
    for candidate in candidates:
        if candidate.is_file():
            return str(candidate)
    sys.exit("[screenshots][FAIL] no Chrome/Edge found; set SOLINBLOG_BROWSER to a browser executable")


browser = find_browser()
print(f"[screenshots] browser: {browser}")

header_html = (front / "header.html").read_text(encoding="utf-8")
footer_html = (front / "footer.html").read_text(encoding="utf-8")

# header.html 自带完整的 :root 变量与 data-theme 明暗规则；
# footer.html 依赖宿主页面的变量，因此复用 header 的 <style> 作为预览页基础。
style_match = re.search(r"<style>.*?</style>", header_html, re.DOTALL)
if not style_match:
    sys.exit("[screenshots][FAIL] front/header.html has no <style> block to reuse")
base_style = style_match.group(0)

BODY_STYLE = (
    "<style>body { margin: 0; min-height: 100vh; background: var(--bg); "
    "color: var(--text); font-family: var(--font-stack); }</style>"
)


def preview_html(body, theme, extra_head=""):
    return (
        f'<!doctype html><html lang="zh-CN" data-theme="{theme}">'
        f'<head><meta charset="utf-8">{extra_head}{BODY_STYLE}</head>'
        f"<body>{body}</body></html>"
    )


# header 自带主题切换脚本会读 localStorage 并可能移除 data-theme；
# 先预置 localStorage（图标正确），再在末尾强制 data-theme（主题确定）。
def header_body(theme):
    seed = f'<script>try {{ localStorage.setItem("theme", "{theme}"); }} catch (e) {{}}</script>'
    force = f'<script>document.documentElement.setAttribute("data-theme", "{theme}");</script>'
    return seed + header_html + force


shots = [
    ("header", "light", 1280, 220, preview_html(header_body("light"), "light")),
    ("header", "dark", 1280, 220, preview_html(header_body("dark"), "dark")),
    ("footer", "light", 1280, 180, preview_html(footer_html, "light", base_style)),
    ("footer", "dark", 1280, 180, preview_html(footer_html, "dark", base_style)),
]

out_dir.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory(prefix="solinblog-screenshots-") as tmp:
    tmp_path = pathlib.Path(tmp)
    profile = tmp_path / "profile"
    for name, theme, width, height, html in shots:
        preview = tmp_path / f"{name}-{theme}.html"
        preview.write_text(html, encoding="utf-8")
        out = out_dir / f"{name}-{theme}.png"
        cmd = [
            browser,
            "--headless=new",
            "--disable-gpu",
            "--hide-scrollbars",
            "--no-first-run",
            "--no-default-browser-check",
            f"--user-data-dir={profile}",
            "--force-device-scale-factor=2",
            f"--window-size={width},{height}",
            "--virtual-time-budget=8000",
            f"--screenshot={out}",
            preview.as_uri(),
        ]
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
        if result.returncode != 0 or not out.is_file() or out.stat().st_size == 0:
            sys.stderr.write(result.stdout)
            sys.stderr.write(result.stderr)
            sys.exit(f"[screenshots][FAIL] {name}-{theme}: browser screenshot failed")
        print(f"[screenshots][PASS] {out.relative_to(root)}")

print("[screenshots] done: 4 screenshots in assets/screenshots/")
PY
