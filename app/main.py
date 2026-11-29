import os
from fastapi import FastAPI, HTTPException
from app.models import TurnRequest, CampaignChoice, CampaignStart, CampaignRetry
from app.campaign import CampaignManager
from app.ai_engine import minimax, expectimax
from app.llm_engine import TrashTalkEngine
from app.rules import new_game, transition
from app.abilities import AbilityManager
from app.dialogue import DialogueQueue

app = FastAPI(title="Director's Cut AI Engine")


@app.get("/")
def root():
    return {"status": "Engine Operational", "version": "0.2.0"}


@app.post("/campaign/start")
def start_campaign(options: CampaignStart = CampaignStart()):
    return CampaignManager.start(options.hero_id)


@app.post("/campaign/mcq")
@app.post("/campaign/mcq_choice")
def mcq_choice(request: CampaignChoice):
    try:
        return CampaignManager.advance(request.campaign.model_copy(deep=True), request.choice)
    except ValueError as error:
        raise HTTPException(422, str(error)) from error


@app.post("/campaign/retry")
def retry_campaign(request: CampaignRetry):
    try:
        return CampaignManager.retry(request.campaign.model_copy(deep=True))
    except ValueError as error:
        raise HTTPException(422, str(error)) from error


@app.post("/game/start")
def start_game():
    return {"game_state": new_game()}


@app.post("/game/evaluate_turn")
def evaluate_turn(request: TurnRequest):
    state = request.game_state.model_copy(deep=True)
    campaign = request.campaign.model_copy(deep=True)
    if state.winner_id or campaign.awaiting_choice or campaign.completed or campaign.failed:
        raise HTTPException(409, "The match has ended")
    events = []
    before_counts = {p.id: len(p.cards) for p in state.players}
    try:
        idx = state.current_turn - 1
        if request.action != "AI":
            if state.players[idx].is_ai:
                raise ValueError("Wait for your turn")
            if request.action == "HERO_ABILITY":
                events.append(AbilityManager.use_hero(state, request.chosen_color))
                move = None
            elif request.action == "Draw":
                move = "Draw"
            elif request.action == "PLAY_CARD":
                move = next((c for c in state.players[idx].cards if c.id == request.card_id), None)
                if move is None:
                    raise ValueError("Card is not in your hand")
            else:
                raise ValueError("Unknown action")
            if request.action != "HERO_ABILITY":
                state = transition(state, idx, move, request.chosen_color)
                events.append({"actor": "You", "action": request.action, "card": getattr(move, "name", "a card"), "value": getattr(move, "value", None), "color": state.active_color or state.top_card.color})
            announce_uno(before_counts, state, events)
        elif not state.players[idx].is_ai:
            raise ValueError("The AI cannot play the human turn")
        invaded = False
        if not state.winner_id and state.active_villain == "system_protocol":
            invaded, villain, _ = CampaignManager.check_for_invasion(campaign, state)
            if invaded:
                state.active_villain = villain
                events.append({"actor": villain, "action": "INVASION"})
        move = None
        score = 0
        for _ in range(128):
            idx = state.current_turn - 1
            if state.winner_id or not state.players[idx].is_ai:
                break
            ability = AbilityManager.apply_signature(state, campaign.current_phase)
            if ability:
                events.append(ability)
            search = expectimax if state.active_villain in ["joker", "vader"] else minimax
            adjustment = 1 if campaign.difficulty_modifier >= 1.1 else (-1 if campaign.difficulty_modifier <= 0.9 else 0)
            depth = max(1, min(3, campaign.current_phase + adjustment))
            score, move = search(state, depth, True, idx)
            move = move or "Draw"
            before_counts = {p.id: len(p.cards) for p in state.players}
            state = transition(state, idx, move)
            events.append({"actor": state.active_villain, "action": "Draw" if move == "Draw" else "PLAY_CARD", "card": getattr(move, "name", "a card"), "value": getattr(move, "value", None), "color": state.active_color or state.top_card.color})
            announce_uno(before_counts, state, events)
        context = {
            "phase": campaign.current_phase, "match": campaign.game_number_in_phase,
            "card_counts": {p.name: len(p.cards) for p in state.players},
            "uno_threat": any(len(p.cards) == 1 for p in state.players),
            "top_card": state.top_card.name, "active_color": state.active_color,
            "recent_events": events[-4:], "winner": state.winner_id}
        dialogue_id = None
        if os.getenv("OLLAMA_ASYNC", "1") == "1" and os.getenv("OLLAMA_ENABLED", "1") != "0":
            dialogue_id = DialogueQueue.submit(state.active_villain, getattr(move, "name", "a card"), "invasion" if invaded else "play", context)
            taunt = ""
        else:
            taunt = TrashTalkEngine.generate_taunt(state.active_villain, getattr(move, "name", "a card"), "invasion" if invaded else "play", context)
    except ValueError as error:
        raise HTTPException(422, str(error)) from error
    CampaignManager.finish_match(campaign, state)
    return {"dialogue_id": dialogue_id, "question": CampaignManager.question(campaign) if campaign.awaiting_choice else None, "invasion_risk": CampaignManager.invasion_risk(campaign), "event": "INVASION_TRIGGERED" if invaded else "STANDARD_TURN",
            "action": "MATCH_OVER" if state.winner_id else ("WAIT" if move is None else ("Draw" if move == "Draw" else "PLAY_CARD")), "recommended_move": move.model_dump() if hasattr(move, "model_dump") else move,
            "expected_score": score, "taunt": taunt, "villain": state.active_villain,
            "game_state": state, "campaign": campaign, "events": events, "game_over": state.winner_id is not None}


@app.get("/dialogue/{id}")
def dialogue_result(id: str):
    return DialogueQueue.get(id)


def announce_uno(previous, state, events):
    for player in state.players:
        if previous.get(player.id) != 1 and len(player.cards) == 1:
            events.append({"actor": player.name, "player_id": player.id, "action": "UNO", "card": "UNO!"})
