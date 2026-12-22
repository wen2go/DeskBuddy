"""Build a per-user MSI from the tested Windows Release output with wixl and msitools."""
import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile
import uuid
from xml.etree import ElementTree

root = Path(__file__).resolve().parents[1]
windows = root / "Windows"
version = ElementTree.parse(windows / "DeskBuddy.csproj").findtext("./PropertyGroup/Version")
# Rebuilding a version must not create a second entry in Installed Apps.
product = uuid.uuid5(uuid.NAMESPACE_URL, f"https://github.com/wen2go/DeskBuddy/windows/x64/{version}")
dist = root / "dist"
dist.mkdir(exist_ok=True)
msi = f"DeskBuddy-{version}-Windows-x64.msi"


def run(*args):
    return subprocess.check_output(args, cwd=work, text=True)


with tempfile.TemporaryDirectory(dir=dist) as tmp:
    work = Path(tmp)
    payload = ["DeskBuddy.exe", "DeskBuddy.exe.config", "LICENSE"]
    for name in payload:
        src = root if name == "LICENSE" else windows / "bin/Release/net48"
        shutil.copyfile(src / name, work / name)
    shutil.copyfile(windows / "DeskBuddy.ico", work / "DeskBuddy.ico")
    run("wixl", "-a", "x64", "-D", f"Version={version}", "-D", f"ProductId={str(product).upper()}",
        "-o", msi, windows / "Installer.wxs")

    # wixl 0.101–0.106 only sets the summary code page and defaults the template to 1033.
    # Set the actual MSI database code page before writing any Chinese text.
    (work / "locale.idt").write_bytes(b"\r\n\r\n936\t_ForceCodepage\r\n")
    run("msibuild", msi, "-s", "DeskBuddy", "wen2go", "x64;2052")
    run("msibuild", msi, "-i", "locale.idt",
        "-q", "UPDATE `Property` SET `Value` = '工位搭子 DeskBuddy' WHERE `Property` = 'ProductName'",
        "-q", "UPDATE `Shortcut` SET `Name` = '工位搭子'",
        "-q", "UPDATE `LaunchCondition` SET `Description` = '需要 .NET Framework 4.8 或更高版本。请先安装微软官方运行时。' "
              "WHERE `Condition` <> 'NOT WIX_DOWNGRADE_DETECTED'",
        "-q", "UPDATE `LaunchCondition` SET `Description` = '已安装更新版本的工位搭子。' WHERE `Condition` = 'NOT WIX_DOWNGRADE_DETECTED'")

    summary = run("msiinfo", "suminfo", msi)
    if "x64;2052" not in summary or "Source: 10 " not in summary:
        raise SystemExit("Expected a compressed x64 per-user MSI")
    if run("msiinfo", "export", msi, "Shortcut").count("工位搭子") != 2:
        raise SystemExit("Missing or invalid shortcut names")
    if "工位搭子 DeskBuddy" not in run("msiinfo", "export", msi, "Property"):
        raise SystemExit("Missing product name")
    run("msiextract", "-C", "check", msi)
    for name in payload:
        if (work / "check/Programs/DeskBuddy" / name).read_bytes() != (work / name).read_bytes():
            raise SystemExit(f"MSI payload differs: {name}")

    (work / msi).replace(dist / msi)
    checksum = hashlib.sha256((dist / msi).read_bytes()).hexdigest()
    (dist / (msi + ".sha256")).write_text(f"{checksum}  {msi}\n")
    print(f"{checksum}  {msi}")
