from tools.balance_report import simulate
import pytest


@pytest.mark.parametrize("hero", ["iron_man", "batman", "luke", "harry"])
def test_phase_one_is_winnable_and_has_bounded_decisions(hero):
    games = [simulate(seed, 1, hero) for seed in range(20)]
    assert sum(game[0] for game in games) >= 12
    assert max(game[2] for game in games) <= 24
    assert max(game[1] for game in games) <= 26
