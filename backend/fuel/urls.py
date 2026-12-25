from rest_framework.routers import DefaultRouter

from .price_api import FuelPriceViewSet
from .views import FuelRecordViewSet

app_name = 'fuel'

router = DefaultRouter()
router.register('fuel-records', FuelRecordViewSet, basename='fuel-record')
router.register('fuel-prices', FuelPriceViewSet, basename='fuel-price')
router.register('fuel', FuelRecordViewSet, basename='fuel')

urlpatterns = router.urls
