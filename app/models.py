from pydantic import BaseModel, Field, model_validator
from typing import List, Optional, Literal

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
    turn_number: int = Field(default=0, ge=0)
    stalled_turns: int = Field(default=0, ge=0)
    direction: Literal[-1, 1] = 1
    active_color: Optional[Literal["Red", "Blue", "Green", "Yellow"]] = None
    last_ability_turn: int = -6
    hero_used: bool = False
    hero_shields: int = 0
    penalty_cards: int = 0
    ability_uses: int = 0
    turn_limit: int = 30
    result_reason: Optional[str] = None

    @model_validator(mode="after")
    def valid_board(self):
        if len(self.players) < 2 or not 1 <= self.current_turn <= len(self.players):
            raise ValueError("A board needs players and a valid one-based turn")
        if len({p.id for p in self.players}) != len(self.players):
            raise ValueError("Player IDs must be unique")
        if self.winner_id and self.winner_id not in [p.id for p in self.players] + ["draw"]:
            raise ValueError("Winner must belong to this match")
        ids = [c.id for p in self.players for c in p.cards] + [c.id for c in self.deck + self.discard] + [self.top_card.id]
        if len(ids) != len(set(ids)):
            raise ValueError("Card IDs must be unique across the board")
        return self

class MCQChoice(BaseModel):
    question_id: str
    selected_option: Literal["A", "B", "C"]

class CampaignState(BaseModel):
    campaign_id: str
    current_phase: int = Field(ge=1, le=3)
    game_number_in_phase: int = Field(ge=1, le=3)
    invasions_occurred: int = Field(ge=0)
    difficulty_modifier: float = Field(default=1.0, ge=0.5, le=2.0)
    active_boss_pool: List[str] = Field(default_factory=lambda: ["thanos", "vader", "joker", "voldemort"])
    awaiting_choice: bool = False
    completed: bool = False
    failed: bool = False
    wins: int = Field(default=0, ge=0, le=9)
    human_start_cards: int = Field(default=5, ge=4, le=7)
    villain_extra_cards: int = Field(default=0, ge=0, le=6)
    force_invasion: bool = False
    hero_id: Literal["iron_man", "batman", "luke", "harry"] = "iron_man"
    matches_lost: int = 0
    max_lives: Literal[3] = 3
    current_lives: int = Field(default=3, ge=0, le=3)


class CampaignChoice(BaseModel):
    campaign: CampaignState
    choice: MCQChoice

class TurnRequest(BaseModel):
    game_state: GameState
    campaign: CampaignState
    action: Literal["AI", "Draw", "PLAY_CARD", "HERO_ABILITY"] = "AI"
    card_id: Optional[str] = None
    chosen_color: Optional[str] = None


class CampaignStart(BaseModel):
    hero_id: Literal["iron_man", "batman", "luke", "harry"] = "iron_man"


class CampaignRetry(BaseModel):
    campaign: CampaignState
