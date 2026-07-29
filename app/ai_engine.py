import random
from app.models import GameState, Card, Player

def get_valid_moves(hand, top_card):
    moves = []
    for c in hand:
        if c.color == top_card.color or c.value == top_card.value or c.card_type != "standard":
            moves.append(c)
    return moves

def apply_move(state: GameState, player_idx: int, move):
    new_state = state.model_copy(deep=True)
    player = new_state.players[player_idx]
    num_players = len(new_state.players)

    if move == 'Draw':
        if new_state.deck:
            player.cards.append(new_state.deck.pop(0))
        new_state.current_turn = (new_state.current_turn % num_players) + 1
    else:
        player.cards = [c for c in player.cards if c.id != move.id]
        new_state.top_card = move
        
        if move.value in ['Skip', 'Jump Cut', 'Stasis Hold']:
            new_state.current_turn = (new_state.current_turn + 1) % num_players + 1
        else:
            new_state.current_turn = (new_state.current_turn % num_players) + 1
            
    return new_state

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
    
    s_cards = sum(1 for c in ai_hand if c.value in ['Skip', 'Jump Cut', 'Stasis Hold'])
    
    score = 50 + (weights[0] * c_ai) + (weights[1] * c_opp) + (weights[2] * s_cards)
    return score

def eval_defensive(state: GameState, player_idx: int):
    return base_evaluation(state, player_idx, [-5, 2, 3])

def eval_offensive(state: GameState, player_idx: int):
    return base_evaluation(state, player_idx, [-8, 1, 1])

def minimax(state: GameState, depth: int, maximizing: bool, player_idx: int):
    if depth == 0 or is_terminal(state):
        return eval_defensive(state, player_idx), None

    valid_moves = get_valid_moves(state.players[player_idx].cards, state.top_card)
    if not valid_moves:
        valid_moves = ['Draw']

    if maximizing:
        max_eval = float('-inf')
        best_move = valid_moves[0]
        for move in valid_moves:
            new_state = apply_move(state, player_idx, move)
            eval_score, _ = minimax(new_state, depth - 1, False, player_idx)
            if eval_score > max_eval:
                max_eval = eval_score
                best_move = move
        return max_eval, best_move
    else:
        min_eval = float('inf')
        best_move = valid_moves[0]
        for move in valid_moves:
            new_state = apply_move(state, player_idx, move)
            eval_score, _ = minimax(new_state, depth - 1, True, player_idx)
            if eval_score < min_eval:
                min_eval = eval_score
                best_move = move
        return min_eval, best_move

def expectimax(state: GameState, depth: int, is_ai_turn: bool, player_idx: int):
    if depth == 0 or is_terminal(state):
        return eval_offensive(state, player_idx), None

    valid_moves = get_valid_moves(state.players[player_idx].cards, state.top_card)

    if is_ai_turn: 
        if not valid_moves:
            expected_value = 0
            if state.deck:
                prob = 1 / len(state.deck)
                for card in state.deck:
                    new_state = apply_move(state, player_idx, 'Draw')
                    new_state.players[player_idx].cards[-1] = card 
                    eval_score, _ = expectimax(new_state, depth - 1, False, player_idx)
                    expected_value += prob * eval_score
            return expected_value, 'Draw'
            
        max_eval = float('-inf')
        best_move = valid_moves[0]
        for move in valid_moves:
            new_state = apply_move(state, player_idx, move)
            eval_score, _ = expectimax(new_state, depth - 1, False, player_idx)
            if eval_score > max_eval:
                max_eval = eval_score
                best_move = move
        return max_eval, best_move
        
    else:
        move = random.choice(valid_moves) if valid_moves else 'Draw'
        new_state = apply_move(state, player_idx, move)
        eval_score, _ = expectimax(new_state, depth - 1, True, player_idx)
        return eval_score, move