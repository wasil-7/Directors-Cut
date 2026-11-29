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

    SIGNATURES = {"thanos": "the_snap", "joker": "anarchy", "vader": "force_choke", "voldemort": "avada_kedavra"}

    @staticmethod
    def apply_signature(state: GameState):
        from app.rules import draw_cards
        villain = state.active_villain
        if villain not in AbilityManager.SIGNATURES or state.turn_number - state.last_ability_turn < 6:
            return None
        state.last_ability_turn = state.turn_number
        human = next(i for i, p in enumerate(state.players) if not p.is_ai)
        ai = next(i for i, p in enumerate(state.players) if p.is_ai)
        if villain == "thanos":
            count = len(state.deck) // 2
            state.discard.extend(state.deck[:count])
            del state.deck[:count]
            detail = f"The Snap: {count} deck cards banished to the discard reserve."
        elif villain == "joker":
            state.players[human].cards, state.players[ai].cards = state.players[ai].cards, state.players[human].cards
            detail = "Anarchy: your hand and the villain hand have been swapped."
        elif villain == "vader":
            count = len(draw_cards(state, human, 2))
            detail = f"Force Choke: you draw {count} cards."
        else:
            count = len(draw_cards(state, human, 3))
            if len(state.players[ai].cards) > 1:
                state.discard.append(state.players[ai].cards.pop())
            detail = f"Avada Kedavra: you draw {count}; one villain card is destroyed."
        return {"actor": villain, "action": "ABILITY", "card": detail}
