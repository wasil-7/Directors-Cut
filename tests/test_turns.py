from fastapi.testclient import TestClient
from app.main import app
from app.rules import new_game
from app.models import CampaignState

client = TestClient(app)


def payload():
    state = new_game()
    for card in [c for p in state.players for c in p.cards] + state.deck + [state.top_card]:
        card.color, card.value, card.card_type = "Red", "1", "standard"
    return {"game_state": state.model_dump(), "campaign": CampaignState(campaign_id="test", current_phase=1, game_number_in_phase=1, invasions_occurred=1).model_dump(), "action": "Draw"}


def test_draw_returns_synced_board():
    data = payload()
    response = client.post("/game/evaluate_turn", json=data)
    assert response.status_code == 200, response.text
    board = response.json()["game_state"]
    assert len(board["players"][0]["cards"]) == 8
    assert board["current_turn"] == 1
    assert board["turn_number"] == 2


def test_invalid_play_preserves_input():
    data = payload()
    data.update(action="PLAY_CARD", card_id="missing")
    assert client.post("/game/evaluate_turn", json=data).status_code == 422
    assert len(data["game_state"]["players"][0]["cards"]) == 7


def test_empty_deck_can_draw_to_stalemate():
    data = payload()
    data["game_state"]["deck"] = []
    data["game_state"]["top_card"]["color"] = "Impossible"
    data["game_state"]["top_card"]["value"] = "Impossible"
    response = client.post("/game/evaluate_turn", json=data)
    assert response.status_code == 200
    assert response.json()["game_state"]["winner_id"] == "draw"
