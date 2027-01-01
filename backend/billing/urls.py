from django.urls import path

from . import sales, views

urlpatterns = [
    path("", views.BillingView.as_view(), name="billing"),
    path("requests/", views.PaymentRequestsView.as_view(), name="billing-requests"),
    path("downgrade/", views.DowngradeView.as_view(), name="billing-downgrade"),
    path("requests/<uuid:pk>/proofs/<int:position>/", views.ProofView.as_view(), name="billing-proof"),
    path("admin/payments/", views.AdminPaymentsView.as_view(), name="billing-admin-payments"),
    path("admin/payments/<uuid:pk>/<str:decision>/", views.AdminReviewView.as_view(), name="billing-admin-review"),
    path("contact/", sales.ContactView.as_view(), name="billing-contact"),
    path("admin/inquiries/", sales.AdminInquiriesView.as_view(), name="billing-admin-inquiries"),
    path("admin/inquiries/<uuid:pk>/", sales.AdminInquiryView.as_view(), name="billing-admin-inquiry"),
    path("admin/inquiries/<uuid:pk>/reply/", sales.AdminInquiryReplyView.as_view(), name="billing-admin-inquiry-reply"),
    path("admin/workspaces/<uuid:pk>/grant/", views.AdminGrantView.as_view(), name="billing-admin-grant"),
]
