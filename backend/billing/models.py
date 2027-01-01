import uuid

from django.conf import settings
from django.db import models
from django.db.models.signals import post_delete
from django.dispatch import receiver
from django.utils import timezone


class PaymentRequest(models.Model):
    """A manual mobile-money payment a customer says they made, waiting for staff to check it."""

    class Status(models.TextChoices):
        PENDING = "pending", "Pending"
        APPROVED = "approved", "Approved"
        REJECTED = "rejected", "Rejected"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    # Both links are cleared (not cascaded) when the account or workspace is deleted: the payment record is
    # kept for accounting, with nothing tying it to a person.
    workspace = models.ForeignKey("access.Workspace", null=True, blank=True, on_delete=models.SET_NULL, related_name="payment_requests")
    user = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name="payment_requests")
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


def proof_path(instance, filename):
    """Random, unguessable name under MEDIA_ROOT/payment_proofs/YYYY/MM/. The files are never
    served by URL: ProofView streams them after checking who is asking."""
    now = timezone.now()
    return f"payment_proofs/{now:%Y/%m}/{uuid.uuid4().hex}.jpg"


class PaymentProof(models.Model):
    """A payment screenshot, recompressed to JPEG and stored as a file under MEDIA_ROOT."""

    request = models.ForeignKey(PaymentRequest, on_delete=models.CASCADE, related_name="proofs")
    position = models.PositiveSmallIntegerField(default=0)
    image = models.FileField(upload_to=proof_path, max_length=200)
    content_type = models.CharField(max_length=40, default="image/jpeg")
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["position", "id"]


@receiver(post_delete, sender=PaymentProof)
def _delete_proof_file(sender, instance, **kwargs):
    if instance.image:
        instance.image.delete(save=False)


class SalesInquiry(models.Model):
    """Someone asking about a package that is sold by talking to us (or asking us anything sales-related)."""

    class Status(models.TextChoices):
        NEW = "new", "New"
        CONTACTED = "contacted", "Contacted"
        CLOSED = "closed", "Closed"

    class Channel(models.TextChoices):
        EMAIL = "email", "Email"
        PHONE = "phone", "Phone call"
        WHATSAPP = "whatsapp", "WhatsApp"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    name = models.CharField(max_length=120)
    email = models.EmailField(blank=True)
    phone = models.CharField(max_length=32, blank=True)
    organization = models.CharField(max_length=160, blank=True)
    plan = models.ForeignKey("access.Plan", null=True, blank=True, on_delete=models.SET_NULL, related_name="+")
    fleet_size = models.PositiveIntegerField(null=True, blank=True)
    preferred_channel = models.CharField(max_length=10, choices=Channel.choices, default=Channel.EMAIL)
    message = models.TextField(max_length=2000)
    source = models.CharField(max_length=20, blank=True)  # web, app, landing...
    status = models.CharField(max_length=10, choices=Status.choices, default=Status.NEW, db_index=True)
    note = models.TextField(max_length=2000, blank=True)  # internal, never shown to the customer
    last_reply = models.TextField(max_length=4000, blank=True)
    replied_by = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name="+")
    replied_at = models.DateTimeField(null=True, blank=True)
    handled_by = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name="+")
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["-created_at"]
