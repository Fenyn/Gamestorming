"""Small stdlib client for the ComfyUI HTTP API (upload, queue, wait, download)."""

import hashlib
import json
import mimetypes
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

DEFAULT_SERVER = "http://192.168.4.40:42009"


def http(server, path, data=None, headers=None, timeout=60):
    req = urllib.request.Request(server + path, data=data, headers=headers or {})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


def upload(server, path: Path, subfolder):
    """Upload a file to ComfyUI's input folder and return the name LoadImage expects.
    The name carries a content hash, so two different files called front.png can sit in
    the queue together without the second overwriting the first."""
    data = path.read_bytes()
    remote = f"{path.stem}_{hashlib.sha1(data).hexdigest()[:8]}{path.suffix}"
    boundary = uuid.uuid4().hex
    ctype = mimetypes.guess_type(path.name)[0] or "application/octet-stream"
    parts = []
    for k, v in (("overwrite", "true"), ("type", "input"), ("subfolder", subfolder)):
        parts.append(f'--{boundary}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n'.encode())
    parts.append(
        f'--{boundary}\r\nContent-Disposition: form-data; name="image"; filename="{remote}"\r\n'
        f"Content-Type: {ctype}\r\n\r\n".encode() + data + b"\r\n")
    parts.append(f"--{boundary}--\r\n".encode())
    res = json.loads(http(server, "/upload/image", b"".join(parts),
                          {"Content-Type": f"multipart/form-data; boundary={boundary}"}))
    return f"{res['subfolder']}/{res['name']}" if res.get("subfolder") else res["name"]


def run(server, prompt, timeout=1800):
    """Queue a prompt and block until it finishes. Returns its history entry, or None on failure.
    The timeout counts only time spent running, not time waiting behind other jobs."""
    body = json.dumps({"prompt": prompt, "client_id": uuid.uuid4().hex}).encode()
    try:
        res = json.loads(http(server, "/prompt", body, {"Content-Type": "application/json"}))
    except urllib.error.HTTPError as e:
        print("prompt rejected:", e.read().decode(errors="replace"), file=sys.stderr)
        return None
    pid = res["prompt_id"]
    print("queued", pid, flush=True)
    return wait(server, pid, timeout)


def wait(server, pid, timeout=1800):
    """Block until prompt pid finishes; usable to collect a job queued by an earlier run."""
    t0 = time.time()
    started = None
    while True:
        hist = json.loads(http(server, f"/history/{pid}")).get(pid)
        status = (hist or {}).get("status", {})
        if status.get("completed") or status.get("status_str") == "error":
            break
        q = json.loads(http(server, "/queue"))
        running = {item[1] for item in q.get("queue_running", [])}
        pending = {item[1] for item in q.get("queue_pending", [])}
        if pid in running and started is None:
            started = time.time()
        if pid not in running and pid not in pending and hist is None and time.time() - t0 > 30:
            print("prompt vanished from queue and history", file=sys.stderr)
            return None
        if started is not None and time.time() - started > timeout:
            print("timed out after", timeout, "s of running", file=sys.stderr)
            return None
        time.sleep(5)
    if status.get("status_str") == "error":
        for kind, msg in status.get("messages", []):
            if kind == "execution_error":
                print("execution error in node", msg.get("node_id"), msg.get("node_type"), ":",
                      msg.get("exception_message"), file=sys.stderr)
        return None
    print(f"finished in {time.time() - t0:.0f}s", flush=True)
    return hist


def output_files(hist, node_ids=None):
    """Every saved output file in a history entry, optionally only from the given node ids."""
    found = []

    def walk(x):
        if isinstance(x, dict):
            if "filename" in x and x.get("type") == "output":
                found.append(x)
            else:
                for v in x.values():
                    walk(v)
        elif isinstance(x, list):
            for v in x:
                walk(v)

    for nid, out in hist.get("outputs", {}).items():
        if node_ids is None or nid in node_ids:
            walk(out)
    return found


def download(server, f, dest_dir: Path):
    q = urllib.parse.urlencode({"filename": f["filename"], "subfolder": f.get("subfolder", ""), "type": "output"})
    dest = dest_dir / f["filename"]
    dest.write_bytes(http(server, f"/view?{q}", timeout=600))
    print("saved", dest, f"{dest.stat().st_size / 1e6:.1f} MB", flush=True)
    return dest
