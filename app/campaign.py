import random
from uuid import uuid4
from app.models import CampaignState
from app.rules import new_game


class CampaignManager:
    INVASION_PROBABILITIES = {1: 0.15, 2: 0.35, 3: 0.85}

    @staticmethod
    def start(hero_id="iron_man"):
        campaign = CampaignState(campaign_id=uuid4().hex, current_phase=1, game_number_in_phase=1, invasions_occurred=0, hero_id=hero_id)
        return CampaignManager.response(campaign)

    @staticmethod
    def response(campaign):
        game = new_game(min(7, campaign.human_start_cards + campaign.current_phase - 1), campaign.villain_extra_cards)
        game.players[0].character_id = campaign.hero_id
        game.players[0].name = {"iron_man": "Iron Man", "batman": "Batman", "luke": "Luke Skywalker", "harry": "Harry Potter"}[campaign.hero_id]
        game.turn_limit = {1: 24, 2: 28, 3: 32}[campaign.current_phase]
        return {"status": "SUCCESS", "campaign": campaign,
                "game_state": game,
                "question": None}

    @staticmethod
    def question(campaign):
        return {"id": f"act-{campaign.current_phase}-{campaign.game_number_in_phase}",
                "text": "How will you direct the next match?",
                "options": {"A": "Tactical gamble: start with one fewer card; smarter opponents.",
                            "B": "Steady hands: reduce the opponents' search difficulty.",
                            "C": "Spotlight: force an invasion; villain starts with two extra cards."}}

    @staticmethod
    def finish_match(campaign, state):
        if not state.winner_id or campaign.awaiting_choice or campaign.completed or campaign.failed:
            return
        human = next(p.id for p in state.players if not p.is_ai)
        if state.winner_id != human:
            campaign.failed = True
            campaign.matches_lost += 1
            campaign.current_lives = max(0, campaign.current_lives - 1)
            return
        campaign.wins += 1
        if campaign.current_phase == 3 and campaign.game_number_in_phase == 3:
            campaign.completed = True
        else:
            campaign.awaiting_choice = True

    @staticmethod
    def apply_mcq_modifier(campaign, choice_key):
        if choice_key == "A":
            campaign.difficulty_modifier = min(2.0, campaign.difficulty_modifier + 0.15)
            campaign.human_start_cards = max(4, campaign.human_start_cards - 1)
        elif choice_key == "B":
            campaign.difficulty_modifier = max(0.5, campaign.difficulty_modifier - 0.10)
        elif choice_key == "C":
            campaign.force_invasion = True
            campaign.villain_extra_cards = min(6, campaign.villain_extra_cards + 2)
        else:
            raise ValueError("Unknown choice")
        return campaign

    @staticmethod
    def advance(campaign, choice):
        if not campaign.awaiting_choice or campaign.completed or campaign.failed:
            raise ValueError("No intermission is pending")
        if choice.question_id != CampaignManager.question(campaign)["id"]:
            raise ValueError("This question belongs to a different match")
        CampaignManager.apply_mcq_modifier(campaign, choice.selected_option)
        campaign.awaiting_choice = False
        campaign.game_number_in_phase += 1
        if campaign.game_number_in_phase > 3:
            campaign.current_phase += 1
            campaign.game_number_in_phase = 1
            campaign.invasions_occurred = 0
        return CampaignManager.response(campaign)

    @staticmethod
    def invasion_risk(campaign):
        if campaign.force_invasion or (campaign.current_phase == 3 and campaign.game_number_in_phase == 3):
            return 1.0
        if campaign.invasions_occurred >= campaign.current_phase:
            return 0.0
        return CampaignManager.INVASION_PROBABILITIES[campaign.current_phase]

    @staticmethod
    def check_for_invasion(campaign, game_state):
        if game_state.active_villain != "system_protocol" or (game_state.turn_number < 4 and not campaign.force_invasion and not (campaign.current_phase == 3 and campaign.game_number_in_phase == 3)):
            return False, None, "normal"
        risk = CampaignManager.invasion_risk(campaign)
        if risk <= 0 or random.random() >= risk:
            return False, None, "normal"
        final = campaign.current_phase == 3 and campaign.game_number_in_phase == 3
        pool = [v for v in campaign.active_boss_pool if v in ["thanos", "vader", "joker", "voldemort"] and v != "voldemort"]
        villain = "voldemort" if final else random.choice(pool or ["vader"])
        campaign.invasions_occurred += 1
        campaign.force_invasion = False
        return True, villain, ["easy", "medium", "hard"][campaign.current_phase - 1]

    @staticmethod
    def retry(campaign):
        if not campaign.failed or campaign.completed or campaign.current_lives == 0:
            raise ValueError("Retry is only available after a lost match")
        campaign.failed = False
        return CampaignManager.response(campaign)

    @staticmethod
    def search_depth(campaign):
        adjustment = 1 if campaign.difficulty_modifier >= 1.1 else (-1 if campaign.difficulty_modifier <= 0.9 else 0)
        return max(1, min(4, campaign.current_phase + 1 + adjustment))
