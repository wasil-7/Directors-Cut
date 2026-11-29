import pytest
from app.models import Card, GameState, Player
from app.rules import transition, new_game
from app.ai_engine import minimax, expectimax
from app.abilities import AbilityManager


def card(value="1", color="Red", id="c"):
    return Card(id=id, name=f"{color} {value}", color=color, value=value, card_type="wild" if value == "Wild" else "standard")


def board(value="Skip"):
    return GameState(game_id="test", top_card=card(id="top"), current_turn=1,
        players=[Player(id="human", name="H", character_id="iron_man", is_ai=False, cards=[card(value), card("7", id="other")]),
                 Player(id="ai", name="AI", character_id="vader", is_ai=True, cards=[card("9", "Blue", "ai")])],
        deck=[card("3", id=f"d{i}") for i in range(4)])


@pytest.mark.parametrize("action", ["Skip", "Reverse", "+2"])
def test_action_retains_turn_for_two_players(action):
    state = board(action)
    updated = transition(state, 0, state.players[0].cards[0])
    assert updated.current_turn == 1
    assert len(updated.players[1].cards) == (3 if action == "+2" else 1)
    assert state.current_turn == 1 and len(state.players[0].cards) == 2


def test_wild_needs_choice_and_sets_active_color():
    state = board("Wild")
    with pytest.raises(ValueError):
        transition(state, 0, state.players[0].cards[0])
    result = transition(state, 0, state.players[0].cards[0], "Blue")
    assert result.active_color == "Blue"
    assert result.top_card.color == "Red"  # card identity is preserved


@pytest.mark.parametrize("search", [minimax, expectimax])
def test_search_uses_current_opponent_and_does_not_mutate(search):
    state = board("1")
    state.current_turn = 2
    original = state.model_dump()
    _, move = search(state, 3, True, 1)
    assert move == "Draw"
    assert state.model_dump() == original


@pytest.mark.parametrize("villain", ["thanos", "joker", "vader", "voldemort"])
def test_villain_signatures_change_state_once_per_cooldown(villain):
    state = board()
    state.active_villain = villain
    state.turn_number = 4
    before = state.model_dump()
    event = AbilityManager.apply_signature(state)
    assert event["action"] == "ABILITY"
    assert state.model_dump() != before
    assert AbilityManager.apply_signature(state) is None
    # All physical cards remain represented once, even after the snap.
    ids = [c.id for p in state.players for c in p.cards] + [c.id for c in state.deck + state.discard] + [state.top_card.id]
    assert len(ids) == len(set(ids)) == 8


def test_deck_and_discard_recycle():
    state = new_game()
    ids = [c.id for p in state.players for c in p.cards] + [c.id for c in state.deck] + [state.top_card.id]
    assert len(ids) == len(set(ids)) == 108
    state.discard = state.deck
    state.deck = []
    assert len(transition(state, 0, "Draw").players[0].cards) == 8
