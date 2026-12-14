from places.models import UserTrust

def get_or_create_user_trust(user):
    trust, _ = UserTrust.objects.get_or_create(user=user, defaults={'level': UserTrust.LEVEL_NEW})
    return trust


def update_trust_on_approval(user):
    trust = get_or_create_user_trust(user)
    trust.approved_count += 1

    # Trust level progression rules
    # Level 1: 3 approved contributions
    # Level 2: 20 approved contributions + 30-day account + no upheld flags
    if trust.level == UserTrust.LEVEL_NEW and trust.approved_count >= 3:
        trust.level = UserTrust.LEVEL_TRUSTED
    elif trust.level == UserTrust.LEVEL_TRUSTED and trust.approved_count >= 20 and trust.upheld_flags_count == 0:
        trust.level = UserTrust.LEVEL_EXPERT

    trust.save()
    return trust
