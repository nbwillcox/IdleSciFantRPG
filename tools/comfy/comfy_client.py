"""Minimal client for the local ComfyUI server (http://127.0.0.1:8188). Stdlib only.

Queues an API-format graph, waits for it, and downloads its outputs through /view, so
nothing is read from or written to ComfyUI's folders directly.
"""
import json
import time
import urllib.parse
import urllib.request
import uuid

SERVER = "http://127.0.0.1:8188"
CLIENT_ID = str(uuid.uuid4())


def _post(path, payload):
    req = urllib.request.Request(SERVER + path, data=json.dumps(payload).encode("utf-8"),
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=60) as resp:
        return json.loads(resp.read())


def _get(path):
    with urllib.request.urlopen(SERVER + path, timeout=60) as resp:
        return resp.read()


def queue(graph):
    """Queues an API-format graph; returns the prompt id."""
    result = _post("/prompt", {"prompt": graph, "client_id": CLIENT_ID})
    if result.get("node_errors"):
        raise RuntimeError("ComfyUI rejected the graph: %s" % json.dumps(result["node_errors"])[:2000])
    return result["prompt_id"]


def wait(prompt_id, timeout_s=1800, poll_s=2.0):
    """Blocks until the prompt finishes; returns its outputs dict."""
    deadline = time.time() + timeout_s
    while time.time() < deadline:
        history = json.loads(_get("/history/" + prompt_id))
        if prompt_id in history:
            entry = history[prompt_id]
            status = entry.get("status", {})
            if status.get("status_str") == "error":
                raise RuntimeError("ComfyUI job failed: %s" % json.dumps(status)[:2000])
            if status.get("completed", True):
                return entry.get("outputs", {})
        time.sleep(poll_s)
    raise TimeoutError("ComfyUI job %s timed out" % prompt_id)


def download(file_info, dest_path):
    """Downloads one output file ({filename, subfolder, type}) to dest_path."""
    query = urllib.parse.urlencode({
        "filename": file_info["filename"],
        "subfolder": file_info.get("subfolder", ""),
        "type": file_info.get("type", "output"),
    })
    data = _get("/view?" + query)
    with open(dest_path, "wb") as f:
        f.write(data)
    return dest_path


def output_files(outputs, key):
    """All files under outputs[node][key] (key is 'images' or 'audio')."""
    files = []
    for node_out in outputs.values():
        files.extend(node_out.get(key, []))
    return files
