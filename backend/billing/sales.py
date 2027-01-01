"""Sales enquiries: a public form for packages sold by talking to us, and the staff queue that answers them."""
import re

from django.conf import settings
from django.core.mail import send_mail
from django.core.validators import validate_email
from django.core.exceptions import ValidationError as DjangoValidationError
from django.db.models import Q
from django.utils import timezone
from rest_framework import permissions, serializers
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView

from access.models import Plan

from .models import SalesInquiry
from .views import IsPlatformStaff


def channels():
    """How customers can reach us directly; blank ones are simply not offered."""
    wa = re.sub(r"\D", "", getattr(settings, "SALES_WHATSAPP", "") or "")
    return {
        "email": getattr(settings, "SALES_EMAIL", "") or "",
        "phone": getattr(settings, "SALES_PHONE", "") or "",
        "whatsapp": wa,
    }


def _phone(value):
    value = (value or "").strip()
    digits = re.sub(r"\D", "", value)
    if value and not 7 <= len(digits) <= 15:
        raise serializers.ValidationError("Enter a valid phone number, with country code if you can.")
    return value


class InquiryForm(serializers.Serializer):
    name = serializers.CharField(max_length=120)
    email = serializers.CharField(max_length=254, required=False, allow_blank=True)
    phone = serializers.CharField(max_length=32, required=False, allow_blank=True)
    organization = serializers.CharField(max_length=160, required=False, allow_blank=True)
    plan = serializers.CharField(max_length=64, required=False, allow_blank=True)
    fleet_size = serializers.IntegerField(required=False, allow_null=True, min_value=1, max_value=1000000)
    preferred_channel = serializers.ChoiceField(choices=SalesInquiry.Channel.choices, default="email")
    message = serializers.CharField(max_length=2000)
    source = serializers.CharField(max_length=20, required=False, allow_blank=True)

    def validate_email(self, value):
        value = value.strip()
        if value:
            try:
                validate_email(value)
            except DjangoValidationError:
                raise serializers.ValidationError("Enter a valid email address.")
        return value

    def validate_phone(self, value):
        return _phone(value)

    def validate(self, attrs):
        email, phone = attrs.get("email", ""), attrs.get("phone", "")
        if not email and not phone:
            raise serializers.ValidationError({"email": "Give us an email or a phone number so we can reach you."})
        channel = attrs.get("preferred_channel", "email")
        if channel == "email" and not email:
            raise serializers.ValidationError({"email": "You asked for email, so add your email address."})
        if channel in ("phone", "whatsapp") and not phone:
            raise serializers.ValidationError({"phone": "Add the phone number we should use."})
        return attrs


class ContactView(APIView):
    """GET: the ways to reach sales. POST: send an enquiry. Both public; the POST is rate limited per IP."""

    authentication_classes = []
    permission_classes = [permissions.AllowAny]
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "sales_contact"

    def get_throttles(self):
        return super().get_throttles() if self.request.method == "POST" else []

    def get(self, request):
        return Response(channels())

    def post(self, request):
        if request.data.get("website"):  # hidden field only bots fill in
            return Response({"ok": True}, status=201)
        form = InquiryForm(data=request.data)
        form.is_valid(raise_exception=True)
        data = dict(form.validated_data)
        plan = None
        if data.get("plan"):
            plan = Plan.objects.filter(key=data["plan"], is_active=True).first()
        data.pop("plan", None)
        inquiry = SalesInquiry.objects.create(plan=plan, **data)
        _tell_team(inquiry)
        _confirm_to_customer(inquiry)
        return Response({"ok": True, "id": str(inquiry.id)}, status=201)


def _summary(i):
    plan = i.plan.name if i.plan else "no package chosen"
    return (f"{i.name}{' (' + i.organization + ')' if i.organization else ''} asked about {plan}.\n"
            f"Email: {i.email or '-'}  Phone: {i.phone or '-'}  Prefers: {i.get_preferred_channel_display()}\n"
            f"Fleet size: {i.fleet_size or '-'}\n\n{i.message}")


