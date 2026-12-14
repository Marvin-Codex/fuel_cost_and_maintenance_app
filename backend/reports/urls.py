from rest_framework.routers import DefaultRouter

from .views import ReportViewSet, ReportTypeConfigViewSet

app_name = 'reports'

router = DefaultRouter()
router.register(r'reports', ReportViewSet, basename='report')
router.register(r'types', ReportTypeConfigViewSet, basename='reporttype')

urlpatterns = router.urls