import random
from typing import Tuple, Dict, Any, Optional
from app.models import CampaignState, GameState

class CampaignManager:
    INVASION_PROBABILITIES = {
        1: 0.15,
        2: 0.35,
        3: 0.85
    }

    @staticmethod
    def apply_mcq_modifier(campaign: CampaignState, choice_key: str) -> CampaignState:
        if choice_key == "A":
            campaign.difficulty_modifier += 0.15
        elif choice_key == "B":
            campaign.difficulty_modifier -= 0.10
        elif choice_key == "C":
            campaign.invasions_occurred += 1
        return campaign

    @staticmethod
    def check_for_invasion(campaign: CampaignState, game_state: GameState) -> Tuple[bool, Optional[str], str]:
        if campaign.current_phase == 3 and campaign.game_number_in_phase == 3:
            return True, "voldemort", "hard"

        max_allowed = 1 if campaign.current_phase == 1 else (2 if campaign.current_phase == 2 else 3)
        if campaign.invasions_occurred >= max_allowed:
            return False, None, "normal"

        prob = CampaignManager.INVASION_PROBABILITIES.get(campaign.current_phase, 0.2)
        if random.random() < prob:
            campaign.invasions_occurred += 1
            available = [v for v in campaign.active_boss_pool if v != "voldemort"] if campaign.current_phase < 3 else campaign.active_boss_pool
            selected_villain = random.choice(available)
            
            diff = "easy" if campaign.current_phase == 1 else ("medium" if campaign.current_phase == 2 else "hard")
            return True, selected_villain, diff

        return False, None, "normal"