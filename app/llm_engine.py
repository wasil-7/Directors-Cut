import random
import os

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

    @staticmethod
    def generate_taunt(villain_id: str, card_played: str, event_type: str = "play") -> str:
        api_key = os.getenv("LLM_API_KEY")
        
        if event_type == "invasion":
            return TrashTalkEngine._get_invasion_quote(villain_id)

        if not api_key:
            return random.choice(TrashTalkEngine.FALLBACK_TAUNTS.get(villain_id, ["..."]))

        prompt = TrashTalkEngine.PROMPT_TEMPLATES.get(villain_id, "").format(card=card_played)
        return TrashTalkEngine._call_llm_api(prompt, api_key)

    @staticmethod
    def _call_llm_api(prompt: str, api_key: str) -> str:
        # Integration point for google-generativeai or openai client
        pass

    @staticmethod
    def _get_invasion_quote(villain_id: str) -> str:
        quotes = {
            "vader": "I am altering the deal. Pray I don't alter it any further.",
            "thanos": "Fine. I'll do it myself.",
            "joker": "And here... we... go!",
            "voldemort": "The boy who lived... come to die."
        }
        return quotes.get(villain_id, "System overridden.")