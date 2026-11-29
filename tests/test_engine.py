"""Whole-match simulations catch synchronization and conservation regressions."""
import random
import pytest
from app.main import evaluate_turn
from app.models import TurnRequest, GameState
from app.rules import valid_moves, preferred_color
from app.campaign import CampaignManager


@pytest.mark.parametrize("villain", ["system_protocol", "thanos", "joker", "vader", "voldemort"])
def test_full_match_terminates_and_conserves_cards(villain):
    random.seed(22)
    data = CampaignManager.start()
    state, campaign = data["game_state"], data["campaign"]
    state.active_villain = villain
    campaign.invasions_occurred = 1
    for _ in range(500):
        moves = valid_moves(state.players[0].cards, state.top_card, state.active_color)
        move = moves[0] if moves else None
        request = TurnRequest(game_state=state, campaign=campaign, action="PLAY_CARD" if move else "Draw",
                              card_id=move.id if move else None, chosen_color=preferred_color(state.players[0].cards))
        result = evaluate_turn(request)
        state, campaign = result["game_state"], result["campaign"]
        GameState.model_validate(state.model_dump())
        total = sum(len(p.cards) for p in state.players) + len(state.deck) + len(state.discard) + 1
        assert total == 108
        if state.winner_id:
            break
        assert state.current_turn == 1
    assert state.winner_id is not None, f"Match did not terminate against {villain}"
