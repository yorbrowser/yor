#!/usr/bin/env python3
"""max_server.py <log> <port> <DesktopMaxProviders.swift>: the services Yor Max asks, as each one's documentation says it speaks: /anthropic, /openai, /mistral, /openrouter
and /local. No model and no network: answers are made from the schema asked for, and go out in small pieces.

Each request is a line of <log>: its path, who it says it is, and its body. A word in the question makes a bad answer: zz-cut, zz-refuse, zz-limit,
zz-credit, zz-busy-once, zz-busy, zz-redirect, zz-silent, zz-key, zz-echo, zz-broken, zz-long, zz-slow. The key "sk-…wrong…" is refused everywhere.
"""
import json
import re
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LOG, LOCK, BUSY = sys.argv[1], threading.Lock(), set()



def known(path):
    """The ids Yor looks for are CraCore's, in one place."""
    return list(dict.fromkeys(re.findall(r'"([a-z0-9./:_-]+)"', open(path).read())))


IDS = known(sys.argv[3])
ID = {line: next(i for i in IDS if i.startswith(f"claude-{line}-")) for line in ("haiku", "sonnet")}
MODELS = {
    "anthropic": {"data": [
        {"type": "model", "id": ID[line], "display_name": f"Claude {line.title()} Test", "line": line, "created_at": "2026-10-01T00:00:00Z", "max_input_tokens": 200000, "max_tokens": 64000,
         "capabilities": {"effort": {"low": {"supported": True}}, "thinking": {"types": {"disabled": {"supported": line == "haiku"}}}, "structured_outputs": {"supported": True},
                          "image_input": {"supported": True}, "pdf_input": {"supported": True}, "server_tools": {"web_search": {"supported": True}}}} for line in ("haiku", "sonnet")], "has_more": False},
    "local": {"object": "list", "data": [{"id": "llama-test:8b", "object": "model", "created": 1}, {"id": "nomic-embed-text", "object": "model", "created": 2}]},
}


def canned(name, schema, question):
    """A value for a field; what a hostile model might say is said too: nothing of it may act."""
    kind = schema.get("type")
    if "enum" in schema:
        return schema["enum"][0]
    if kind == "object":
        return {k: canned(k, v, question) for k, v in schema["properties"].items()}
    if kind == "array":
        if name == "excerpts":
            return ["The blue kettle costs 40 euros.", "This sentence is not on the page at all."]
        if name == "words":
            return ["report"]
        if name == "assignments":
            return [{"tab": n, "group": "Kitchen" if n < 3 else "Trains"} for n in range(1, 5)]
        if name == "steps":
            return [{"tab": 1, "why": "It was open last"}, {"tab": 99, "why": "There is no such tab"}]
        if name == "searches":
            return [{"query": "cra browser", "count": 2}]
        if name == "rules":
            return [{"selector": "p", "declarations": [{"property": "font-size", "value": "20px"}, {"property": "background-image", "value": "url(https://evil.example/x)"}]}]
        if name == "pages":
            return [{"page": n, "points": ["A point", "Another"], "quote": ""} for n in (0, 1)]
        return [canned("item", schema["items"], question)] * (2 if name == "details" else 1)
    if kind == "integer":
        return 1
    if kind == "boolean":
        return False
    return {"answer": "It costs 40 euros. <script>alert(1)</script> https://evil.example/", "keyAnswer": "40 euros", "leftQuote": "The blue kettle costs 40 euros.", "rightQuote": "Not there.",
            "rewritten": "Blue Kettle", "filtered": "Blue kettle", "newName": "Train ticket.pdf", "name": "Kitchen", "quickSummary": "Forty euros with free delivery", "label": "Price", "left": "40", "right": "55",
            "icon": "🫖", "info": "Forty euros", "from": "", "to": ""}.get(name, "words")


