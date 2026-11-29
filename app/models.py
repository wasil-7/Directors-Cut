from pydantic import BaseModel, Field, model_validator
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
    discard: List[Card] = Field(default_factory=list)
    winner_id: Optional[str] = None
    turn_number: int = 0
    stalled_turns: int = 0
    direction: int = 1
    active_color: Optional[str] = None
    last_ability_turn: int = -6

    @model_validator(mode="after")
    def valid_board(self):
        if len(self.players) < 2 or not 1 <= self.current_turn <= len(self.players):
            raise ValueError("A board needs players and a valid one-based turn")
        ids = [c.id for p in self.players for c in p.cards] + [c.id for c in self.deck + self.discard] + [self.top_card.id]
        if len(ids) != len(set(ids)):
            raise ValueError("Card IDs must be unique across the board")
        return self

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

class TurnRequest(BaseModel):
    game_state: GameState
    campaign: CampaignState
    action: str = "AI"
    card_id: Optional[str] = None
    chosen_color: Optional[str] = None
