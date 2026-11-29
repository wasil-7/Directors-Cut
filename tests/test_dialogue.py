import time
from app.dialogue import DialogueQueue
from app.llm_engine import TrashTalkEngine


def test_background_dialogue_keeps_turn_path_nonblocking(monkeypatch):
    def delayed(*args):
        time.sleep(0.15)
        TrashTalkEngine.last_source = "ollama"
        return "The next cut is mine."
    monkeypatch.setattr(TrashTalkEngine, "generate_taunt", delayed)
    start = time.monotonic()
    id = DialogueQueue.submit("vader", "Red 1", "play", {})
    assert time.monotonic() - start < 0.1
    assert DialogueQueue.get(id)["status"] == "pending"
    for _ in range(100):
        result = DialogueQueue.get(id)
        if result["status"] == "ready":
            break
        time.sleep(0.01)
    assert result["source"] == "ollama" and result["text"]


def test_unknown_dialogue_expires():
    assert DialogueQueue.get("unknown")["status"] == "expired"
