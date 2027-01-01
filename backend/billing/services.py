"""Manual billing: submit a payment, staff approves/rejects, periods, scheduled downgrade."""
import io
from datetime import timedelta
from decimal import Decimal

from django.conf import settings
from django.db import IntegrityError, transaction
from django.utils import timezone
from rest_framework.exceptions import ValidationError

from access.models import Plan, PlanChange, Workspace
from access.services import apply_expiry, default_plan, record_plan_change

from django.core.files.base import ContentFile

from .models import PaymentProof, PaymentRequest

PERIOD_DAYS = 30
MAX_MONTHS = 12
MAX_PROOFS = 5
MAX_UPLOAD_BYTES = 8 * 1024 * 1024
MAX_SIDE = 1600


def pay_details():
    return {
        "number": getattr(settings, "BILLING_PAY_NUMBER", ""),
        "name": getattr(settings, "BILLING_PAY_NAME", ""),
        "currency": getattr(settings, "BILLING_CURRENCY", "UGX"),
    }


def monthly_price(plan):
    try:
        return Decimal(str((plan.price_config or {}).get("monthly") or 0))
    except Exception:
        return Decimal(0)


def is_purchasable(plan):
    cfg = plan.price_config or {}
    return plan.is_active and plan.is_public and not plan.is_default and monthly_price(plan) > 0 and not cfg.get("contact_sales")


def clean_image(upload):
    """Verify it really is an image, strip metadata, cap its size. Returns (bytes, content_type)."""
    from PIL import Image, ImageOps

    if upload.size > MAX_UPLOAD_BYTES:
        raise ValidationError({"images": "Each image must be 8 MB or smaller."})
    try:
        img = Image.open(upload)
        img.verify()
        upload.seek(0)
        img = ImageOps.exif_transpose(Image.open(upload)).convert("RGB")
    except Exception:
        raise ValidationError({"images": "One of the files is not a readable image (use JPG or PNG)."})
    img.thumbnail((MAX_SIDE, MAX_SIDE))
    out = io.BytesIO()
    img.save(out, "JPEG", quality=80, optimize=True)
    return out.getvalue(), "image/jpeg"


def submit_request(user, workspace, plan, months, phone, reference, images, note="", amount_paid=None):
    workspace = apply_expiry(workspace)
    if not is_purchasable(plan):
        raise ValidationError({"plan": "That package cannot be bought here."})
    if not 1 <= months <= MAX_MONTHS:
        raise ValidationError({"months": f"Choose between 1 and {MAX_MONTHS} months."})
    phone = (phone or "").strip()
    reference = (reference or "").strip()
    if len(phone) < 7 or len(phone) > 32:
        raise ValidationError({"payer_phone": "Enter the phone number you paid from."})
    if len(reference) < 4 or len(reference) > 64:
        raise ValidationError({"reference": "Enter the transaction reference from your payment message."})
    try:
        paid = Decimal(str(amount_paid))
        if paid <= 0 or paid > Decimal("100000000"):
            raise ValueError
    except Exception:
        raise ValidationError({"amount_paid": "Enter the amount you sent."})
    if len(images) > MAX_PROOFS:
        raise ValidationError({"images": f"Attach at most {MAX_PROOFS} images."})
    if PaymentRequest.objects.filter(reference__iexact=reference).exclude(status="rejected").exists():
        raise ValidationError({"reference": "That transaction reference has already been submitted."})
    if PaymentRequest.objects.filter(workspace=workspace, status="pending").exists():
        raise ValidationError({"detail": "You already have a payment waiting for review."})
    processed = [clean_image(f) for f in images]
    try:
        with transaction.atomic():
            req = PaymentRequest.objects.create(
                workspace=workspace, user=user, plan=plan, months=months,
                amount=monthly_price(plan) * months, currency=pay_details()["currency"],
                payer_phone=phone, reference=reference, note=(note or "")[:300], amount_paid=paid,
            )
            for i, (data, ctype) in enumerate(processed):
                PaymentProof.objects.create(
                    request=req, position=i, content_type=ctype,
                    image=ContentFile(data, name="proof.jpg"),
                )
    except IntegrityError:
        raise ValidationError({"detail": "You already have a payment waiting for review."})
    return req


