from django.urls import path

from . import views

urlpatterns = [
    path("", views.BillingView.as_view(), name="billing"),
    path("requests/", views.PaymentRequestsView.as_view(), name="billing-requests"),
    path("downgrade/", views.DowngradeView.as_view(), name="billing-downgrade"),
    path("requests/<uuid:pk>/proofs/<int:position>/", views.ProofView.as_view(), name="billing-proof"),
    path("admin/payments/", views.AdminPaymentsView.as_view(), name="billing-admin-payments"),
    path("admin/payments/<uuid:pk>/<str:decision>/", views.AdminReviewView.as_view(), name="billing-admin-review"),
    path("admin/workspaces/<uuid:pk>/grant/", views.AdminGrantView.as_view(), name="billing-admin-grant"),
]
