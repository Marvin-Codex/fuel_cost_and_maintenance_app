import uuid

from django.conf import settings
from django.db import models


class PaymentRequest(models.Model):
    """A manual mobile-money payment a customer says they made, waiting for staff to check it."""

    class Status(models.TextChoices):
        PENDING = "pending", "Pending"
        APPROVED = "approved", "Approved"
        REJECTED = "rejected", "Rejected"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    workspace = models.ForeignKey("access.Workspace", on_delete=models.CASCADE, related_name="payment_requests")
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="payment_requests")
    plan = models.ForeignKey("access.Plan", on_delete=models.PROTECT, related_name="+")
    months = models.PositiveSmallIntegerField(default=1)
    amount = models.DecimalField(max_digits=12, decimal_places=2)  # what the price list says it should be
    amount_paid = models.DecimalField(max_digits=12, decimal_places=2, null=True, blank=True)  # what the customer says they sent
    currency = models.CharField(max_length=8, default="UGX")
    payer_phone = models.CharField(max_length=32)
    reference = models.CharField(max_length=64)
    note = models.CharField(max_length=300, blank=True)
    status = models.CharField(max_length=10, choices=Status.choices, default=Status.PENDING)
    reviewed_by = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name="+")
    reviewed_at = models.DateTimeField(null=True, blank=True)
    review_message = models.CharField(max_length=500, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-created_at"]
        constraints = [
            # one open request per workspace at a time
            models.UniqueConstraint(
                fields=["workspace"], condition=models.Q(status="pending"), name="one_pending_payment_per_workspace",
            ),
        ]


class PaymentProof(models.Model):
    """A screenshot of the payment, recompressed and kept in the database (no file storage needed)."""

    request = models.ForeignKey(PaymentRequest, on_delete=models.CASCADE, related_name="proofs")
    position = models.PositiveSmallIntegerField(default=0)
    data = models.BinaryField()
    content_type = models.CharField(max_length=40, default="image/jpeg")
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["position", "id"]
