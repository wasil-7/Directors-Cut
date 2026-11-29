"""Measure novice-policy wins and decision counts, without dialogue latency."""
import json
import os
import random
import statistics
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
os.environ["OLLAMA_ENABLED"] = "0"
from app.main import evaluate_turn
from app.campaign import CampaignManager
from app.models import TurnRequest
from app.rules import valid_moves, preferred_color


def simulate(seed, phase=1, hero="iron_man"):
    random.seed(seed)
    data = CampaignManager.start(hero)
    campaign = data["campaign"]
    campaign.current_phase = phase
    data = CampaignManager.response(campaign)
    state = data["game_state"]
    state.game_id = f"balance-{seed}-{phase}-{hero}"
    decisions = 0
    while not state.winner_id and decisions < 60:
        human = state.players[0]
        use_power = not state.hero_used and ((hero == "iron_man" and len(human.cards) <= 2) or (hero == "batman" and len(human.cards) <= 1) or (hero == "luke" and len(state.players[1].cards) <= 3) or (hero == "harry" and (len(human.cards) <= 1 or state.penalty_cards >= 2)))
        moves = valid_moves(human.cards, state.top_card, state.active_color)
        # A teachable policy: use action cards first, keep Wild as an escape.
        move = max(moves, key=lambda c: (c.card_type != "wild", c.value in ["+2", "Skip", "Reverse"])) if moves else None
        action = "HERO_ABILITY" if use_power else ("PLAY_CARD" if move else "Draw")
        result = evaluate_turn(TurnRequest(game_state=state, campaign=campaign, action=action, card_id=move.id if move else None, chosen_color=preferred_color(human.cards)))
        state, campaign = result["game_state"], result["campaign"]
        decisions += 1
    return state.winner_id == "human", decisions, state.turn_number


if __name__ == "__main__":
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 50
    report = {}
    for phase in [1, 2, 3]:
        for hero in ["iron_man", "batman", "luke", "harry"]:
            games = [simulate(seed, phase, hero) for seed in range(count)]
            report[f"phase_{phase}/{hero}"] = {"games": count, "win_rate": round(sum(g[0] for g in games) / count, 3), "median_decisions": statistics.median(g[1] for g in games), "max_resolved_turns": max(g[2] for g in games)}
    print(json.dumps(report, indent=2))
