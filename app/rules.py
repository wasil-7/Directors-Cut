"""Shared transitions for real turns and AI simulations; turns are one-based."""
import random
from uuid import uuid4
from app.models import Card, GameState, Player

COLORS = ["Red", "Blue", "Green", "Yellow"]


def new_game():
    deck = [Card(id=uuid4().hex, name=f"{color} {value}", color=color,
                 value=str(value), card_type="standard")
            for color in COLORS for value in range(10) for _ in range(2)]
    random.shuffle(deck)
    players = [Player(id="human", name="You", character_id="iron_man", cards=deck[:7], is_ai=False),
               Player(id="ai", name="System", character_id="system_protocol", cards=deck[7:14], is_ai=True)]
    return GameState(game_id=uuid4().hex, top_card=deck[14], players=players, current_turn=1, deck=deck[15:])


def valid_moves(hand, top):
    return [c for c in hand if c.color == top.color or c.value == top.value]


def draw_cards(state, player_idx, count):
    drawn = []
    for _ in range(count):
        if not state.deck and state.discard:
            state.deck = state.discard[:]
            state.discard.clear()
            random.shuffle(state.deck)
        if not state.deck:
            break
        card = state.deck.pop()
        state.players[player_idx].cards.append(card)
        drawn.append(card)
    return drawn


def transition(state, player_idx, move, chosen_color=None):
    board = state.model_copy(deep=True)
    if board.winner_id or player_idx != board.current_turn - 1:
        raise ValueError("This player cannot act now")
    player = board.players[player_idx]
    if move == "Draw":
        drawn = draw_cards(board, player_idx, 1)
        board.stalled_turns = 0 if drawn else board.stalled_turns + 1
    else:
        card = next((c for c in player.cards if c.id == move.id), None)
        if card is None or card not in valid_moves(player.cards, board.top_card):
            raise ValueError("That card cannot be played")
        board.discard.append(board.top_card)
        board.top_card = card
        player.cards.remove(card)
        board.stalled_turns = 0
        if not player.cards:
            board.winner_id = player.id
    board.current_turn = (player_idx + 1) % len(board.players) + 1
    board.turn_number += 1
    if board.stalled_turns >= len(board.players):
        board.winner_id = "draw"
    return board
