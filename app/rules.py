"""Shared transitions for real turns and AI simulations; turns are one-based."""
import random
from uuid import uuid4
from app.models import Card, GameState, Player

COLORS = ["Red", "Blue", "Green", "Yellow"]


def new_game(hand_size=7, ai_extra=0):
    deck = [Card(id=uuid4().hex, name=f"{color} {value}", color=color,
                 value=str(value), card_type="standard")
            for color in COLORS for value in range(10) for _ in range(2)]
    for color in COLORS:
        for value in ["Skip", "Reverse", "+2"]:
            for _ in range(2):
                deck.append(Card(id=uuid4().hex, name=f"{color} {value}", color=color, value=value, card_type="action"))
    deck.extend(Card(id=uuid4().hex, name="Wild", color="Wild", value="Wild", card_type="wild") for _ in range(4))
    random.shuffle(deck)
    # Start on a number card so dealing never applies an unseen opening penalty.
    dealt = hand_size + 7 + ai_extra
    first = next(i for i, c in enumerate(deck) if c.card_type == "standard")
    deck[first], deck[dealt] = deck[dealt], deck[first]
    players = [Player(id="human", name="You", character_id="iron_man", cards=deck[:hand_size], is_ai=False),
               Player(id="ai", name="System", character_id="system_protocol", cards=deck[hand_size:dealt], is_ai=True)]
    return GameState(game_id=uuid4().hex, top_card=deck[dealt], players=players, current_turn=1, deck=deck[dealt + 1:])


def valid_moves(hand, top, active_color=None):
    return [c for c in hand if c.card_type == "wild" or c.color == (active_color or top.color) or c.value == top.value]


def preferred_color(hand):
    return max(COLORS, key=lambda color: sum(c.color == color for c in hand))


def draw_cards(state, player_idx, count, rng=None):
    drawn = []
    for _ in range(count):
        if not state.deck and state.discard:
            state.deck = state.discard[:]
            state.discard.clear()
            (rng or random).shuffle(state.deck)
        if not state.deck:
            break
        card = state.deck.pop()
        state.players[player_idx].cards.append(card)
        drawn.append(card)
    return drawn


def transition(state, player_idx, move, chosen_color=None, rng=None):
    board = state.model_copy(deep=True)
    if board.winner_id or player_idx != board.current_turn - 1:
        raise ValueError("This player cannot act now")
    player = board.players[player_idx]
    steps = 1
    if move == "Draw":
        drawn = draw_cards(board, player_idx, 1, rng)
        board.stalled_turns = 0 if drawn else board.stalled_turns + 1
    else:
        card = next((c for c in player.cards if c.id == move.id), None)
        if card is None or card not in valid_moves(player.cards, board.top_card, board.active_color):
            raise ValueError("That card cannot be played")
        if card.card_type == "wild":
            if not player.is_ai and chosen_color not in COLORS:
                raise ValueError("Choose Red, Blue, Green or Yellow for a Wild")
            board.active_color = chosen_color if chosen_color in COLORS else preferred_color(player.cards)
        else:
            board.active_color = card.color
        board.discard.append(board.top_card)
        board.top_card = card
        player.cards.remove(card)
        board.stalled_turns = 0
        if not player.cards:
            board.winner_id = player.id
        elif card.value in ["Skip", "Hold", "Jump Cut", "Stasis Hold"]:
            steps = 2
        elif card.value == "Reverse":
            board.direction *= -1
            steps = 2 if len(board.players) == 2 else 1
        elif card.value == "+2":
            target = (player_idx + board.direction) % len(board.players)
            count = len(draw_cards(board, target, 2, rng))
            if not board.players[target].is_ai:
                board.penalty_cards += count
            steps = 2
    board.current_turn = (player_idx + steps * board.direction) % len(board.players) + 1
    board.turn_number += 1
    if board.stalled_turns >= len(board.players):
        board.winner_id = "draw"
    if not board.winner_id and board.turn_number >= board.turn_limit:
        human = next(p for p in board.players if not p.is_ai)
        opponent = next(p for p in board.players if p.is_ai)
        board.winner_id = human.id if len(human.cards) <= len(opponent.cards) else opponent.id
        board.result_reason = "Time cut: the smaller hand wins. Ties go to the player."
    return board