def _notify(user, title, body, data):
    if user is None:  # the account was deleted
        return
    try:
        from notifications.service import notify

        notify(user, "billing", title, body, {"screen": "billing", **data})
    except Exception:  # pragma: no cover - notifications are best effort
        pass


@transaction.atomic
def approve(request_id, reviewer, message=""):
    req = PaymentRequest.objects.select_for_update().select_related("plan", "workspace").get(pk=request_id)
    if req.status != PaymentRequest.Status.PENDING:
        raise ValidationError({"detail": "This payment was already reviewed."})
    ws = Workspace.objects.select_for_update().select_related("plan").get(pk=req.workspace_id)
    now = timezone.now()
    old = ws.plan
    running = ws.plan_expires_at is not None and ws.plan_expires_at > now
    span = timedelta(days=PERIOD_DAYS * req.months)
    if old.pk == req.plan_id and running:
        kind, ends = PlanChange.Kind.RENEWAL, ws.plan_expires_at + span
    else:
        rank = lambda p: monthly_price(p)  # noqa: E731
        kind = PlanChange.Kind.UPGRADE if rank(req.plan) >= rank(old) else PlanChange.Kind.CHANGE
        ends = now + span
    ws.plan, ws.plan_expires_at, ws.scheduled_plan = req.plan, ends, None
    ws.save(update_fields=["plan", "plan_expires_at", "scheduled_plan"])
    req.status, req.reviewed_by, req.reviewed_at, req.review_message = "approved", reviewer, now, (message or "")[:500]
    req.save()
    record_plan_change(ws, kind, old, req.plan, user=reviewer, expires_at=ends,
                       note=f"Payment {req.reference} approved ({req.months} month(s)).")
    _notify(req.user, "Payment approved", f"{req.plan.name} is active until {ends:%d %b %Y}.",
            {"type": "billing", "status": "approved"})
    return req


@transaction.atomic
def reject(request_id, reviewer, message):
    message = (message or "").strip()
    if not message:
        raise ValidationError({"message": "Tell the customer why the payment was rejected."})
    req = PaymentRequest.objects.select_for_update().get(pk=request_id)
    if req.status != PaymentRequest.Status.PENDING:
        raise ValidationError({"detail": "This payment was already reviewed."})
    req.status, req.reviewed_by, req.reviewed_at, req.review_message = "rejected", reviewer, timezone.now(), message[:500]
    req.save()
    _notify(req.user, "Payment rejected", message[:140], {"type": "billing", "status": "rejected"})
    return req


@transaction.atomic
def schedule_downgrade(workspace, user):
    ws = Workspace.objects.select_for_update().select_related("plan").get(pk=workspace.pk)
    free = default_plan()
    if free is None or ws.plan_id == free.pk or ws.plan_expires_at is None:
        raise ValidationError({"detail": "There is nothing to downgrade."})
    ws.scheduled_plan = free
    ws.save(update_fields=["scheduled_plan"])
    record_plan_change(ws, PlanChange.Kind.DOWNGRADE_SCHEDULED, ws.plan, free, user=user,
                       expires_at=ws.plan_expires_at, note="Will not renew; moves to the free package when the period ends.")
    return ws


@transaction.atomic
def cancel_downgrade(workspace, user):
    ws = Workspace.objects.select_for_update().select_related("plan").get(pk=workspace.pk)
    if ws.scheduled_plan_id is None:
        raise ValidationError({"detail": "No downgrade is scheduled."})
    old = ws.scheduled_plan
    ws.scheduled_plan = None
    ws.save(update_fields=["scheduled_plan"])
    record_plan_change(ws, PlanChange.Kind.DOWNGRADE_CANCELLED, ws.plan, old, user=user, expires_at=ws.plan_expires_at)
    return ws


@transaction.atomic
def grant_plan(workspace, plan, months, admin, note=""):
    """Platform admin sets a package directly (no payment). months=0 means no expiry."""
    ws = Workspace.objects.select_for_update().select_related("plan").get(pk=workspace.pk)
    old = ws.plan
    ends = timezone.now() + timedelta(days=PERIOD_DAYS * months) if months else None
    ws.plan, ws.plan_expires_at, ws.scheduled_plan = plan, ends, None
    ws.save(update_fields=["plan", "plan_expires_at", "scheduled_plan"])
    record_plan_change(ws, PlanChange.Kind.MANUAL, old, plan, user=admin, expires_at=ends, note=note or "Set by an administrator.")
    return ws
