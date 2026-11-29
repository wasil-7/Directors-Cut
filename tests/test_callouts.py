import pytest
from app.campaign import CampaignManager
from app.main import evaluate_turn
from app.models import TurnRequest


@pytest.mark.parametrize("actor", [0, 1])
def test_uno_event_reports_real_two_to_one_transition(actor, monkeypatch):
    monkeypatch.setenv("OLLAMA_ENABLED", "0")
    data = CampaignManager.start()
    state, campaign = data["game_state"], data["campaign"]
    campaign.invasions_occurred = 1
    player = state.players[actor]
    while len(player.cards) > 2:
        state.deck.append(player.cards.pop())
    for card in player.cards:
        card.color, card.value, card.card_type = "Red", "Skip", "action"
    state.top_card.color = "Red"
    state.current_turn = actor + 1
    if actor:
        # First skip emits UNO, then the chain may win. The intermediate event survives.
        action, id = "AI", None
    else:
        action, id = "PLAY_CARD", player.cards[0].id
    result = evaluate_turn(TurnRequest(game_state=state, campaign=campaign, action=action, card_id=id))
    calls = [e for e in result["events"] if e["action"] == "UNO" and e["player_id"] == player.id]
    assert len(calls) == 1
