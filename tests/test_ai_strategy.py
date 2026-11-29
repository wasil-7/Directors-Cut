import random
import pytest
from app.models import Card, Player, GameState
from app.ai_engine import minimax, expectimax
from app.campaign import CampaignManager


def card(id, value, color="Red"):
    return Card(id=id, name=f"{color} {value}", color=color, value=value, card_type="wild" if value == "Wild" else "action" if value in ["+2", "Skip", "Reverse"] else "standard")


def board(ai_cards, human_count=3):
    return GameState(game_id="strategy", top_card=card("top", "5"), current_turn=2,
        players=[Player(id="human", name="Human", character_id="iron_man", is_ai=False,
                        cards=[card(f"h{i}", str(i), "Green") for i in range(human_count)]),
                 Player(id="ai", name="AI", character_id="vader", is_ai=True, cards=ai_cards)],
        deck=[card(f"d{i}", str(i % 10), ["Red", "Blue", "Green", "Yellow"][i % 4]) for i in range(16)])


@pytest.mark.parametrize("search", [minimax, expectimax])
def test_sheds_high_value_number_and_conserves_wild(search):
    state = board([card("nine", "9"), card("one", "1"), card("wild", "Wild", "Wild"), card("blue", "2", "Blue")])
    _, move = search(state, 1, True, 1)
    assert move.id == "nine"


@pytest.mark.parametrize("search", [minimax, expectimax])
def test_draw_two_punishes_uno_threat(search):
    state = board([card("plain", "7"), card("draw", "+2"), card("blue", "8", "Blue")], 1)
    _, move = search(state, 2, True, 1)
    assert move.value == "+2"


def test_winning_wild_is_never_conserved():
    state = board([card("win", "Wild", "Wild")])
    assert minimax(state, 3, True, 1)[1].id == "win"


@pytest.mark.parametrize("search", [minimax, expectimax])
def test_hidden_card_allocation_cannot_influence_decision(search):
    state = board([card("red", "9"), card("blue", "5", "Blue"), card("wild", "Wild", "Wild")])
    other = state.model_copy(deep=True)
    other.players[0].cards[0], other.deck[0] = other.deck[0], other.players[0].cards[0]
    before = random.getstate()
    first = search(state, 3, True, 1)
    second = search(other, 3, True, 1)
    assert first[1].id == second[1].id and first[0] == second[0]
    assert random.getstate() == before


def test_phases_scale_search_depth():
    campaign = CampaignManager.start()["campaign"]
    depths = []
    for phase in [1, 2, 3]:
        campaign.current_phase = phase
        depths.append(CampaignManager.search_depth(campaign))
    assert depths == [2, 3, 4]
