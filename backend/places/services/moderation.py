from places.models import Flag, ModerationAction

def handle_flag_created(flag):
    """
    Auto-hide content if 3 open flags from distinct users exist.
    """
    open_flags = Flag.objects.filter(
        target_type=flag.target_type,
        target_id=flag.target_id,
        status=Flag.STATUS_OPEN
    )

    distinct_users_count = open_flags.values('flagged_by').distinct().count()

    if distinct_users_count >= 3:
        # Auto-hide target
        target_type = flag.target_type
        target_id = flag.target_id

        if target_type == 'place':
            from places.models import Place
            Place.objects.filter(id=target_id).update(status='hidden')
        elif target_type == 'review':
            from places.models import Review
            Review.objects.filter(id=target_id).update(status='hidden')
        elif target_type == 'report':
            from reports.models import Report
            Report.objects.filter(id=target_id).update(status='hidden')

        ModerationAction.objects.create(
            target_type=target_type,
            target_id=target_id,
            action='auto_hide',
            notes=f'Auto-hidden due to {distinct_users_count} open flags.'
        )
        return True
    return False
