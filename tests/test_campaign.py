import pytest
from fastapi.testclient import TestClient
from app.main import app
from app.campaign import CampaignManager
from app.models import MCQChoice

client = TestClient(app)


def test_nine_wins_advance_exactly_three_phases():
    data = CampaignManager.start()
    campaign = data["campaign"]
    for match in range(9):
        board = data["game_state"]
        assert campaign.current_phase == match // 3 + 1
        assert campaign.game_number_in_phase == match % 3 + 1
        board.winner_id = board.players[0].id
        CampaignManager.finish_match(campaign, board)
        CampaignManager.finish_match(campaign, board)
        assert campaign.wins == match + 1
        if match < 8:
            question = CampaignManager.question(campaign)
            data = CampaignManager.advance(campaign, MCQChoice(question_id=question["id"], selected_option="B"))
    assert campaign.completed and not campaign.awaiting_choice
    with pytest.raises(ValueError):
        CampaignManager.advance(campaign, MCQChoice(question_id="old", selected_option="A"))


@pytest.mark.parametrize("key", ["A", "B", "C"])
def test_mcq_endpoint_applies_modifier_and_deals(key):
    data = client.post("/campaign/start").json()
    campaign = data["campaign"]
    campaign["awaiting_choice"] = True
    response = client.post("/campaign/mcq_choice", json={"campaign": campaign, "choice": {"question_id": "act-1-1", "selected_option": key}})
    assert response.status_code == 200, response.text
    result = response.json()
    assert result["campaign"]["game_number_in_phase"] == 2
    assert not result["campaign"]["awaiting_choice"]
    if key == "A":
        assert len(result["game_state"]["players"][0]["cards"]) == 4
        assert result["campaign"]["difficulty_modifier"] == 1.15
    elif key == "B":
        assert result["campaign"]["difficulty_modifier"] == 0.9
    else:
        assert result["campaign"]["force_invasion"]
        assert len(result["game_state"]["players"][1]["cards"]) == 9


def test_reject_out_of_sequence_and_invalid_mcqs():
    data = client.post("/campaign/start").json()
    request = {"campaign": data["campaign"], "choice": {"question_id": "act-1-1", "selected_option": "A"}}
    assert client.post("/campaign/mcq_choice", json=request).status_code == 422
    request["campaign"]["awaiting_choice"] = True
    request["choice"]["question_id"] = "old"
    assert client.post("/campaign/mcq_choice", json=request).status_code == 422
    request["choice"]["selected_option"] = "D"
    assert client.post("/campaign/mcq_choice", json=request).status_code == 422


def test_final_boss_guaranteed_and_losses_end_campaign():
    data = CampaignManager.start()
    campaign, board = data["campaign"], data["game_state"]
    campaign.current_phase = campaign.game_number_in_phase = 3
    assert CampaignManager.check_for_invasion(campaign, board)[:2] == (True, "voldemort")
    board.winner_id = "ai"
    CampaignManager.finish_match(campaign, board)
    assert campaign.failed and not campaign.awaiting_choice


def test_first_mcq_choice_changes_search_depth(monkeypatch):
    from app.main import evaluate_turn
    from app.models import TurnRequest
    from app.ai_engine import minimax
    seen = []

    def search(state, depth, maximizing, player_idx):
        seen.append(depth)
        return minimax(state, depth, maximizing, player_idx)

    monkeypatch.setattr("app.main.minimax", search)
    for key, expected in [("A", 3), ("B", 1)]:
        data = CampaignManager.start()
        campaign, state = data["campaign"], data["game_state"]
        campaign.invasions_occurred = 1
        CampaignManager.apply_mcq_modifier(campaign, key)
        for card in [c for p in state.players for c in p.cards] + state.deck + [state.top_card]:
            card.color, card.value, card.card_type = "Red", "1", "standard"
        evaluate_turn(TurnRequest(game_state=state, campaign=campaign, action="Draw"))
        assert seen[-1] == expected


def test_spotlight_overrides_safe_opening_and_normal_phase_cap():
    data = CampaignManager.start()
    campaign, state = data["campaign"], data["game_state"]
    campaign.invasions_occurred = 1
    campaign.force_invasion = True
    invaded, _, _ = CampaignManager.check_for_invasion(campaign, state)
    assert invaded and campaign.invasions_occurred == 2 and not campaign.force_invasion


def test_random_invasion_respects_safe_opening_and_phase_cap(monkeypatch):
    monkeypatch.setattr("app.campaign.random.random", lambda: 0.0)
    data = CampaignManager.start()
    campaign, state = data["campaign"], data["game_state"]
    assert not CampaignManager.check_for_invasion(campaign, state)[0]
    state.turn_number = 4
    campaign.invasions_occurred = 1
    assert not CampaignManager.check_for_invasion(campaign, state)[0]


def test_secret_enemy_never_appears_as_a_random_invader(monkeypatch):
    monkeypatch.setattr("app.campaign.random.random", lambda: 0.0)
    monkeypatch.setattr("app.campaign.random.choice", lambda pool: pool[-1])
    data = CampaignManager.start()
    campaign, state = data["campaign"], data["game_state"]
    campaign.current_phase = 3
    state.turn_number = 4
    invaded, villain, _ = CampaignManager.check_for_invasion(campaign, state)
    assert invaded and villain != "voldemort"

def test_three_losses_spend_one_heart_each_and_retry_preserves_progress():
    data = CampaignManager.start("batman")
    campaign = data["campaign"]
    campaign.current_phase, campaign.game_number_in_phase, campaign.wins = 2, 2, 4
    for remaining in [2, 1, 0]:
        board = data["game_state"]
        board.winner_id = "ai"
        CampaignManager.finish_match(campaign, board)
        CampaignManager.finish_match(campaign, board)
        assert campaign.current_lives == remaining
        assert campaign.matches_lost == 3 - remaining
        assert (campaign.current_phase, campaign.game_number_in_phase, campaign.wins) == (2, 2, 4)
        if remaining:
            data = CampaignManager.retry(campaign)
            assert not campaign.failed
            assert data["game_state"].players[0].character_id == "batman"
        else:
            with pytest.raises(ValueError):
                CampaignManager.retry(campaign)
            assert client.post("/campaign/retry", json={"campaign": campaign.model_dump()}).status_code == 422
    assert CampaignManager.start()["campaign"].current_lives == 3


def test_victory_does_not_spend_a_heart():
    data = CampaignManager.start()
    data["game_state"].winner_id = "human"
    CampaignManager.finish_match(data["campaign"], data["game_state"])
    assert data["campaign"].current_lives == 3


def test_later_phases_remove_opening_hand_advantage():
    campaign = CampaignManager.start()["campaign"]
    for phase, expected in [(1, 5), (2, 6), (3, 7)]:
        campaign.current_phase = phase
        assert len(CampaignManager.response(campaign)["game_state"].players[0].cards) == expected
