"""Budgeted adversarial search using a public-information belief of hidden hands."""
from collections import Counter
import hashlib
import random
from app.models import GameState
from app.rules import valid_moves, transition, preferred_color

ACTIONS = {"Skip", "Hold", "Jump Cut", "Stasis Hold", "Reverse", "+2"}


def get_valid_moves(hand, top_card, active_color=None):
    return valid_moves(hand, top_card, active_color)


def apply_move(state: GameState, player_idx: int, move, rng=None):
    return transition(state, player_idx, move, preferred_color(state.players[player_idx].cards), rng=rng)


def is_terminal(state):
    return bool(state.winner_id) or any(not p.cards for p in state.players)


def card_points(card):
    return 50 if card.card_type == "wild" else (20 if card.value in ACTIONS else int(card.value) if card.value.isdigit() else 10)


def evaluate(state, player_idx, aggressive=False):
    player = state.players[player_idx]
    winner = state.winner_id or next((p.id for p in state.players if not p.cards), None)
    if winner:
        return 0.0 if winner == "draw" else (10000.0 if winner == player.id else -10000.0)
    hand = player.cards
    opponents = [p for i, p in enumerate(state.players) if i != player_idx]
    nearest = min(len(p.cards) for p in opponents)
    colors = Counter(c.color for c in hand if c.card_type != "wild")
    dominant = max(colors.values(), default=0)
    isolated = sum(n == 1 for n in colors.values())
    mobility = len(valid_moves(hand, state.top_card, state.active_color))
    wilds = sum(c.card_type == "wild" for c in hand)
    pressure = 45 if nearest == 1 else (18 if nearest == 2 else 0)
    return (50 - (16 if aggressive else 14) * len(hand) + (6 if aggressive else 4) * nearest
            - .12 * sum(card_points(c) for c in hand) + 2.5 * dominant - 2 * isolated
            + 1.5 * mobility + 8 * wilds - pressure)


def base_evaluation(state, player_idx, weights=None):
    return evaluate(state, player_idx)


def eval_defensive(state, player_idx):
    return evaluate(state, player_idx)


def eval_offensive(state, player_idx):
    return evaluate(state, player_idx, True)


def move_priority(state, idx, move):
    if move == "Draw":
        return -100.0
    hand = state.players[idx].cards
    nearest = min(len(p.cards) for i, p in enumerate(state.players) if i != idx)
    colors = Counter(c.color for c in hand if c.card_type != "wild")
    alternatives = [c for c in valid_moves(hand, state.top_card, state.active_color) if c.card_type != "wild" and c.value != "+2"]
    score = .4 * card_points(move) + 2 * colors[move.color]
    score += 5 if move.color == preferred_color(hand) else 0
    score += 4 if colors[move.color] == 1 else 0
    if move.card_type == "wild":
        score -= 38 if alternatives and nearest > 2 and len(hand) > 2 else 6
    if move.value == "+2":
        score += 38 if nearest <= 2 else (-12 if alternatives and len(hand) > 2 else 4)
    elif move.value in ACTIONS:
        score += 24 if nearest <= 2 else 4
    return score


def belief_state(state, player_idx, rng):
    result = state.model_copy(deep=True)
    unknown = sorted([c for i, p in enumerate(result.players) if i != player_idx for c in p.cards] + result.deck, key=lambda c: c.id)
    rng.shuffle(unknown)
    offset = 0
    for i, player in enumerate(result.players):
        if i != player_idx:
            count = len(player.cards)
            player.cards = unknown[offset:offset + count]
            offset += count
    result.deck = unknown[offset:]
    return result


def _search(state, depth, target, stochastic, budget, rng, alpha=float("-inf"), beta=float("inf")):
    budget[0] -= 1
    if depth <= 0 or budget[0] <= 0 or is_terminal(state):
        return evaluate(state, target, stochastic), None
    idx = state.current_turn - 1
    moves = valid_moves(state.players[idx].cards, state.top_card, state.active_color) or ["Draw"]
    moves = sorted(moves, key=lambda m: move_priority(state, idx, m), reverse=True)
    maximizing = idx == target
    best_score = float("-inf") if maximizing else float("inf")
    best_move = moves[0]
    scores = []
    for move in moves:
        child = apply_move(state, idx, move, rng)
        score, _ = _search(child, depth - 1, target, stochastic, budget, rng, alpha, beta)
        if maximizing:
            score += .15 * move_priority(state, idx, move)
        if stochastic and not maximizing:
            scores.append(score)
            continue
        if (maximizing and score > best_score) or (not maximizing and score < best_score):
            best_score, best_move = score, move
        if not stochastic:
            if maximizing:
                alpha = max(alpha, best_score)
            else:
                beta = min(beta, best_score)
            if beta <= alpha:
                break
    if scores:
        return sum(scores) / len(scores), best_move
    return best_score, best_move


def choose(state, depth, target, stochastic=False):
    public_seed = f"{state.game_id}:{state.turn_number}:{target}:" + ",".join(sorted(c.id for c in state.players[target].cards))
    seed = int.from_bytes(hashlib.sha256(public_seed.encode()).digest()[:8], "little")
    view = belief_state(state, target, random.Random(seed))
    return _search(view, depth, target, stochastic,
                   [350 if depth <= 2 else 1100 if depth == 3 else 2400], random.Random(seed))


def minimax(state: GameState, depth: int, maximizing: bool, player_idx: int):
    return choose(state, depth, player_idx)


def expectimax(state: GameState, depth: int, is_ai_turn: bool, player_idx: int):
    return choose(state, depth, player_idx, True)
