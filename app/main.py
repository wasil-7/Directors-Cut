from fastapi import FastAPI
from app.models import GameState, CampaignState, MCQChoice
from app.campaign import CampaignManager
from app.ai_engine import minimax, expectimax
from app.llm_engine import TrashTalkEngine

app = FastAPI(title="Director's Cut AI Engine")

@app.get("/")
def root():
    return {"status": "Engine Operational", "version": "0.1.0-alpha"}

@app.post("/campaign/start")
def start_campaign():
    campaign = CampaignState(
        campaign_id="camp_001",
        current_phase=1,
        game_number_in_phase=1,
        invasions_occurred=0
    )
    return {"status": "SUCCESS", "campaign": campaign}

@app.post("/campaign/mcq")
def process_mcq(choice: MCQChoice, campaign: CampaignState):
    updated_campaign = CampaignManager.apply_mcq_modifier(campaign, choice.selected_option)
    return {"status": "MODIFIER_APPLIED", "campaign": updated_campaign}

@app.post("/game/evaluate_turn")
def evaluate_turn(game_state: GameState, campaign: CampaignState):
    invaded, villain, difficulty = CampaignManager.check_for_invasion(campaign, game_state)
    
    if invaded and game_state.active_villain == "system_protocol":
        game_state.active_villain = villain
        taunt = TrashTalkEngine.generate_taunt(villain, "", "invasion")
        return {
            "event": "INVASION_TRIGGERED",
            "villain": villain,
            "difficulty": difficulty,
            "taunt": taunt,
            "game_state": game_state
        }
        
    # If the AI turn logic receives a draw signal (you can add a check here)
    # The AI engine currently handles 'Draw' via expectimax/minimax
    # Ensure your engine logic remains:
    player_idx = game_state.current_turn - 1
    
    if game_state.active_villain in ["joker", "vader"]:
        score, move = expectimax(game_state, depth=3, is_ai_turn=True, player_idx=player_idx)
    else:
        score, move = minimax(game_state, depth=3, maximizing=True, player_idx=player_idx)
        
    move_payload = move.model_dump() if move != 'Draw' else 'Draw'
    card_name = move.name if move != 'Draw' else 'a card'
    
    taunt = TrashTalkEngine.generate_taunt(game_state.active_villain, card_name, "play")

    return {
        "event": "STANDARD_TURN",
        "action": "PLAY_CARD",
        "expected_score": score,
        "recommended_move": move_payload,
        "taunt": taunt
    }