from django.http import FileResponse, Http404
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import permissions
from rest_framework.exceptions import PermissionDenied, ValidationError
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.response import Response
from rest_framework.views import APIView

from access.drf import WorkspacePermission
from access.models import Plan, PlanChange, Workspace
from access.services import get_limit_map
from . import services
from .models import PaymentProof, PaymentRequest


def _plan_dict(plan, current_pk=None):
    cfg = plan.price_config or {}
    return {
        "key": plan.key, "name": plan.name, "kind": plan.kind, "description": plan.description,
        "monthly": float(services.monthly_price(plan)), "currency": cfg.get("currency", "UGX"),
        "contact_sales": bool(cfg.get("contact_sales")), "purchasable": services.is_purchasable(plan),
        "limits": plan.limits, "features": sorted(plan.entitlements.values_list("code", flat=True)),
        "is_current": plan.pk == current_pk,
    }


def _request_dict(req, staff=False):
    data = {
        "id": str(req.id), "plan": req.plan.key, "plan_name": req.plan.name, "months": req.months,
        "amount": float(req.amount), "amount_paid": float(req.amount_paid) if req.amount_paid is not None else None, "currency": req.currency, "payer_phone": req.payer_phone,
        "reference": req.reference, "note": req.note, "status": req.status,
        "review_message": req.review_message, "created_at": req.created_at.isoformat(),
        "reviewed_at": req.reviewed_at.isoformat() if req.reviewed_at else None,
        "proofs": list(req.proofs.values_list("position", flat=True)),
    }
    if staff:
        data.update({
            "workspace": req.workspace.name if req.workspace else "Deleted workspace",
            "workspace_id": str(req.workspace_id) if req.workspace_id else None,
            "current_plan": req.workspace.plan.name if req.workspace else "-",
            "user": req.user.get_username() if req.user else "Deleted account",
            "user_email": req.user.email if req.user else "",
            "reviewed_by": req.reviewed_by.get_username() if req.reviewed_by else None,
        })
    return data


def _change_dict(c):
    return {
        "id": c.pk, "kind": c.kind, "kind_label": c.get_kind_display(),
        "from_plan": c.from_plan.name if c.from_plan else None,
        "to_plan": c.to_plan.name if c.to_plan else None, "note": c.note,
        "expires_at": c.expires_at.isoformat() if c.expires_at else None,
        "created_at": c.created_at.isoformat(),
    }


class IsPlatformStaff(permissions.BasePermission):
    def has_permission(self, request, view):
        u = request.user
        return bool(u and u.is_authenticated and (u.is_staff or u.is_superuser))


class BillingView(APIView):
    """Everything the Billing screen needs for the active workspace."""

    permission_classes = [WorkspacePermission]
    permission_map = {"get": "billing.manage"}

    def get(self, request):
        ws = Workspace.objects.select_related("plan", "scheduled_plan").get(pk=request.workspace.pk)
        now = timezone.now()
        left = (ws.plan_expires_at - now).days if ws.plan_expires_at and ws.plan_expires_at > now else None
        plans = Plan.objects.filter(is_active=True, is_public=True).order_by("id")
        return Response({
            "workspace": {"id": str(ws.pk), "name": ws.name},
            "plan": _plan_dict(ws.plan, ws.plan_id),
            "expires_at": ws.plan_expires_at.isoformat() if ws.plan_expires_at else None,
            "days_left": left,
            "scheduled_plan": ws.scheduled_plan.name if ws.scheduled_plan_id else None,
            "limits": get_limit_map(ws),
            "pay": services.pay_details(),
            "plans": [_plan_dict(p, ws.plan_id) for p in plans],
            "pending": next((_request_dict(r) for r in ws.payment_requests.filter(status="pending")), None),
            "requests": [_request_dict(r) for r in ws.payment_requests.select_related("plan")[:20]],
            "history": [_change_dict(c) for c in ws.plan_changes.select_related("from_plan", "to_plan")[:30]],
        })


