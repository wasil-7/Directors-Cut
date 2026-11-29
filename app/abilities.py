from typing import Dict, Any
from app.models import GameState, Card

class AbilityManager:
    
    @staticmethod
    def execute_hero_buff(ability_name: str, state: GameState, source_player_id: str) -> Dict[str, Any]:
        if ability_name == "jarvis_override":
            return {"action": "DISCARD_OPPONENT_BEST", "target": "active_villain"}
        elif ability_name == "contingency_plan":
            return {"action": "GRANT_TEAM_IMMUNITY", "duration_rounds": 1}
        elif ability_name == "jedi_mind_trick":
            return {"action": "FORCE_DRAW_AND_CONTROL", "cards_drawn": 2}
        elif ability_name == "expecto_patronum":
            return {"action": "REDIRECT_DEBUFF_TO_SELF", "damage_reduced": True}
        return {"action": "NONE"}

    @staticmethod
    def execute_villain_debuff(debuff_name: str, state: GameState) -> Dict[str, Any]:
        if debuff_name == "the_snap":
            state.deck = state.deck[len(state.deck) // 2:]
            return {"action": "HALVE_DECK", "remaining_deck_size": len(state.deck)}
        elif debuff_name == "anarchy":
            return {"action": "ROTATE_HANDS_LEFT"}
        elif debuff_name == "force_choke":
            return {"action": "SKIP_AND_DRAW", "cards_drawn": 2}
        elif debuff_name == "avada_kedavra":
            return {"action": "ELIMINATE_PLAYER_ROUND"}
        return {"action": "NONE"}