"""Background local dialogue never holds up a card action."""
from concurrent.futures import ThreadPoolExecutor
from threading import Lock
from uuid import uuid4
from app.llm_engine import TrashTalkEngine


class DialogueQueue:
    _pool = ThreadPoolExecutor(max_workers=1, thread_name_prefix="ollama-dialogue")
    _jobs = {}
    _lock = Lock()

    @classmethod
    def submit(cls, villain, card, event, context):
        def generate():
            text = TrashTalkEngine.generate_taunt(villain, card, event, context)
            return {"text": text, "source": TrashTalkEngine.last_source}
        with cls._lock:
            # Superseded waiting lines are cancelled; the newest board gets priority.
            for old in cls._jobs.values():
                if not old.done():
                    old.cancel()
            id = uuid4().hex
            cls._jobs[id] = cls._pool.submit(generate)
            for old_id in list(cls._jobs)[:-64]:
                del cls._jobs[old_id]
        return id

    @classmethod
    def get(cls, id):
        with cls._lock:
            future = cls._jobs.get(id)
        if future is None or future.cancelled():
            return {"id": id, "status": "expired"}
        if not future.done():
            return {"id": id, "status": "pending"}
        try:
            return {"id": id, "status": "ready", **future.result()}
        except Exception:
            return {"id": id, "status": "error", "text": "Local dialogue is reconnecting."}
