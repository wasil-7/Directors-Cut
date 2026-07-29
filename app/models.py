from pydantic import BaseModel
from typing import List, Optional, Dict, Any

class Card(BaseModel):
    id: str
    name: str
    color: str
    value: str
    card_type: str # "standard", "hero_buff", "villain_debuff"

class Player(BaseModel):
    id: str
    name: str
    character_id: str # "iron_man", "batman", "luke", "harry"
    cards: List[Card]
    is_ai: bool

class GameState(BaseModel):
    game_id: str
    top_card: Card
    players: List[Player]
    current_turn: int
    active_villain: Optional[str] = "system_protocol"
    deck: List[Card]

class MCQChoice(BaseModel):
    question_id: str
    selected_option: str # "A", "B", "C"

class CampaignState(BaseModel):
    campaign_id: str
    current_phase: int # 1, 2, or 3
    game_number_in_phase: int # 1, 2, or 3
    invasions_occurred: int
    difficulty_modifier: float = 1.0
    active_boss_pool: List[str] = ["thanos", "vader", "joker", "voldemort"]