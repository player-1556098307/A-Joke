"""Validate and stage the Linux export before switching the existing systemd service."""
import argparse
from getpass import getpass
import hashlib
import os
from pathlib import Path
from shlex import quote
import time
from uuid import uuid4

from tools.verify_game_packages import check

HOST = "8.130.49.62"
PORT = 22
USER = "root"
REMOTE_DIR = "/opt/game_server"
SERVICE = "game_server"

# Keep the installed executable and PCK basename expected by the existing service.
EXPORT = Path(__file__).resolve().parent / "builds" / "A-Joke-2.0" / "server"
ARTIFACTS = {"ajoke.x86_64": "game_server.x86_64", "ajoke.pck": "game_server.pck"}


def validate(folder):
    files = {}
    manifest = folder.parent / "SHA256SUMS.txt"
    expected = {}
    if manifest.is_file():
        for line in manifest.read_text(encoding="ascii").splitlines():
            digest, name = line.split(maxsplit=1)
            expected[name] = digest
    for local, installed in ARTIFACTS.items():
        path = folder / local
        if not path.is_file() or not path.stat().st_size:
            raise ValueError(f"Missing or empty export: {path}")
        with path.open("rb") as stream:
            if local.endswith(".x86_64"):
                header = stream.read(20)
                if not header.startswith(b"\x7fELF\x02\x01") or header[18:20] != b"\x3e\x00":
                    raise ValueError(f"Expected an x86-64 Linux executable: {path}")
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        if manifest.is_file() and expected.get(f"server/{local}") != digest:
            raise ValueError(f"Release checksum mismatch: {path}")
        if local.endswith(".pck") and not check(path):
            raise ValueError(f"Missing or unexpected game resources: {path}")
        files[installed] = (path, digest)
    return files


def run(ssh, command):
    _, stdout, stderr = ssh.exec_command(command, timeout=60)
    output = stdout.read().decode(errors="replace").strip()
    error = stderr.read().decode(errors="replace").strip()
    status = stdout.channel.recv_exit_status()
    if status:
        raise RuntimeError(f"{command} exited {status}: {error or output}")
    return output


def start(ssh):
    run(ssh, f"systemctl start {quote(SERVICE)}")
    time.sleep(2)
    run(ssh, f"systemctl is-active --quiet {quote(SERVICE)}")


def deploy(ssh, files):
    stage = f"{REMOTE_DIR}/.deploy-{uuid4().hex}"
    run(ssh, f"mkdir -p {quote(REMOTE_DIR)}")
    run(ssh, f"mkdir {quote(stage)}")
    with ssh.open_sftp() as sftp:
        previous = set(sftp.listdir(REMOTE_DIR)).intersection(files)
        if previous and len(previous) != len(files):
            raise RuntimeError("Incomplete remote installation, service left unchanged")
        for name, (path, digest) in files.items():
            candidate = f"{stage}/{name}"
            sftp.put(str(path), candidate)
            actual = run(ssh, f"sha256sum {quote(candidate)}").split()
            if not actual or actual[0] != digest:
                raise RuntimeError(f"Upload verification failed: {name}")
    run(ssh, f"chmod +x {quote(stage + '/game_server.x86_64')}")
    if previous:
        for name in files:
            run(ssh, f"cp -p {quote(REMOTE_DIR + '/' + name)} {quote(stage + '/old-' + name)}")
        print(f"Rollback copies: {stage}")
        run(ssh, f"systemctl stop {quote(SERVICE)}")
    try:
        for name in files:
            run(ssh, f"mv {quote(stage + '/' + name)} {quote(REMOTE_DIR + '/' + name)}")
        start(ssh)
    except Exception as failure:
        if not previous:
            raise RuntimeError(f"Initial installation failed, no previous release: {failure}") from failure
        try:
            run(ssh, f"systemctl stop {quote(SERVICE)}")
            for name in files:
                run(ssh, f"cp -p {quote(stage + '/old-' + name)} {quote(REMOTE_DIR + '/' + name)}")
            start(ssh)
        except Exception as rollback:
            raise RuntimeError(f"Deployment failed ({failure}), rollback failed ({rollback}). Copies: {stage}") from rollback
        raise RuntimeError(f"Deployment failed, previous version restored: {failure}") from failure


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--folder", type=Path, default=EXPORT)
    parser.add_argument("--check-only", action="store_true", help="Verify local files without SSH")
    args = parser.parse_args()
    files = validate(args.folder)
    if args.check_only:
        print("Local export verified")
        return
    import paramiko

    with paramiko.SSHClient() as ssh:
        ssh.load_system_host_keys()
        password = os.environ.get("AJOKE_SSH_PASSWORD") or getpass("SSH password: ")
        ssh.connect(HOST, PORT, USER, password, timeout=15)
        deploy(ssh, files)
    print("部署完成")


if __name__ == "__main__":
    main()
