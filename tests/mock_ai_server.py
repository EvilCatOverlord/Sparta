#!/usr/bin/env python3
"""Mock AI provider server for Sparta's UI test (section 19).

Serves the three adapter shapes on 127.0.0.1:18765:
  POST /v1/chat/completions  OpenAI-compatible SSE
  POST /v1/messages          Anthropic SSE
  POST /api/chat             Ollama NDJSON
Every request body is saved to /tmp/sparta_ai_mock_last.json so the
UI test can assert adapter request shaping (effort, context).
Model "slow-model" delays the response 3s (stop/cancel test).
"""
import json
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LAST = "/tmp/sparta_ai_mock_last.json"
TOKENS = ["Hello ", "mock ", "world"]


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *args):
        pass

    def _send(self, body, ctype):
        data = body.encode()
        self.send_response(200)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)
        self.wfile.flush()

    def do_POST(self):
        n = int(self.headers.get("Content-Length") or 0)
        raw = self.rfile.read(n) if n else b""
        try:
            body = json.loads(raw.decode() or "{}")
        except Exception:
            body = {}
        with open(LAST, "w") as f:
            f.write(raw.decode(errors="replace"))
        if body.get("model") == "slow-model":
            time.sleep(3)
        path = self.path.split("?")[0]
        if path.endswith("/chat/completions"):
            out = ""
            for tok in TOKENS:
                out += 'data: {"choices":[{"delta":{"content":%s}}]}\n\n' % json.dumps(tok)
            out += "data: [DONE]\n\n"
            self._send(out, "text/event-stream")
        elif path.endswith("/messages"):
            out = 'event: message_start\ndata: {"type":"message_start","message":{"id":"mock","content":[]}}\n\n'
            out += 'event: content_block_start\ndata: {"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}}\n\n'
            for tok in TOKENS:
                out += 'event: content_block_delta\ndata: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":%s}}\n\n' % json.dumps(tok)
            out += 'event: content_block_stop\ndata: {"type":"content_block_stop","index":0}\n\n'
            out += 'event: message_stop\ndata: {"type":"message_stop"}\n\n'
            self._send(out, "text/event-stream")
        elif path.endswith("/api/chat"):
            out = ""
            for tok in TOKENS:
                out += json.dumps({"message": {"role": "assistant", "content": tok}}) + "\n"
            out += json.dumps({"done": True}) + "\n"
            self._send(out, "application/x-ndjson")
        else:
            self._send('{"error":"not found"}', "application/json")


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 18765
    srv = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    if len(sys.argv) > 3:
        import ssl
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.load_cert_chain(sys.argv[2], sys.argv[3])
        srv.socket = ctx.wrap_socket(srv.socket, server_side=True)
    srv.serve_forever()
