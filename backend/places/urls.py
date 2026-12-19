from rest_framework.routers import DefaultRouter

from .views import CategoryViewSet, PlaceViewSet

app_name = 'places'

router = DefaultRouter()
router.register('place-categories', CategoryViewSet, basename='place-category')
router.register('places', PlaceViewSet, basename='place')

urlpatterns = router.urls
