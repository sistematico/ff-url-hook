#!/usr/bin/env python3
"""
tab-exporter — Native Messaging Host

Recebe mensagens JSON do Firefox via stdin (protocolo Native Messaging),
extrai a URL e chama url-detector.sh.

Protocolo: cada mensagem é precedida por 4 bytes (little-endian) com o tamanho.
"""

import sys
import json
import struct
import subprocess
import os
from pathlib import Path

DETECTOR = Path.home() / ".local/bin/url-detector.sh"
LOG = Path.home() / ".vdown/logs/native-host.log"

def log(msg: str):
    LOG.parent.mkdir(parents=True, exist_ok=True)
    with open(LOG, "a") as f:
        from datetime import datetime
        f.write(f"{datetime.now():%Y-%m-%d %H:%M:%S} {msg}\n")

def read_message() -> dict | None:
    raw_len = sys.stdin.buffer.read(4)
    if len(raw_len) < 4:
        return None
    length = struct.unpack("<I", raw_len)[0]
    raw = sys.stdin.buffer.read(length)
    return json.loads(raw.decode("utf-8"))

def send_message(data: dict):
    encoded = json.dumps(data).encode("utf-8")
    sys.stdout.buffer.write(struct.pack("<I", len(encoded)))
    sys.stdout.buffer.write(encoded)
    sys.stdout.buffer.flush()

def main():
    log("native host iniciado")

    while True:
        try:
            msg = read_message()
            if msg is None:
                break

            url = msg.get("url", "").strip()
            log(f"recebido: {url}")

            if url and DETECTOR.exists():
                subprocess.Popen(
                    [str(DETECTOR), url],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    start_new_session=True,
                )

            send_message({"status": "ok"})

        except Exception as e:
            log(f"erro: {e}")
            break

    log("native host encerrado")

if __name__ == "__main__":
    main()