class PaymentRequestsView(APIView):
    permission_classes = [WorkspacePermission]
    permission_map = {"get": "billing.manage", "post": "billing.manage"}
    parser_classes = [MultiPartParser, FormParser, JSONParser]

    def get(self, request):
        qs = request.workspace.payment_requests.select_related("plan")
        return Response([_request_dict(r) for r in qs[:50]])

    def post(self, request):
        plan = Plan.objects.filter(key=request.data.get("plan")).first()
        if plan is None:
            raise ValidationError({"plan": "Choose a package."})
        try:
            months = int(request.data.get("months", 1))
        except (TypeError, ValueError):
            raise ValidationError({"months": "Months must be a number."})
        images = request.FILES.getlist("images")
        req = services.submit_request(
            request.user, request.workspace, plan, months,
            request.data.get("payer_phone"), request.data.get("reference"), images,
            note=request.data.get("note", ""), amount_paid=request.data.get("amount_paid"),
        )
        return Response(_request_dict(req), status=201)


class DowngradeView(APIView):
    permission_classes = [WorkspacePermission]
    permission_map = {"post": "billing.manage", "delete": "billing.manage"}

    def post(self, request):
        services.schedule_downgrade(request.workspace, request.user)
        return Response({"ok": True})

    def delete(self, request):
        services.cancel_downgrade(request.workspace, request.user)
        return Response({"ok": True})


class ProofView(APIView):
    """A proof image: only the customer who sent it, or platform staff."""

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, pk, position):
        proof = get_object_or_404(PaymentProof.objects.select_related("request"), request_id=pk, position=position)
        u = request.user
        if not (u.is_staff or u.is_superuser or proof.request.user_id == u.pk):
            raise PermissionDenied("Not allowed.")
        try:
            res = FileResponse(proof.image.open("rb"), content_type=proof.content_type)
        except (FileNotFoundError, ValueError):
            raise Http404("Image not found.")
        res["Cache-Control"] = "private, no-store"
        res["X-Content-Type-Options"] = "nosniff"
        return res


class AdminPaymentsView(APIView):
    permission_classes = [IsPlatformStaff]

    def get(self, request):
        status = request.query_params.get("status", "pending")
        qs = PaymentRequest.objects.select_related("plan", "workspace__plan", "user", "reviewed_by")
        if status != "all":
            qs = qs.filter(status=status)
        counts = {s: PaymentRequest.objects.filter(status=s).count() for s in ("pending", "approved", "rejected")}
        return Response({"counts": counts, "results": [_request_dict(r, staff=True) for r in qs[:100]]})


class AdminReviewView(APIView):
    permission_classes = [IsPlatformStaff]

    def post(self, request, pk, decision):
        if decision == "approve":
            services.approve(pk, request.user, request.data.get("message", ""))
        elif decision == "reject":
            services.reject(pk, request.user, request.data.get("message", ""))
        else:
            raise ValidationError({"detail": "Unknown decision."})
        req = PaymentRequest.objects.select_related("plan", "workspace__plan", "user", "reviewed_by").get(pk=pk)
        return Response(_request_dict(req, staff=True))


class AdminGrantView(APIView):
    """Superuser-only: set a workspace's package directly (months=0 means no expiry)."""

    permission_classes = [permissions.IsAdminUser]

    def post(self, request, pk):
        if not request.user.is_superuser:
            raise PermissionDenied("Superuser only.")
        ws = get_object_or_404(Workspace, pk=pk)
        plan = get_object_or_404(Plan, key=request.data.get("plan"))
        try:
            months = int(request.data.get("months", 0))
        except (TypeError, ValueError):
            raise ValidationError({"months": "Months must be a number."})
        services.grant_plan(ws, plan, max(months, 0), request.user, request.data.get("note", ""))
        return Response({"ok": True})
