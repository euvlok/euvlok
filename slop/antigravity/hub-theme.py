import argparse
import base64
import hashlib
import json
import os
import signal
import socket
import struct
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

STYLE_ID = "euvlok-catppuccin-antigravity-hub"
SOCKET_TIMEOUT = 3.0
MAX_HEADER_BYTES = 16384


def _recv_exact(sock: socket.socket, count: int) -> bytes:
    chunks: list[bytes] = []
    remaining = count
    while remaining > 0:
        chunk = sock.recv(remaining)
        if not chunk:
            raise EOFError("Unexpected EOF on CDP WebSocket")
        chunks.append(chunk)
        remaining -= len(chunk)
    return b"".join(chunks)


def _send_frame(sock: socket.socket, opcode: int, payload: bytes) -> None:
    length = len(payload)
    first = 0x80 | (opcode & 0x0F)
    if length < 126:
        header = struct.pack("!BB", first, 0x80 | length)
    elif length < 65536:
        header = struct.pack("!BBH", first, 0x80 | 126, length)
    else:
        header = struct.pack("!BBQ", first, 0x80 | 127, length)
    mask = os.urandom(4)
    masked = bytes(byte ^ mask[i & 3] for i, byte in enumerate(payload))
    sock.sendall(header + mask + masked)


def _recv_text_message(sock: socket.socket) -> str | None:
    fragments: list[bytes] = []
    while True:
        head = _recv_exact(sock, 2)
        fin = bool(head[0] & 0x80)
        opcode = head[0] & 0x0F
        masked = bool(head[1] & 0x80)
        length = head[1] & 0x7F
        if length == 126:
            length = struct.unpack("!H", _recv_exact(sock, 2))[0]
        elif length == 127:
            length = struct.unpack("!Q", _recv_exact(sock, 8))[0]
        mask = _recv_exact(sock, 4) if masked else b""
        data = _recv_exact(sock, length)
        if masked:
            data = bytes(byte ^ mask[i & 3] for i, byte in enumerate(data))
        if opcode == 0x8:
            return None
        if opcode == 0x9:
            _send_frame(sock, 0xA, data)
            continue
        if opcode == 0xA:
            continue
        if opcode in (0x0, 0x1):
            fragments.append(data)
            if fin:
                return b"".join(fragments).decode("utf-8", "replace")


class CdpSession:
    def __init__(self, ws_url: str) -> None:
        parsed = urllib.parse.urlsplit(ws_url)
        if parsed.scheme != "ws" or parsed.hostname != "127.0.0.1":
            raise ValueError(f"Refusing non-loopback CDP URL: {ws_url}")
        if parsed.port is None:
            raise ValueError(f"Missing CDP port in URL: {ws_url}")
        self._host = parsed.hostname
        self._port = parsed.port
        self._path = parsed.path + (f"?{parsed.query}" if parsed.query else "")
        self._sock: socket.socket | None = None
        self._next_id = 0

    def __enter__(self) -> "CdpSession":
        sock = socket.create_connection(
            (self._host, self._port), timeout=SOCKET_TIMEOUT
        )
        key = base64.b64encode(os.urandom(16)).decode("ascii")
        request = (
            f"GET {self._path} HTTP/1.1\r\n"
            f"Host: {self._host}:{self._port}\r\n"
            "Upgrade: websocket\r\n"
            "Connection: Upgrade\r\n"
            f"Sec-WebSocket-Key: {key}\r\n"
            "Sec-WebSocket-Version: 13\r\n\r\n"
        )
        sock.sendall(request.encode("ascii"))
        response = bytearray()
        while b"\r\n\r\n" not in response:
            chunk = sock.recv(4096)
            if not chunk or len(response) > MAX_HEADER_BYTES:
                sock.close()
                raise ConnectionError("Invalid CDP WebSocket handshake")
            response.extend(chunk)
        status_line = response.split(b"\r\n", 1)[0]
        if b" 101 " not in status_line:
            sock.close()
            raise ConnectionError(f"CDP handshake rejected: {status_line!r}")
        self._sock = sock
        return self

    def __exit__(self, *_: object) -> None:
        if self._sock is None:
            return
        try:
            _send_frame(self._sock, 0x8, b"")
        except OSError:
            pass
        self._sock.close()
        self._sock = None

    def call(
        self, method: str, params: dict[str, object] | None = None
    ) -> dict[str, object]:
        if self._sock is None:
            raise RuntimeError("CDP session is not open")
        self._next_id += 1
        message_id = self._next_id
        payload = json.dumps(
            {"id": message_id, "method": method, "params": params or {}}
        ).encode("utf-8")
        _send_frame(self._sock, 0x1, payload)
        while True:
            raw = _recv_text_message(self._sock)
            if raw is None:
                raise EOFError("CDP socket closed before response")
            decoded = json.loads(raw)
            if decoded.get("id") == message_id:
                return decoded


