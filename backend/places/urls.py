from rest_framework.routers import DefaultRouter

from .views import CategoryViewSet, PlaceViewSet, RoadReportViewSet

app_name = 'places'

router = DefaultRouter()
router.register('place-categories', CategoryViewSet, basename='place-category')
router.register('road-reports', RoadReportViewSet, basename='road-report')
router.register('places', PlaceViewSet, basename='place')

urlpatterns = router.urls