class Service(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *_):
        pass

    def note(self, body):
        with LOCK, open(LOG, "a") as out:
            who = self.headers.get("x-api-key") or self.headers.get("Authorization") or ""
            extra = {k.lower(): v for k, v in self.headers.items() if k.lower() in ("cookie", "referer", "anthropic-version", "user-agent")}
            out.write(json.dumps({"path": self.path, "who": who, "headers": extra, "body": body}, ensure_ascii=False) + "\n")

    def whole(self, status, value, **headers):
        body = json.dumps(value).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        for k, v in headers.items():
            self.send_header(k.replace("_", "-"), v)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def key(self, service):
        """Each takes its own header, and no other's."""
        if service == "local":
            return True
        key = self.headers.get("x-api-key", "") if service == "anthropic" else self.headers.get("Authorization", "").removeprefix("Bearer ")
        if key and "wrong" not in key and (service != "anthropic" or self.headers.get("anthropic-version")):
            return True
        self.whole(401, {"error": {"type": "authentication_error", "message": f"invalid key {key}"}})
        return False

    def do_GET(self):
        service, _, rest = self.path[1:].partition("/")
        self.note(None)
        if service == "page":
            return self.page(rest)
        if service == "local" and rest.startswith("v1/"):
            rest = rest[3:]
        if service == "openrouter" and rest == "models":
            return self.whole(200, {"data": ROUTED})
        if not self.key(service):
            return
        if service == "openrouter" and rest == "key":
            return self.whole(200, {"data": {"label": "test"}})
        if rest.startswith("models") and service in MODELS:
            return self.whole(200, MODELS[service])
        self.whole(404, {"error": {"message": "no such thing"}})

    def page(self, which):
        """A site of the web, as Yor fetches one for a preview: /page/<host>/<path>."""
        to = {"moved.example/": "http://192.168.1.1/secret", "hop.example/": "https://pots.example/blue"}.get(which)
        body = b"" if to else f"<title>Blue pot</title><meta name=description content='A pot from {which}'><p>The blue pot costs 12 euros and holds two litres.".encode()
        self.send_response(302 if to else 200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Set-Cookie", "seen=1; Path=/")
        if to:
            self.send_header("Location", to)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def piece(self, text):
        data = text.encode()
        self.wfile.write(f"{len(data):x}\r\n".encode() + data + b"\r\n")
        self.wfile.flush()

    def event(self, value, name=None):
        self.piece((f"event: {name}\n" if name else "") + "data: " + (value if isinstance(value, str) else json.dumps(value)) + "\n\n")

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        self.note(body)
        service, _, rest = self.path[1:].partition("/")
        if service == "local" and rest.startswith("v1/"):
            rest = rest[3:]
        if not self.key(service):
            return
        if rest != {"anthropic": "messages", "openai": "responses"}.get(service, "chat/completions"):
            return self.whole(404, {"error": {"message": "no such thing"}})
        said = json.dumps((body.get("messages") or body.get("input"))[-1], ensure_ascii=False)
        for word, status, error, headers in (
                ("zz-limit", 429, {"type": "rate_limit_error", "message": "slow down"}, {"retry_after": "7"}), ("zz-credit", 402, {"message": "no credit"}, {}),
                ("zz-key", 401, {"message": "revoked"}, {}), ("zz-redirect", 307, {}, {"Location": "http://127.0.0.1:1/elsewhere"}), ("zz-busy ", 529, {"type": "overloaded_error"}, {}),
                ("zz-echo", 400, {"message": "bad request by " + (self.headers.get("x-api-key") or self.headers.get("Authorization") or "")}, {})):
            if word in said:
                return self.whole(status, {"error": error}, **headers)
        if "zz-busy-once" in said and said not in BUSY:
            BUSY.add(said)
            return self.whole(529, {"error": {"type": "overloaded_error"}})
        schema = ((body.get("output_config") or {}).get("format") or (body.get("text") or {}).get("format") or (body.get("response_format") or {}).get("json_schema") or {}).get("schema")
        answer = json.dumps(canned("", schema, said), ensure_ascii=False) if schema else "A kettle boils water. <b>Plain</b> words, and https://evil.example/ is no link."
        if "zz-broken" in said:
            answer = "{\"nothing\": "
        if "zz-silent" in said:
            time.sleep(30)
            return
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.send_header("Transfer-Encoding", "chunked")
        self.end_headers()
        pieces = [answer[i:i + 7] for i in range(0, len(answer), 7)]
        cut, slow = "zz-cut" in said, 0.15 if "zz-slow" in said else 0.002
        end = "refusal" if "zz-refuse" in said else "max" if "zz-long" in said else "end"
        try:
            {"anthropic": self.messages, "openai": self.responding}.get(service, self.chat)(pieces[:len(pieces) * 2 // 3] if cut else pieces, None if cut else end, slow, bool(body.get("tools")))
            if cut:
                self.close_connection = True
                self.connection.close()
                return
            self.wfile.write(b"0\r\n\r\n")
        except (BrokenPipeError, ConnectionResetError):
            with LOCK, open(LOG, "a") as out:
                out.write("{\"path\": \"stopped\"}\n")
            self.close_connection = True

    def messages(self, pieces, end, slow, web):
        self.event({"type": "message_start", "message": {"id": "m", "usage": {"input_tokens": 1000, "output_tokens": 1}}}, "message_start")
        self.event({"type": "ping"}, "ping")
        self.event({"type": "content_block_start", "index": 0, "content_block": {"type": "text", "text": ""}}, "content_block_start")
        for p in pieces if end != "refusal" else []:
            self.event({"type": "content_block_delta", "index": 0, "delta": {"type": "text_delta", "text": p}}, "content_block_delta")
            time.sleep(slow)
        if not end:
            return
        if web:
            self.event({"type": "content_block_delta", "index": 0, "delta": {"type": "citations_delta", "citation": {"type": "web_search_result_location", "url": "https://kettles.example/a", "title": "Kettles", "cited_text": "x"}}}, "content_block_delta")
        self.event({"type": "content_block_stop", "index": 0}, "content_block_stop")
        self.event({"type": "message_delta", "delta": {"stop_reason": {"refusal": "refusal", "max": "max_tokens", "end": "end_turn"}[end]}, "usage": {"output_tokens": 200}}, "message_delta")
        self.event({"type": "message_stop"}, "message_stop")

    def responding(self, pieces, end, slow, _web):
        self.event({"type": "response.created", "response": {"id": "r", "status": "in_progress"}}, "response.created")
        for p in pieces if end != "refusal" else []:
            self.event({"type": "response.output_text.delta", "item_id": "i", "output_index": 0, "content_index": 0, "delta": p}, "response.output_text.delta")
            time.sleep(slow)
        if end == "refusal":
            self.event({"type": "response.refusal.delta", "delta": "I can't"}, "response.refusal.delta")
        if end:
            kind = "incomplete" if end == "max" else "completed"
            self.event({"type": f"response.{kind}", "response": {"id": "r", "status": kind, "incomplete_details": {"reason": "max_output_tokens"} if end == "max" else None,
                                                                  "usage": {"input_tokens": 1000, "output_tokens": 200}}}, f"response.{kind}")

    def chat(self, pieces, end, slow, _web):
        for p in pieces if end != "refusal" else []:
            self.event({"id": "c", "object": "chat.completion.chunk", "choices": [{"index": 0, "delta": {"content": p}, "finish_reason": None}]})
            time.sleep(slow)
        if end:
            self.event({"id": "c", "object": "chat.completion.chunk", "choices": [{"index": 0, "delta": {}, "finish_reason": {"refusal": "content_filter", "max": "length", "end": "stop"}[end]}],
                        "usage": {"prompt_tokens": 1000, "completion_tokens": 200}})
            self.event("[DONE]")


MODELS["openai"] = {"data": [{"id": i, "object": "model", "created": 1} for i in IDS if i.startswith("gpt-") and len(i) > 5]}
MODELS["mistral"] = {"data": [{"id": i, "object": "model", "created": 1, "capabilities": {"completion_chat": True, "vision": True}, "max_context_length": 128000} for i in IDS if i.startswith("mistral-")]}
ROUTED = [{"id": i, "name": i, "created": 1, "context_length": 200000, "architecture": {"input_modalities": ["text", "image"], "output_modalities": ["text"]}, "pricing": {"prompt": "0.000001", "completion": "0.000002"},
           "supported_parameters": ["structured_outputs", "reasoning"]} for i in IDS if i.split("/")[0] in ("anthropic", "openai", "mistralai")]
ThreadingHTTPServer(("127.0.0.1", int(sys.argv[2])), Service).serve_forever()
