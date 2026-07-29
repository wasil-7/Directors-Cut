from fastapi import FastAPI, HTTPException
from app.models import GameState, CampaignState, MCQChoice
from app.campaign import CampaignManager
from app.abilities import AbilityManager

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
        return {
            "event": "INVASION_TRIGGERED",
            "villain": villain,
            "difficulty": difficulty,
            "game_state": game_state
        }
        
    return {
        "event": "STANDARD_TURN",
        "action": "PLAY_CARD",
        "recommended_move": game_state.players[0].cards[0] if game_state.players[0].cards else None
    }