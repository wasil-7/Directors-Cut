import pytest
from app.campaign import CampaignManager
from app.abilities import AbilityManager
from app.main import evaluate_turn
from app.models import TurnRequest, GameState


@pytest.mark.parametrize("hero", ["iron_man", "batman", "luke", "harry"])
def test_selected_hero_power_is_real_free_and_once_per_match(hero):
    data = CampaignManager.start(hero)
    state = data["game_state"]
    before = len(state.players[0].cards)
    result = evaluate_turn(TurnRequest(game_state=state, campaign=data["campaign"], action="HERO_ABILITY", chosen_color="Blue"))
    updated = result["game_state"]
    assert updated.hero_used and updated.turn_number == 0 and updated.current_turn == 1
    assert result["events"][0]["action"] == "HERO_ABILITY"
    assert len(updated.players[0].cards) == before - {"iron_man": 2, "batman": 1, "luke": 0, "harry": 1}[hero]
    assert sum(len(p.cards) for p in updated.players) + len(updated.deck) + len(updated.discard) + 1 == 108
    GameState.model_validate(updated.model_dump())
    with pytest.raises(ValueError):
        AbilityManager.use_hero(updated, "Blue")


def test_batman_blocks_and_harry_recovers_pressure():
    state = CampaignManager.start("batman")["game_state"]
    AbilityManager.use_hero(state)
    state.active_villain = "vader"
    state.turn_number = 4
    before = len(state.players[0].cards)
    assert AbilityManager.apply_signature(state, 1)["action"] == "SHIELD"
    assert len(state.players[0].cards) == before
    state = CampaignManager.start("harry")["game_state"]
    state.penalty_cards = 3
    AbilityManager.use_hero(state)
    assert len(state.players[0].cards) == 2


def test_retry_keeps_progress_and_restores_power():
    data = CampaignManager.start("luke")
    campaign, state = data["campaign"], data["game_state"]
    campaign.wins = 2
    campaign.game_number_in_phase = 3
    state.winner_id = "ai"
    CampaignManager.finish_match(campaign, state)
    next_match = CampaignManager.retry(campaign)
    assert next_match["campaign"].wins == 2
    assert next_match["campaign"].game_number_in_phase == 3
    assert not next_match["game_state"].hero_used
    assert next_match["game_state"].players[0].character_id == "luke"
