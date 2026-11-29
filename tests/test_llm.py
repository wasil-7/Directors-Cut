import json
from unittest.mock import MagicMock
import pytest
from app.llm_engine import TrashTalkEngine


def enable(monkeypatch):
    monkeypatch.setenv("OLLAMA_ENABLED", "1")


def test_local_ollama_request_and_context(monkeypatch):
    enable(monkeypatch)
    mock = MagicMock()
    mock.return_value.__enter__.return_value.read.return_value = json.dumps({"response": "<think>private</think> Your last card is mine."}).encode()
    monkeypatch.setattr("app.llm_engine.urlopen", mock)
    text = TrashTalkEngine.generate_taunt("vader", "Red Skip", context={"uno_threat": True, "card_counts": {"You": 1}})
    request = mock.call_args.args[0]
    data = json.loads(request.data)
    assert request.full_url == "http://localhost:11434/api/generate"
    assert data["model"] == "qwen3.5:4b" and not data["stream"]
    assert "uno_threat" in data["prompt"] and "vader" in data["prompt"].lower()
    assert text == "Your last card is mine."
    assert mock.call_args.kwargs["timeout"] == 1.5


@pytest.mark.parametrize("body", [b"not json", b"{}", b'{"response": null}', b'[]'])
def test_malformed_responses_fallback(monkeypatch, body):
    enable(monkeypatch)
    mock = MagicMock()
    mock.return_value.__enter__.return_value.read.return_value = body
    monkeypatch.setattr("app.llm_engine.urlopen", mock)
    assert TrashTalkEngine.generate_taunt("joker", "Blue 3") in TrashTalkEngine.FALLBACK_TAUNTS["joker"]


def test_timeout_fallback_and_circuit_breaker(monkeypatch):
    enable(monkeypatch)
    mock = MagicMock(side_effect=TimeoutError("offline"))
    monkeypatch.setattr("app.llm_engine.urlopen", mock)
    assert TrashTalkEngine.generate_taunt("thanos", "a card") in TrashTalkEngine.FALLBACK_TAUNTS["thanos"]
    assert TrashTalkEngine.generate_taunt("thanos", "a card") in TrashTalkEngine.FALLBACK_TAUNTS["thanos"]
    assert mock.call_count == 1


def test_custom_model_url_timeout_and_invasion(monkeypatch):
    enable(monkeypatch)
    monkeypatch.setenv("OLLAMA_MODEL", "custom")
    monkeypatch.setenv("OLLAMA_URL", "http://127.0.0.1:11435/")
    monkeypatch.setenv("OLLAMA_TIMEOUT", "99")
    mock = MagicMock(side_effect=OSError("refused"))
    monkeypatch.setattr("app.llm_engine.urlopen", mock)
    assert TrashTalkEngine.generate_taunt("vader", "", "invasion") == TrashTalkEngine._get_invasion_quote("vader")
    assert mock.call_args.args[0].full_url == "http://127.0.0.1:11435/api/generate"
    assert json.loads(mock.call_args.args[0].data)["model"] == "custom"
    assert mock.call_args.kwargs["timeout"] == 15


def test_real_http_transport_against_local_endpoint(monkeypatch):
    from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
    from threading import Thread
    seen = []

    class Handler(BaseHTTPRequestHandler):
        def do_POST(self):
            seen.append((self.path, json.loads(self.rfile.read(int(self.headers["Content-Length"])))))
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            self.wfile.write(b'{"response":"The next act belongs to me."}')

        def log_message(self, *args):
            pass

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    thread = Thread(target=server.serve_forever, daemon=True)
    thread.start()
    enable(monkeypatch)
    monkeypatch.setenv("OLLAMA_URL", f"http://127.0.0.1:{server.server_port}")
    try:
        assert TrashTalkEngine.generate_taunt("vader", "Red 7") == "The next act belongs to me."
        assert seen[0][0] == "/api/generate" and not seen[0][1]["stream"]
    finally:
        server.shutdown()
        server.server_close()
        thread.join()


def test_portable_chat_messages_preserve_persona_and_parse_content(monkeypatch):
    enable(monkeypatch)
    monkeypatch.setenv("OLLAMA_CHAT", "1")
    mock = MagicMock()
    mock.return_value.__enter__.return_value.read.return_value = b'{"message":{"role":"assistant","content":"Your courage will not save this hand."}}'
    monkeypatch.setattr("app.llm_engine.urlopen", mock)
    assert TrashTalkEngine.generate_taunt("vader", "Red 7") == "Your courage will not save this hand."
    request = mock.call_args.args[0]
    data = json.loads(request.data)
    assert request.full_url.endswith("/api/chat")
    assert [m["role"] for m in data["messages"]] == ["system", "user"]
    assert "Vader" in data["messages"][1]["content"]
    assert "prompt" not in data and "system" not in data
