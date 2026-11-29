from app.models import GameState

def get_valid_moves(hand, top_card, active_color=None):
    from app.rules import valid_moves
    return valid_moves(hand, top_card, active_color)


def apply_move(state: GameState, player_idx: int, move):
    from app.rules import transition
    from app.rules import preferred_color
    return transition(state, player_idx, move, preferred_color(state.players[player_idx].cards))


def is_terminal(state: GameState):
    for p in state.players:
        if len(p.cards) == 0:
            return True
    return False

def base_evaluation(state: GameState, player_idx: int, weights: list):
    ai_hand = state.players[player_idx].cards
    c_ai = len(ai_hand)
    
    opponents = [p for i, p in enumerate(state.players) if i != player_idx]
    c_opp = sum(len(p.cards) for p in opponents) / max(1, len(opponents))
    
    s_cards = sum(1 for c in ai_hand if c.value in ['Skip', 'Hold', 'Jump Cut', 'Stasis Hold', 'Reverse', '+2'])
    
    score = 50 + (weights[0] * c_ai) + (weights[1] * c_opp) + (weights[2] * s_cards)
    return score

def eval_defensive(state: GameState, player_idx: int):
    return base_evaluation(state, player_idx, [-5, 2, 3])

def eval_offensive(state: GameState, player_idx: int):
    return base_evaluation(state, player_idx, [-8, 1, 1])

def _search(state, depth, player_idx, stochastic=False):
    if depth == 0 or is_terminal(state) or state.winner_id:
        if state.winner_id:
            return (0 if state.winner_id == "draw" else (10000 if state.winner_id == state.players[player_idx].id else -10000)), None
        return (eval_offensive if stochastic else eval_defensive)(state, player_idx), None
    idx = state.current_turn - 1
    moves = get_valid_moves(state.players[idx].cards, state.top_card, state.active_color) or ["Draw"]
    scores = [(_search(apply_move(state, idx, m), depth - 1, player_idx, stochastic)[0], m) for m in moves]
    if idx == player_idx:
        return max(scores, key=lambda pair: pair[0])
    if stochastic:
        return sum(s for s, _ in scores) / len(scores), scores[0][1]
    return min(scores, key=lambda pair: pair[0])


def minimax(state: GameState, depth: int, maximizing: bool, player_idx: int):
    return _search(state, depth, player_idx)


def expectimax(state: GameState, depth: int, is_ai_turn: bool, player_idx: int):
    return _search(state, depth, player_idx, stochastic=True)
