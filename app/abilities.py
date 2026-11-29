"""Visible, once-per-match hero powers and bounded enemy pressure."""
from app.models import GameState
from app.rules import draw_cards, COLORS


class AbilityManager:
    SIGNATURES = {"thanos": "the_snap", "joker": "anarchy", "vader": "force_choke", "voldemort": "avada_kedavra"}

    @staticmethod
    def use_hero(state: GameState, chosen_color=None):
        if state.hero_used or state.winner_id or state.players[state.current_turn - 1].is_ai:
            raise ValueError("Your power is available once per match, on your turn")
        human = next(p for p in state.players if not p.is_ai)
        ai_idx = next(i for i, p in enumerate(state.players) if p.is_ai)
        hero = human.character_id
        remove = {"iron_man": 2, "batman": 1, "luke": 0, "harry": min(3, max(1, state.penalty_cards))}[hero]
        if hero == "luke":
            if chosen_color not in COLORS:
                raise ValueError("Choose the color for Jedi Mind Trick")
            state.active_color = chosen_color
            count = len(draw_cards(state, ai_idx, 3))
            detail = f"Jedi Mind Trick: enemy draws {count}; active color is {chosen_color}."
        elif hero == "batman":
            state.hero_shields = 2
            detail = "Contingency Plan: discard one and block the next two enemy powers."
        elif hero == "harry":
            detail = f"Patronus: remove {min(remove, len(human.cards))} cards after enemy draw pressure."
        else:
            detail = "JARVIS Override: remove two cards from your hand."
        for _ in range(min(remove, len(human.cards))):
            state.discard.append(human.cards.pop())
        state.hero_used = True
        if not human.cards:
            state.winner_id = human.id
        return {"actor": human.name, "action": "HERO_ABILITY", "card": detail}

    @staticmethod
    def apply_signature(state: GameState, phase=2):
        villain = state.active_villain
        max_uses = 1 if phase == 1 else 2
        if villain not in AbilityManager.SIGNATURES or state.ability_uses >= max_uses or state.turn_number - state.last_ability_turn < 10:
            return None
        state.last_ability_turn = state.turn_number
        state.ability_uses += 1
        if state.hero_shields:
            state.hero_shields -= 1
            return {"actor": "Batman", "action": "SHIELD", "card": "Contingency Plan blocked the enemy power."}
        human = next(i for i, p in enumerate(state.players) if not p.is_ai)
        ai = next(i for i, p in enumerate(state.players) if p.is_ai)
        if villain == "thanos":
            count = len(state.deck) // 2
            state.discard.extend(state.deck[:count])
            del state.deck[:count]
            detail = f"The Snap: {count} deck cards moved to the recyclable discard reserve."
        elif villain == "joker":
            # A single-card trade keeps the player's progress intact.
            if state.players[human].cards and state.players[ai].cards:
                state.players[human].cards[-1], state.players[ai].cards[-1] = state.players[ai].cards[-1], state.players[human].cards[-1]
            detail = "Anarchy: one random card from each hand is exchanged."
        else:
            count = len(draw_cards(state, human, 1 if villain == "vader" else 2))
            state.penalty_cards += count
            detail = f"{'Force Choke' if villain == 'vader' else 'Forbidden Curse'}: you draw {count}."
        return {"actor": villain, "action": "ABILITY", "card": detail}
