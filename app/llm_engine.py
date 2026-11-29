import random
import os
import json
import re
import time
from urllib.request import Request, urlopen

class TrashTalkEngine:
    PROMPT_TEMPLATES = {
        "vader": "Voice Darth Vader: cold, clipped, imperious. Use power or defiance imagery. Example tone: Your courage will not save this hand. Recent card: {card}. Taunt the rival directly.",
        "thanos": "Voice Thanos: calm certainty about fate and balance. Example tone: Even your best hand bends to fate. Recent card: {card}. Taunt the rival directly.",
        "joker": "Voice the Joker: playful, chaotic teasing. Example tone: Nice cards. Did they come with a punchline? Recent card: {card}. Taunt the rival directly.",
        "voldemort": "Voice Lord Voldemort: arrogant, chilling, obsessed with power. Example tone: Your little tricks cannot shield you forever. Recent card: {card}. Taunt the rival directly."
    }

    FALLBACK_TAUNTS = {
        "vader": ["I find your lack of strategy disturbing.", "You do not know the power of the dark side."],
        "thanos": ["Dread it. Run from it. This move arrives all the same.", "Perfectly balanced."],
        "joker": ["Why so serious? It's just a card!", "Let's put a smile on that face..."],
        "voldemort": ["There is no good and evil. Only power, and those too weak to seek it.", "Avada Kedavra!"]
    }

    _retry_after = 0.0
    last_source = "fallback"

    @staticmethod
    def generate_taunt(villain_id: str, card_played: str, event_type: str = "play", context=None) -> str:
        TrashTalkEngine.last_source = "fallback"
        fallback = TrashTalkEngine._get_invasion_quote(villain_id) if event_type == "invasion" else random.choice(TrashTalkEngine.FALLBACK_TAUNTS.get(villain_id, ["The system is watching your next move."]))
        if os.getenv("OLLAMA_ENABLED", "1").lower() in ["0", "false", "no"] or time.monotonic() < TrashTalkEngine._retry_after:
            return fallback
        template = TrashTalkEngine.PROMPT_TEMPLATES.get(villain_id, "You are a calculating card-game director. You played {card}. Give a short taunt.")
        prompt = template.format(card=card_played) + f" Event: {event_type}. Reply with only one short sentence, under 18 words."
        if context:
            prompt += " Public board context: " + json.dumps(context, separators=(",", ":")) + ". Do not invent hidden cards."
        try:
            text = TrashTalkEngine._call_llm_api(prompt)
            if text:
                TrashTalkEngine.last_source = "ollama"
                return text
        except (OSError, ValueError, TypeError, AttributeError):
            pass
        TrashTalkEngine._retry_after = time.monotonic() + 30
        return fallback

    @staticmethod
    def _call_llm_api(prompt: str) -> str:
        timeout = min(15.0, max(0.1, float(os.getenv("OLLAMA_TIMEOUT", "1.5"))))
        base = os.getenv("OLLAMA_URL", "http://localhost:11434").rstrip("/")
        payload = {"model": os.getenv("OLLAMA_MODEL", "qwen3.5:4b"), "prompt": prompt,
                   "system": "You voice the named villain in Director's Cut. Reply ONLY with a short in-character taunt under 14 words, without emoji or stage directions. Never introduce yourself, announce your card, teach rules, tell the player which card to play, invent a new action, or mention being an AI.",
                   "stream": False, "think": False, "keep_alive": "5m", "options": {"num_predict": 45, "temperature": 0.8}}
        chat = os.getenv("OLLAMA_CHAT", "0") == "1"
        if chat:
            payload["messages"] = [{"role": "system", "content": payload.pop("system")},
                                   {"role": "user", "content": payload.pop("prompt")}]
        request = Request(base + ("/api/chat" if chat else "/api/generate"), data=json.dumps(payload).encode(), headers={"Content-Type": "application/json"}, method="POST")
        with urlopen(request, timeout=timeout) as response:
            result = json.loads(response.read(65536))
        text = result.get("message", {}).get("content", "") if chat else result.get("response", "")
        if not isinstance(text, str):
            return ""
        text = re.sub(r"<think>.*?</think>", "", text, flags=re.S)
        return " ".join(text.split()).strip('"')[:240]

    @staticmethod
    def _get_invasion_quote(villain_id: str) -> str:
        quotes = {
            "vader": "I am altering the deal. Pray I don't alter it any further.",
            "thanos": "Fine. I'll do it myself.",
            "joker": "And here... we... go!",
            "voldemort": "The boy who lived... come to die."
        }
        return quotes.get(villain_id, "System overridden.")