def build_injection_script(css_text: str, css_hash: str) -> str:
    style_id = json.dumps(STYLE_ID)
    encoded_css = json.dumps(css_text)
    encoded_hash = json.dumps(css_hash)
    return (
        "(() => {"
        "  const apply = () => {"
        "    const body = document.body;"
        "    if (!body || !body.hasAttribute('data-agy-theme')) return 'skip';"
        f"    const id = {style_id};"
        f"    const hash = {encoded_hash};"
        "    let style = document.getElementById(id);"
        "    if (style && style.dataset.hash === hash) return 'ok';"
        "    if (!style) {"
        "      style = document.createElement('style');"
        "      style.id = id;"
        "      (document.head || document.documentElement).appendChild(style);"
        "    }"
        "    style.dataset.hash = hash;"
        f"    style.textContent = {encoded_css};"
        "    document.documentElement.dataset.euvlokTheme = hash;"
        "    return 'applied';"
        "  };"
        "  if (document.body) return apply();"
        "  document.addEventListener("
        "    'DOMContentLoaded', apply, { once: true }"
        "  );"
        "  return 'deferred';"
        "})()"
    )


def list_targets(port: int) -> list[dict[str, object]] | None:
    url = f"http://127.0.0.1:{port}/json/list"
    try:
        with urllib.request.urlopen(url, timeout=2.0) as response:
            data = json.loads(response.read().decode("utf-8"))
    except (OSError, urllib.error.URLError, ValueError):
        return None
    if not isinstance(data, list):
        return None
    return [item for item in data if isinstance(item, dict)]


def is_candidate_target(target: dict[str, object], port: int) -> bool:
    if target.get("type") != "page":
        return False
    ws_url = target.get("webSocketDebuggerUrl")
    page_url = target.get("url")
    if not isinstance(ws_url, str) or not isinstance(page_url, str):
        return False
    if not ws_url.startswith(f"ws://127.0.0.1:{port}/"):
        return False
    return page_url.startswith(("http://127.0.0.1:", "http://localhost:"))


def sync_target(
    ws_url: str, script: str, register_preload: bool
) -> bool:
    try:
        with CdpSession(ws_url) as session:
            if register_preload:
                session.call(
                    "Page.addScriptToEvaluateOnNewDocument",
                    {"source": script},
                )
            session.call(
                "Runtime.evaluate",
                {"expression": script, "silent": True},
            )
        return True
    except (OSError, EOFError, ValueError):
        return False


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, required=True)
    parser.add_argument("--css", type=Path, required=True)
    parser.add_argument("--poll-interval", type=float, default=2.0)
    parser.add_argument("--idle-interval", type=float, default=5.0)
    args = parser.parse_args()

    css_text = args.css.read_text(encoding="utf-8")
    css_hash = hashlib.sha256(css_text.encode("utf-8")).hexdigest()[:16]
    script = build_injection_script(css_text, css_hash)

    running = True

    def handle_signal(*_: object) -> None:
        nonlocal running
        running = False

    signal.signal(signal.SIGTERM, handle_signal)
    signal.signal(signal.SIGINT, handle_signal)

    injected: dict[str, str] = {}
    preloaded: set[str] = set()

    while running:
        targets = list_targets(args.port)
        if targets is None:
            injected.clear()
            preloaded.clear()
            time.sleep(args.idle_interval)
            continue

        live_ids: set[str] = set()
        for target in targets:
            if not is_candidate_target(target, args.port):
                continue
            target_id = str(target.get("id", ""))
            page_url = str(target.get("url", ""))
            ws_url = str(target["webSocketDebuggerUrl"])
            if not target_id:
                continue
            live_ids.add(target_id)
            if injected.get(target_id) == page_url:
                continue
            register_preload = target_id not in preloaded
            if sync_target(ws_url, script, register_preload):
                injected[target_id] = page_url
                preloaded.add(target_id)

        for stale in set(injected) - live_ids:
            injected.pop(stale, None)
            preloaded.discard(stale)

        time.sleep(args.poll_interval)


if __name__ == "__main__":
    main()
