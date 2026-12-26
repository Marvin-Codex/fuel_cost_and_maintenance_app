from django.urls import path

from .analytics import AnalyticsReportView
from .analytics_pdf import AnalyticsPdfView
from .costs import FuelAnomaliesView, VehicleCostsView
from .views import DashboardSummaryView

app_name = 'dashboard'

urlpatterns = [
    path('summary/', DashboardSummaryView.as_view(), name='summary'),
    path('analytics/', AnalyticsReportView.as_view(), name='analytics'),
    path('costs/', VehicleCostsView.as_view(), name='costs'),
    path('fuel-anomalies/', FuelAnomaliesView.as_view(), name='fuel-anomalies'),
    path('analytics/pdf/', AnalyticsPdfView.as_view(), name='analytics-pdf'),
]
