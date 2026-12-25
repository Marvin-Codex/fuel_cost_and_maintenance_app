from django.urls import path

from .analytics import AnalyticsReportView
from .analytics_pdf import AnalyticsPdfView
from .views import DashboardSummaryView

app_name = 'dashboard'

urlpatterns = [
    path('summary/', DashboardSummaryView.as_view(), name='summary'),
    path('analytics/', AnalyticsReportView.as_view(), name='analytics'),
    path('analytics/pdf/', AnalyticsPdfView.as_view(), name='analytics-pdf'),
]