def _tell_team(i):
    """Best effort: a failure to alert must never lose the enquiry, which is already saved."""
    try:
        from django.contrib.auth import get_user_model
        from notifications.service import notify
        staff = get_user_model().objects.filter(is_active=True).filter(Q(is_staff=True) | Q(is_superuser=True))
        plan = i.plan.name if i.plan else "sales"
        for user in staff.iterator():
            notify(user, "billing", f"New sales enquiry: {plan}", f"{i.name} wants to hear from us.",
                   {"screen": "inquiries", "inquiry_id": str(i.id)}, dedupe_key=f"inquiry-{i.id}")
    except Exception:  # pragma: no cover
        pass
    to = getattr(settings, "SALES_EMAIL", "")
    if to:
        try:
            send_mail(f"New sales enquiry from {i.name}", _summary(i), None, [to], fail_silently=True)
        except Exception:  # pragma: no cover
            pass


def _confirm_to_customer(i):
    if not i.email:
        return
    try:
        send_mail("We received your enquiry",
                  f"Hello {i.name},\n\nThanks for getting in touch. We have your message and will reply"
                  f" by {i.get_preferred_channel_display().lower()} soon.\n\nYour message:\n{i.message}\n",
                  None, [i.email], fail_silently=True)
    except Exception:  # pragma: no cover
        pass


def _row(i):
    return {
        "id": str(i.id), "name": i.name, "email": i.email, "phone": i.phone, "organization": i.organization,
        "plan": i.plan.name if i.plan else None, "plan_key": i.plan.key if i.plan else None,
        "fleet_size": i.fleet_size, "preferred_channel": i.preferred_channel, "message": i.message,
        "source": i.source, "status": i.status, "note": i.note, "last_reply": i.last_reply,
        "replied_at": i.replied_at.isoformat() if i.replied_at else None,
        "replied_by": i.replied_by.get_username() if i.replied_by else None,
        "handled_by": i.handled_by.get_username() if i.handled_by else None,
        "created_at": i.created_at.isoformat(),
    }


class AdminInquiriesView(APIView):
    permission_classes = [IsPlatformStaff]

    def get(self, request):
        status = request.query_params.get("status", "new")
        q = (request.query_params.get("q") or "").strip()
        qs = SalesInquiry.objects.select_related("plan", "replied_by", "handled_by")
        if status != "all":
            qs = qs.filter(status=status)
        if q:
            qs = qs.filter(Q(name__icontains=q) | Q(email__icontains=q) | Q(phone__icontains=q)
                           | Q(organization__icontains=q) | Q(message__icontains=q))
        counts = {s: SalesInquiry.objects.filter(status=s).count() for s, _ in SalesInquiry.Status.choices}
        return Response({"counts": counts, "results": [_row(i) for i in qs[:100]]})


class AdminInquiryView(APIView):
    permission_classes = [IsPlatformStaff]

    def _get(self, pk):
        from django.shortcuts import get_object_or_404
        return get_object_or_404(SalesInquiry.objects.select_related("plan", "replied_by", "handled_by"), pk=pk)

    def patch(self, request, pk):
        i = self._get(pk)
        fields = []
        if "status" in request.data:
            if request.data["status"] not in SalesInquiry.Status.values:
                raise serializers.ValidationError({"status": "Unknown status."})
            i.status = request.data["status"]
            fields.append("status")
        if "note" in request.data:
            i.note = str(request.data["note"])[:2000]
            fields.append("note")
        if fields:
            i.handled_by = request.user
            i.save(update_fields=fields + ["handled_by", "updated_at"])
        return Response(_row(i))


class AdminInquiryReplyView(APIView):
    """Email the customer from the queue; the reply is recorded and the enquiry marked contacted."""

    permission_classes = [IsPlatformStaff]

    def post(self, request, pk):
        from django.shortcuts import get_object_or_404
        i = get_object_or_404(SalesInquiry.objects.select_related("plan"), pk=pk)
        message = str(request.data.get("message", "")).strip()
        if not message:
            raise serializers.ValidationError({"message": "Write the reply first."})
        if not i.email:
            raise serializers.ValidationError({"detail": "This customer gave no email. Call or message them instead."})
        subject = (str(request.data.get("subject", "")).strip() or "Your enquiry")[:150]
        try:
            send_mail(subject, message, None, [i.email], fail_silently=False)
        except Exception:
            raise serializers.ValidationError({"detail": "The email could not be sent. Check the mail settings, or contact them directly."})
        i.last_reply, i.replied_by, i.replied_at, i.handled_by = message[:4000], request.user, timezone.now(), request.user
        if i.status == SalesInquiry.Status.NEW:
            i.status = SalesInquiry.Status.CONTACTED
        i.save()
        return Response(_row(i))
