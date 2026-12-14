from django.db.models.signals import post_save
from django.dispatch import receiver
from places.models import Flag, Review, Place
from reports.models import Report


@receiver(post_save, sender=Flag)
def handle_new_flag(sender, instance, created, **kwargs):
    """
    Auto-hide content when 3 distinct open flags exist.
    """
    if not created:
        return

    if instance.status != Flag.STATUS_OPEN:
        return

    # Check if threshold reached
    open_flags = Flag.objects.filter(
        target_type=instance.target_type,
        target_id=instance.target_id,
        status=Flag.STATUS_OPEN
    ).values('flagged_by').distinct()

    if open_flags.count() >= 3:
        # Auto-hide the target
        if instance.target_type == 'place':
            Place.objects.filter(id=instance.target_id).update(status='hidden')
        elif instance.target_type == 'review':
            Review.objects.filter(id=instance.target_id).update(status='hidden')
        elif instance.target_type == 'report':
            Report.objects.filter(id=instance.target_id).update(status='hidden')