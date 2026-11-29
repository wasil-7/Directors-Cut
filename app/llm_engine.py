import random
import os
import json
import re
import time
from urllib.request import Request, urlopen

class TrashTalkEngine:
    PROMPT_TEMPLATES = {
        "vader": "You are Darth Vader playing a card game. You just played {card}. Give a short, menacing 1-sentence taunt.",
        "thanos": "You are Thanos. You just played {card}. Give a short, inevitable 1-sentence taunt about balance.",
        "joker": "You are The Joker. You just played {card}. Give a short, chaotic and unhinged 1-sentence taunt.",
        "voldemort": "You are Lord Voldemort. You just played {card}. Give a short, arrogant 1-sentence taunt."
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
                   "stream": False, "think": False, "keep_alive": "5m", "options": {"num_predict": 45, "temperature": 0.8}}
        request = Request(base + "/api/generate", data=json.dumps(payload).encode(), headers={"Content-Type": "application/json"}, method="POST")
        with urlopen(request, timeout=timeout) as response:
            result = json.loads(response.read(65536))
        text = result.get("response", "")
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
