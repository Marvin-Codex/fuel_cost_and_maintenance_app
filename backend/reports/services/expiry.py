from django.utils import timezone
from reports.models import Report


def expire_due_reports():
    """
    Mark active reports as expired when expires_at has passed.
    Returns the number of reports expired.
    """
    now = timezone.now()
    return Report.objects.filter(
        status=Report.STATUS_ACTIVE,
        expires_at__lt=now,
    ).update(status=Report.STATUS_EXPIRED)
