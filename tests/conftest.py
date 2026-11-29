import pytest
from app.llm_engine import TrashTalkEngine


@pytest.fixture(autouse=True)
def offline_llm_by_default(monkeypatch):
    monkeypatch.setenv("OLLAMA_ENABLED", "0")
    monkeypatch.setenv("OLLAMA_ASYNC", "0")
    monkeypatch.setattr(TrashTalkEngine, "_retry_after", 0.0)
